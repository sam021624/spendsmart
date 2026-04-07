import { onCall, onRequest, HttpsError } from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import axios from "axios";

admin.initializeApp();

export const createCheckout = onCall(
  {
    secrets: ["PAYMONGO_SK_KEY"],
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Login required.");
    }

    const plan = request.data?.plan as string;
    if (!["monthly", "annual"].includes(plan)) {
      throw new HttpsError("invalid-argument", "Invalid plan.");
    }

    const isAnnual = plan === "annual";
    const amount = isAnnual ? 99900 : 9900;
    const planName = isAnnual
      ? "SpendSmart Premium (Annual)"
      : "SpendSmart Premium (Monthly)";

    const secretKey = process.env.PAYMONGO_SK_KEY;

    const authHeader = `Basic ${Buffer.from(secretKey + ":").toString("base64")}`;

    const userId = request.auth.uid;

    try {
      const response = await axios.post(
        "https://api.paymongo.com/v1/checkout_sessions",
        {
          data: {
            attributes: {
              send_email_receipt: true,
              show_description: true,
              line_items: [
                {
                  currency: "PHP",
                  amount: amount,
                  name: planName,
                  quantity: 1,
                },
              ],
              payment_method_types: ["card", "gcash", "paymaya"],
              metadata: { userId: userId, plan: plan },
            },
          },
        },
        {
          headers: {
            "Content-Type": "application/json",
            Authorization: authHeader,
          },
        },
      );

      return { checkoutUrl: response.data.data.attributes.checkout_url };
    } catch (error: any) {
      const detail = error?.response?.data ?? error?.message ?? String(error);
      console.error("PayMongo error:", JSON.stringify(detail));
      throw new HttpsError("internal", JSON.stringify(detail));
    }
  },
);

export const paymongoWebhook = onRequest(async (req, res) => {
  if (req.method !== "POST") {
    res.status(405).send("Method Not Allowed");
    return;
  }

  const event = req.body;
  console.log("Webhook received:", JSON.stringify(event));

  const eventType = event?.data?.attributes?.type;
  console.log("Event type:", eventType);

  if (eventType === "checkout_session.payment.paid") {
    const session = event.data.attributes.data;
    console.log("Session data:", JSON.stringify(session));

    const userId = session?.attributes?.metadata?.userId;
    const plan = session?.attributes?.metadata?.plan;
    console.log("userId:", userId, "plan:", plan);

    if (!userId) {
      res.status(400).send("Missing userId in metadata");
      return;
    }

    const expiry = new Date();
    if (plan === "annual") {
      expiry.setFullYear(expiry.getFullYear() + 1);
    } else {
      expiry.setDate(expiry.getDate() + 30);
    }

    await admin.firestore().collection("users").doc(userId).update({
      accountType: "premium",
      subscriptionExpiry: expiry,
    });

    console.log(`User ${userId} upgraded to premium until ${expiry}`);
  }

  res.status(200).send("OK");
});

