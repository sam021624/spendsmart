import { onCall, onRequest, HttpsError } from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import axios from "axios";

function generateTxId(): string {
  const timestamp = Date.now().toString(36).toUpperCase();
  const random = Math.random().toString(36).substring(2, 7).toUpperCase();
  return `TXN-${timestamp}-${random}`;
}

export const updatePlanPricing = onCall({ cors: true } ,async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Login required.");
  }

  const userDoc = await admin.firestore().collection("users").doc(request.auth.uid).get();
  const role = userDoc.data()?.role;
  if (role !== "admin") {
    throw new HttpsError("permission-denied", "Admin access required.");
  }

  const { monthly, annual, grandfathering } = request.data;

  if (typeof monthly !== "number" || typeof annual !== "number") {
    throw new HttpsError("invalid-argument", "Monthly and annual must be numbers.");
  }

  await admin.firestore().doc("config/plan_pricing").set(
    {
      monthly,
      annual,
      grandfathering: grandfathering ?? true,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  return { success: true };
});

export const createCheckout = onCall(
  { secrets: ["PAYMONGO_SK_KEY"] },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const plan = request.data?.plan as string;
    if (!["monthly", "annual"].includes(plan)) {
      throw new HttpsError("invalid-argument", "Invalid plan.");
    }

    const isAnnual = plan === "annual";

    // Read dynamic pricing from Firestore
    const configSnap = await admin.firestore().doc("config/plan_pricing").get();
    const pricing = configSnap.data();
    const amount = isAnnual
      ? (pricing?.annual ?? 999) * 100
      : (pricing?.monthly ?? 99) * 100;

    const planName = isAnnual
      ? "SpendSmart Premium (Annual)"
      : "SpendSmart Premium (Monthly)";

    const secretKey = process.env.PAYMONGO_SK_KEY;
    const authHeader = `Basic ${Buffer.from(secretKey + ":").toString("base64")}`;

    const userId = request.auth.uid;
    const txId = generateTxId();

    try {
      const response = await axios.post(
        "https://api.paymongo.com/v1/checkout_sessions",
        {
          data: {
            attributes: {
              send_email_receipt: true,
              show_description: true,
              line_items: [{ currency: "PHP", amount, name: planName, quantity: 1 }],
              payment_method_types: ["card", "gcash", "paymaya"],
              metadata: { userId, plan, txId },
            },
          },
        },
        { headers: { "Content-Type": "application/json", Authorization: authHeader } }
      );

      await admin
        .firestore()
        .collection("users")
        .doc(userId)
        .collection("paymentTransactions")
        .doc(txId)
        .set({
          txId,
          plan,
          planName,
          billingPeriod: isAnnual ? "year" : "month",
          amount: isAnnual ? (pricing?.annual ?? 999) : (pricing?.monthly ?? 99),
          currency: "PHP",
          status: "pending",
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });

      console.log(`[createCheckout] Generated txId=${txId} for userId=${userId}`);
      return { checkoutUrl: response.data.data.attributes.checkout_url, txId };
    } catch (error: any) {
      const detail = error?.response?.data ?? error?.message ?? String(error);
      console.error("PayMongo error:", JSON.stringify(detail));
      throw new HttpsError("internal", JSON.stringify(detail));
    }
  }
);

export const paymongoWebhook = onRequest(async (req, res) => {
  if (req.method !== "POST") {
    res.status(405).send("Method Not Allowed");
    return;
  }

  const event = req.body;
  console.log("[webhook] Received event type:", event?.data?.attributes?.type);
  console.log("[webhook] Full body:", JSON.stringify(event));

  const eventType = event?.data?.attributes?.type;

  if (eventType === "checkout_session.payment.paid") {
    const session = event.data.attributes.data;
    const userId = session?.attributes?.metadata?.userId;
    const plan = session?.attributes?.metadata?.plan;
    const txId = session?.attributes?.metadata?.txId;
    const paymongoPaymentId = session?.id ?? "";

    console.log(
      "[webhook] Payment paid — userId:",
      userId,
      "plan:",
      plan,
      "txId:",
      txId,
      "paymongoPaymentId:",
      paymongoPaymentId
    );

    if (!userId) {
      console.error("[webhook] Missing userId in metadata");
      res.status(400).send("Missing userId in metadata");
      return;
    }

    const expiry = new Date();
    if (plan === "annual") expiry.setFullYear(expiry.getFullYear() + 1);
    else expiry.setDate(expiry.getDate() + 30);

    const batch = admin.firestore().batch();

    batch.update(admin.firestore().collection("users").doc(userId), {
      accountType: "premium",
      subscriptionExpiry: expiry,
    });

    console.log(`[webhook] Queued user upgrade for ${userId} until ${expiry}`);

    if (txId) {
      const txRef = admin
        .firestore()
        .collection("users")
        .doc(userId)
        .collection("paymentTransactions")
        .doc(txId);

      const txSnap = await txRef.get();
      console.log(`[webhook] Transaction doc exists: ${txSnap.exists} for txId=${txId}`);

      if (txSnap.exists) {
        batch.update(txRef, {
          status: "paid",
          paymongoPaymentId,
          billingPeriod: plan === "annual" ? "year" : "month",
          paidAt: admin.firestore.FieldValue.serverTimestamp(),
          subscriptionExpiry: expiry,
        });
      } else {
        console.warn(
          `[webhook] Pending transaction not found for txId=${txId}, creating new record`
        );
        batch.set(txRef, {
          txId,
          plan,
          planName:
            plan === "annual"
              ? "SpendSmart Premium (Annual)"
              : "SpendSmart Premium (Monthly)",
          billingPeriod: plan === "annual" ? "year" : "month",
          amount: plan === "annual" ? 999 : 99,
          currency: "PHP",
          status: "paid",
          paymongoPaymentId,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          paidAt: admin.firestore.FieldValue.serverTimestamp(),
          subscriptionExpiry: expiry,
        });
      }
    } else {
      console.warn("[webhook] No txId in metadata — transaction record will not be created");
    }

    await batch.commit();
    console.log(`[webhook] Batch committed — user ${userId} upgraded to premium`);
  }

  res.status(200).send("OK");
});