export const parseExpenseChat = onCall(
  { secrets: ["PAYMONGO_SK_KEY", "OPENROUTER_API_KEY"] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Login required.");
    }

    const uid = request.auth.uid;

    const userDoc = await admin.firestore().collection("users").doc(uid).get();
    const accountType = userDoc.data()?.accountType;
    if (accountType !== "premium") {
      throw new HttpsError("permission-denied", "Premium account required.");
    }

    const message = request.data?.message as string;
    if (!message) throw new HttpsError("invalid-argument", "Message required.");

    // Fetch envelopes
    const envelopesSnap = await admin
      .firestore()
      .collection("users")
      .doc(uid)
      .collection("envelopes")
      .where("type", "==", "spending")
      .get();

    const envelopes = envelopesSnap.docs.map((doc) => ({
      id: doc.id,
      name: doc.data().name,
      budgetAmount: doc.data().budgetAmount ?? 0,
      remainingAmount: doc.data().remainingAmount ?? 0,
    }));

    // Fetch recent transactions for context
    const txSnap = await admin
      .firestore()
      .collection("users")
      .doc(uid)
      .collection("transactions")
      .orderBy("timestamp", "desc")
      .limit(10)
      .get();

    const recentTx = txSnap.docs.map((doc) => ({
      productName: doc.data().productName,
      amount: doc.data().amount,
    }));

    const envelopeList = envelopes
      .map((e) => `- ${e.name} (id: ${e.id}, budget: ₱${e.budgetAmount}, remaining: ₱${e.remainingAmount})`)
      .join("\n");

    const txList = recentTx
      .map((t) => `- ₱${t.amount} on ${t.productName}`)
      .join("\n") || "No recent transactions.";

    const unallocated = (userDoc.data()?.monthlyIncome ?? 0) -
      envelopes.reduce((sum, e) => sum + e.budgetAmount, 0);

    const apiKey = process.env.OPENROUTER_API_KEY;
    const response = await axios.post(
      "https://openrouter.ai/api/v1/chat/completions",
      {
        // model: "openrouter/free",
        model: "openai/gpt-4o-mini",
        max_tokens: 300,
        temperature: 0.3,
        messages: [
          {
            role: "system",
            content: `You are SpendSmart's friendly AI financial assistant. You help users log expenses and manage their envelope budgets.

User's spending envelopes:
${envelopeList || "No envelopes yet."}

Recent transactions:
${txList}

Unallocated balance: ₱${unallocated}

You must ALWAYS respond with valid JSON only. Choose the correct type:

1. Logging an expense with a matching envelope:
{"type":"log","amount":number,"productName":"string","envelopeId":"string","reply":"string"}

2. Logging an expense but no envelope matches:
{"type":"no_match","amount":number,"productName":"string","suggestedEnvelopeName":"string","reply":"string"}

3. General conversation (greetings, questions, thanks, budget advice, etc.):
{"type":"chat","reply":"string"}

Rules:
- Be flexible with natural language. "today i spent 150 on jollibee", "bought groceries for 500", "paid 200 for gas" are all valid expense entries
- Extract the numeric amount even if written without ₱ symbol
- For type "log" and "no_match", amount must be a positive number
- reply should be warm, short, and friendly
- For "chat", answer naturally based on the user's financial data above
- Never return plain text, always return JSON`,
          },
          { role: "user", content: message },
        ],
      },
      {
        headers: {
          Authorization: `Bearer ${apiKey}`,
          "Content-Type": "application/json",
        },
      }
    );

    const content = response.data.choices?.[0]?.message?.content ?? "";

    try {
      // Strip markdown code fences and extract JSON
      const cleaned = content.trim()
        .replace(/^```json?\n?/, "")
        .replace(/\n?```$/, "")
        .trim();

      // Try to extract JSON object if there's surrounding text
      const jsonMatch = cleaned.match(/\{[\s\S]*\}/);
      const jsonStr = jsonMatch ? jsonMatch[0] : cleaned;

      const parsed = JSON.parse(jsonStr);

      if (parsed.type === "log") {
        return { type: "log", amount: parsed.amount, productName: parsed.productName, envelopeId: parsed.envelopeId, reply: parsed.reply, unallocated };
      }
      if (parsed.type === "no_match") {
        return { type: "no_match", amount: parsed.amount, productName: parsed.productName, suggestedEnvelopeName: parsed.suggestedEnvelopeName, reply: parsed.reply, unallocated };
      }
      return { type: "chat", reply: parsed.reply ?? "I'm here to help!" };
    } catch {
      console.error("Failed to parse AI response:", content);
      return { type: "chat", reply: "I didn't quite catch that. Try telling me what you spent, like \"₱150 on Jollibee\"." };
    }
  }
);

export const getSmartSuggestions = onCall(
  { secrets: ["OPENROUTER_API_KEY"] },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const userDoc = await admin.firestore().collection("users").doc(uid).get();
    const userData = userDoc.data() ?? {};

    if (userData.accountType !== "premium") {
      throw new HttpsError("permission-denied", "Premium required.");
    }

    const monthlyIncome = userData.monthlyIncome ?? 0;
    const totalSavings = userData.totalSavings ?? 0;

    const envelopesSnap = await admin.firestore()
      .collection("users").doc(uid).collection("envelopes").get();
    const envelopes = envelopesSnap.docs.map(d => ({
      id: d.id, name: d.data().name,
      budgetAmount: d.data().budgetAmount ?? 0,
      remainingAmount: d.data().remainingAmount ?? 0,
      type: d.data().type ?? "spending",
    }));

    const billsSnap = await admin.firestore()
      .collection("users").doc(uid).collection("bills")
      .where("isPaid", "==", false).get();
    const bills = billsSnap.docs.map(d => ({
      id: d.id, name: d.data().name,
      amount: d.data().amount ?? 0,
      envelopeId: d.data().envelopeId ?? "",
      dueDate: d.data().dueDate ?? "",
    }));

    const goalsSnap = await admin.firestore()
      .collection("users").doc(uid).collection("goals").get();
    const goals = goalsSnap.docs.map(d => ({
      id: d.id, title: d.data().title,
      targetAmount: d.data().targetAmount ?? 0,
      currentAmount: d.data().currentAmount ?? 0,
    }));

    const totalBudgeted = envelopes.reduce((s, e) => s + e.budgetAmount, 0);
    const totalGoals = goals.reduce((s, g) => s + g.currentAmount, 0);
    const unallocated = Math.max(0, monthlyIncome - totalBudgeted - totalGoals - totalSavings);

    const snapshot = `
Monthly Income: ₱${monthlyIncome}
Unallocated: ₱${unallocated.toFixed(2)}
Savings Vault: ₱${totalSavings}

Envelopes:
${envelopes.map(e => `- ${e.name}: budget ₱${e.budgetAmount}, remaining ₱${e.remainingAmount}`).join("\n")}

Unpaid Bills:
${bills.length ? bills.map(b => `- ${b.name}: ₱${b.amount}, due ${b.dueDate}, envelopeId: ${b.envelopeId}, billId: ${b.id}`).join("\n") : "None"}

Goals:
${goals.length ? goals.map(g => `- ${g.title}: ₱${g.currentAmount} / ₱${g.targetAmount}`).join("\n") : "None"}
`;

    const apiKey = process.env.OPENROUTER_API_KEY;
    const response = await axios.post(
      "https://openrouter.ai/api/v1/chat/completions",
      {
        model: "openrouter/free",
        max_tokens: 500,
        temperature: 0.3,
        messages: [
          {
            role: "system",
            content: `You are a financial advisor. Based on the user's data, return 1-3 actionable suggestions as a JSON array.

Each suggestion must follow this exact schema:
{
  "title": "short title",
  "subtitle": "one sentence explanation",
  "actionType": one of: "pay_bill" | "reallocate" | "move_to_vault" | "none",
  "actionLabel": "button label or null",
  "color": one of: "red" | "orange" | "green" | "blue",
  "billId": "bill id if actionType is pay_bill, else null",
  "envelopeId": "envelope id if actionType is reallocate, else null",
  "amount": number if actionType is reallocate or move_to_vault, else null
}

Return ONLY a valid JSON array. No markdown, no explanation.`,
          },
          { role: "user", content: snapshot },
        ],
      },
      { headers: { Authorization: `Bearer ${apiKey}`, "Content-Type": "application/json" } }
    );

    const content = response.data.choices?.[0]?.message?.content ?? "[]";
    try {
      const cleaned = content.trim().replace(/^```json?\n?/, "").replace(/\n?```$/, "");
      const jsonMatch = cleaned.match(/\[[\s\S]*\]/);
      const suggestions = JSON.parse(jsonMatch ? jsonMatch[0] : cleaned);
      return { suggestions };
    } catch {
      console.error("Failed to parse suggestions:", content);
      return { suggestions: [] };
    }
  }
);

import { onDocumentCreated } from "firebase-functions/v2/firestore";

export const onAnnouncementCreated = onDocumentCreated(
  "cms/main_content/announcements/{announcementId}",
  async (event) => {
    const data = event.data?.data();
    if (!data) return;

    const title = data.title as string;
    const body = data.body as string;
    const targetAudience = (data.targetAudience as string) ?? "all";
    const announcementId = event.params.announcementId;

    // Fetch users based on audience
    let usersQuery = admin.firestore().collection("users");
    const usersSnap = await usersQuery.get(); 

    const batch = admin.firestore().batch();
    const fcmTokens: string[] = [];

    for (const userDoc of usersSnap.docs) {
      const userData = userDoc.data();
      const accountType = userData.accountType ?? "standard";

      if (targetAudience === "premium" && accountType !== "premium") continue;
      if (targetAudience === "standard" && accountType === "premium") continue;

      const notifRef = admin.firestore()
        .collection("users")
        .doc(userDoc.id)
        .collection("notifications")
        .doc(announcementId);

      batch.set(notifRef, {
        id: announcementId,
        title,
        body,
        createdAt: data.createdAt ?? admin.firestore.FieldValue.serverTimestamp(),
        isRead: false,
      });

      const notifSettings = await admin.firestore()
        .collection("users").doc(userDoc.id)
        .collection("settings").doc("notifications").get();
      const pushEnabled = notifSettings.data()?.pushEnabled ?? true;

      const token = userData.fcmToken as string | undefined;
      if (token && pushEnabled) {
        fcmTokens.push(token);
        console.log(`Token found for user ${userDoc.id}: ${token.substring(0, 20)}...`);
      } else {
        console.log(`Skipping user ${userDoc.id}: pushEnabled=${pushEnabled}, hasToken=${!!token}`);
      }
    }

    await batch.commit();

    if (fcmTokens.length > 0) {
      const chunks = [];
      for (let i = 0; i < fcmTokens.length; i += 500) {
        chunks.push(fcmTokens.slice(i, i + 500));
      }
      for (const chunk of chunks) {
        const response = await admin.messaging().sendEachForMulticast({
          tokens: chunk,
          notification: { title, body },
          data: { announcementId },
        });
        console.log(`FCM sent: ${response.successCount} success, ${response.failureCount} failed`);
        response.responses.forEach((r, i) => {
          if (!r.success) console.error(`Token ${chunk[i].substring(0, 20)}... failed: ${r.error?.code} - ${r.error?.message}`);
        });
      }
    }

    console.log(`Announcement ${announcementId} sent to ${fcmTokens.length} users`);
  }
);

import { onSchedule } from "firebase-functions/v2/scheduler";
import { onDocumentUpdated } from "firebase-functions/v2/firestore";

export const dailyBillReminder = onSchedule("every day 09:00", async () => {
  const tomorrow = new Date();
  tomorrow.setDate(tomorrow.getDate() + 1);
  const tomorrowStr = tomorrow.toISOString().split("T")[0];

  const usersSnap = await admin.firestore().collection("users").get();

  for (const userDoc of usersSnap.docs) {
    const userData = userDoc.data();
    const token = userData.fcmToken as string | undefined;
    if (!token) continue;

    const settingsSnap = await admin.firestore()
      .collection("users").doc(userDoc.id)
      .collection("settings").doc("notifications").get();
    const billReminders = settingsSnap.data()?.billReminders ?? true;
    const pushEnabled = settingsSnap.data()?.pushEnabled ?? true;
    if (!billReminders || !pushEnabled) continue;

    const billsSnap = await admin.firestore()
      .collection("users").doc(userDoc.id)
      .collection("bills")
      .where("isPaid", "==", false)
      .get();

    for (const billDoc of billsSnap.docs) {
      const bill = billDoc.data();
      const dueDate = bill.dueDate as string | undefined;
      if (!dueDate) continue;
      const dueDateStr = new Date(dueDate).toISOString().split("T")[0];
      if (dueDateStr !== tomorrowStr) continue;

      await admin.messaging().send({
        token,
        notification: {
          title: "Bill Due Tomorrow 📅",
          body: `${bill.name} (₱${bill.amount}) is due tomorrow. Don't forget to pay!`,
        },
      });
      console.log(`Bill reminder sent to ${userDoc.id} for ${bill.name}`);
    }
  }
});

export const onEnvelopeUpdated = onDocumentUpdated(
  "users/{userId}/envelopes/{envelopeId}",
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after) return;

    const budget = after.budgetAmount as number ?? 0;
    const remaining = after.remainingAmount as number ?? 0;
    if (budget <= 0) return;

    const pct = remaining / budget;
    const prevPct = (before.remainingAmount as number ?? 0) / budget;

    if (pct >= 0.1 || prevPct < 0.1) return;

    const userId = event.params.userId;
    const userData = (await admin.firestore().collection("users").doc(userId).get()).data();
    const token = userData?.fcmToken as string | undefined;
    if (!token) return;

    const settingsSnap = await admin.firestore()
      .collection("users").doc(userId)
      .collection("settings").doc("notifications").get();
    const overspendingAlerts = settingsSnap.data()?.overspendingAlerts ?? true;
    const pushEnabled = settingsSnap.data()?.pushEnabled ?? true;
    if (!overspendingAlerts || !pushEnabled) return;

    await admin.messaging().send({
      token,
      notification: {
        title: "Envelope Almost Empty ⚠️",
        body: `Your "${after.name}" envelope is almost empty — only ₱${remaining.toFixed(0)} left.`,
      },
    });
    console.log(`Overspending alert sent to ${userId} for ${after.name}`);
  }
);
