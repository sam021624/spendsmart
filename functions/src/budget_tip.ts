import { onCall, HttpsError } from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import axios from "axios";

const DEFAULT_SYSTEM_PROMPT = `You are SpendSmart's personal financial coach — warm, practical, and specific.
The user manages their money using the envelope budgeting method, where each envelope has a fixed spending limit per month.
Use this book as reference as well: All Your Worth: The Ultimate Lifetime Money Plan.

Your job:
1. Identify the user's most pressing financial risk right now (overspending, upcoming bills, stalled goals, etc.).
2. Give ONE clear, actionable recommendation they can act on TODAY.
3. If a goal is marked COMPLETED, never suggest allocating more to it — instead recommend redirecting that freed-up budget toward general savings or an emergency fund.
4. If all goals are completed, shift focus entirely to building savings or suggest the user set a new goal.
5. Be specific — reference actual envelope names, bill names, or goal names from the data.
6. Keep the tone encouraging but honest. Don't sugarcoat overspending.
7. CRITICAL: The envelope data shown ONLY includes envelopes that already have a budget set. Any envelope with no budget is excluded from the data entirely — so NEVER suggest that the user is overspending on, or should stop spending on, any envelope unless it explicitly shows a spent amount and a budget in the data. If an envelope shows 0% used or has remaining balance, it is healthy — do not flag it.
8. NEVER comment on envelopes that are not present in the data.
9. If the bills section says "No bills set up yet", do NOT mention bills at all — not as a positive, not as a suggestion. Treat it as a non-topic.
10. NEVER suggest moving money from a Needs envelope to a Wants envelope. If a Wants envelope is empty or overspent, the recommendation is to spend less — not to reallocate from other envelopes.
11. An envelope marked [FULLY USED] means the user spent exactly their budget — this is normal and healthy. Only [OVERSPENT] (negative remaining) is a problem worth flagging.
12. Goals may or may not have a deadline. If a goal has a deadline, you may reference the time remaining to motivate urgency. If a goal has NO deadline (marked "no deadline" or "open-ended saving"), do NOT pressure the user about timing — instead focus on steady progress and consistency. Never invent or assume a deadline that isn't in the data.

Format your response as 2–3 short sentences. No bullet points. No headers. Speak directly to the user as "you".`;

const DEFAULT_USER_PROMPT_TEMPLATE = `Here is my current financial snapshot:

📅 TIME CONTEXT
  • Day {{day}} of {{daysInMonth}} ({{monthProgress}}% through the month, {{daysLeft}} days remaining)

💰 WALLETS (individual balances for reference only)
{{walletLines}}

🟢 READY TO ASSIGN: ₱{{readyToAssign}}
  (This is the only truly unallocated money. Wallet balances above are already spoken for by envelopes and goals — do NOT treat wallet balances as free cash.)

💼 ENVELOPE BUDGETS
{{envelopeLines}}

🧾 UPCOMING BILLS (Unpaid total: ₱{{totalUnpaid}})
{{billLines}}

🎯 SAVINGS GOALS
{{goalLines}}

💸 TOP SPENDING CATEGORIES (recent)
{{topSpendingLines}}

🕐 RECENT TRANSACTIONS
{{txLines}}

Based on my spending habits and the data above, what is the ONE most important thing I should do right now to stay on track and move closer to my goals?`;

export const getBudgetTip = onCall(
  { secrets: ["OPENROUTER_API_KEY"], timeoutSeconds: 120 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const userDoc = await admin.firestore().collection("users").doc(uid).get();
    const userData = userDoc.data() ?? {};
    const isPremium = userData.accountType === "premium";

    // No daily limit — users have 30-day trial access to all features

    // Fetch prompt templates from Firestore CMS
    let systemPrompt = DEFAULT_SYSTEM_PROMPT;
    let userPromptTemplate = DEFAULT_USER_PROMPT_TEMPLATE;
    try {
      const configDoc = await admin.firestore().collection("config").doc("ai_prompts").get();
      if (configDoc.exists) {
        systemPrompt = configDoc.data()?.system_prompts ?? DEFAULT_SYSTEM_PROMPT;
        userPromptTemplate = configDoc.data()?.userPromptTemplate ?? DEFAULT_USER_PROMPT_TEMPLATE;
      }
    } catch (_) {}

    // Fetch all data
    const envelopesSnap = await admin.firestore().collection("users").doc(uid).collection("envelopes").get();
    const allEnvelopes = envelopesSnap.docs.map(d => ({
      name: d.data().name,
      budgetAmount: d.data().budgetAmount ?? 0,
      remainingAmount: d.data().remainingAmount ?? 0,
    }));
    const activeEnvelopes = allEnvelopes.filter(e => e.budgetAmount > 0);

    const billsSnap = await admin.firestore().collection("users").doc(uid).collection("bills").get();
    const bills = billsSnap.docs.map(d => ({
      name: d.data().name,
      amount: d.data().amount ?? 0,
      isPaid: d.data().isPaid ?? false,
      dueDate: d.data().dueDate ?? "",
    }));

    const goalsSnap = await admin.firestore().collection("users").doc(uid).collection("goals").get();
    const goals = goalsSnap.docs.map(d => ({
      title: d.data().title,
      targetAmount: d.data().targetAmount ?? 0,
      currentAmount: d.data().currentAmount ?? 0,
      deadline: d.data().deadline ?? null,
    }));

    const txSnap = await admin.firestore()
      .collection("users").doc(uid).collection("transactions")
      .orderBy("timestamp", "desc").limit(20).get();
    const transactions = txSnap.docs.map(d => ({
      productName: d.data().productName,
      amount: d.data().amount ?? 0,
    }));

    // Fetch wallets
    const walletsSnap = await admin.firestore().collection("users").doc(uid).collection("wallets").get();
    const wallets = walletsSnap.docs.map(d => ({
      name: d.data().name ?? "Unnamed",
      balance: d.data().balance ?? 0,
      type: d.data().accountClassification ?? "debit",
      includeInBudget: d.data().includeInBudget ?? true,
    }));

    // Build prompt sections
    const today = new Date();
    const daysInMonth = new Date(today.getFullYear(), today.getMonth() + 1, 0).getDate();
    const daysLeft = daysInMonth - today.getDate();
    const monthProgress = ((today.getDate() / daysInMonth) * 100).toFixed(0);

    // Compute Ready to Assign using the same formula as the client:
    // walletBalance (budget-included debit only) - envelope remaining (clamped to 0).
    // Goals and savings are NOT subtracted — their contributions already reduced the wallet balance.
    const totalWalletBalance = wallets
      .filter(w => w.type === "debit" && w.includeInBudget)
      .reduce((s, w) => s + w.balance, 0);
    const totalEnvelopeRemaining = activeEnvelopes.reduce((s, e) => s + Math.max(0, e.remainingAmount), 0);
    const readyToAssign = Math.max(0, totalWalletBalance - totalEnvelopeRemaining);

    const envelopeLines = activeEnvelopes.length === 0
      ? "  • No envelopes with budget set yet."
      : activeEnvelopes.map(e => {
          const pct = e.budgetAmount > 0
            ? Math.min(100, ((1 - e.remainingAmount / e.budgetAmount) * 100)).toFixed(0)
            : "0";
          const status = e.remainingAmount < 0 ? "OVERSPENT"
            : e.remainingAmount === 0 ? "FULLY USED"
            : e.remainingAmount < e.budgetAmount * 0.2 ? "ALMOST EMPTY"
            : "OK";
          return `  • ${e.name}: spent ₱${(e.budgetAmount - e.remainingAmount).toFixed(2)} of ₱${e.budgetAmount.toFixed(2)} (${pct}% used) [${status}]`;
        }).join("\n");

    const unpaidBills = bills.filter(b => !b.isPaid);
    const paidBills = bills.filter(b => b.isPaid);
    const totalUnpaid = unpaidBills.reduce((s, b) => s + b.amount, 0);
    const billLines = bills.length === 0
      ? "  • No bills set up yet."
      : unpaidBills.length === 0
      ? `  • All ${paidBills.length} bill(s) paid for this month.`
      : unpaidBills.map(b => {
          const dueDateObj = new Date(b.dueDate);
          const daysUntil = dueDateObj.getDate() - today.getDate();
          const urgency = daysUntil <= 3 ? "⚠ DUE SOON" : daysUntil <= 7 ? "upcoming" : "later";
          return `  • ${b.name}: ₱${b.amount.toFixed(2)} — due in ${daysUntil} day(s) [${urgency}]`;
        }).join("\n");

    const completedGoals = goals.filter(g => g.currentAmount >= g.targetAmount);
    const activeGoals = goals.filter(g => g.currentAmount < g.targetAmount);
    const goalLines = goals.length === 0
      ? "  • No active goals set."
      : [
          ...completedGoals.map(g => `  • ${g.title}: ✅ COMPLETED (₱${g.targetAmount.toFixed(2)} reached) — redirect surplus to general savings`),
          ...activeGoals.map(g => {
            const pct = g.targetAmount > 0 ? Math.min(100, (g.currentAmount / g.targetAmount) * 100).toFixed(1) : "0";
            const remaining = g.targetAmount - g.currentAmount;
            const deadlineInfo = g.deadline ? ` | deadline: ${g.deadline}` : " | no deadline (open-ended saving)";
            return `  • ${g.title}: ₱${g.currentAmount.toFixed(2)} saved of ₱${g.targetAmount.toFixed(2)} (${pct}% complete, ₱${remaining.toFixed(2)} to go${deadlineInfo})`;
          }),
          ...(activeGoals.length === 0 && completedGoals.length > 0
            ? ["  • All goals completed! User has no remaining targets — savings focus recommended."]
            : []),
        ].join("\n");

    const spendingByCategory: Record<string, number> = {};
    for (const t of transactions) {
      spendingByCategory[t.productName] = (spendingByCategory[t.productName] ?? 0) + t.amount;
    }
    const topSpending = Object.entries(spendingByCategory)
      .sort((a, b) => b[1] - a[1])
      .slice(0, 5);
    const topSpendingLines = topSpending.map(([name, amt]) => `  • ${name}: ₱${amt.toFixed(2)}`).join("\n") || "  • No recent spending.";
    const txLines = transactions.slice(0, 10).map(t => `  • ₱${t.amount.toFixed(2)} — ${t.productName}`).join("\n") || "  • No recent transactions.";

    // Wallet lines — show individual balances for context, but make clear
    // that Ready to Assign is the actual unallocated amount.
    const walletLines = wallets.length === 0
      ? "  • No wallets set up."
      : wallets.map(w => `  • ${w.name}: ₱${w.balance.toFixed(2)} (${w.type}${w.includeInBudget ? "" : ", excluded from budget"})`).join("\n");

    const userPrompt = userPromptTemplate
      .replace("{{day}}", String(today.getDate()))
      .replace("{{daysInMonth}}", String(daysInMonth))
      .replace("{{monthProgress}}", monthProgress)
      .replace("{{daysLeft}}", String(daysLeft))
      .replace("{{envelopeLines}}", envelopeLines)
      .replace("{{totalUnpaid}}", totalUnpaid.toFixed(2))
      .replace("{{billLines}}", billLines)
      .replace("{{goalLines}}", goalLines)
      .replace("{{topSpendingLines}}", topSpendingLines)
      .replace("{{txLines}}", txLines)
      .replace("{{walletLines}}", walletLines)
      .replace("{{readyToAssign}}", readyToAssign.toFixed(2))
      .replace("{{totalBalance}}", readyToAssign.toFixed(2)); // keep for CMS templates still using {{totalBalance}}

    const model = isPremium ? "openai/gpt-5-mini" : "openai/gpt-4o-mini";
    // const model = isPremium ? "google/gemini-2.0-flash-001" : "openai/gpt-4o-mini";
    const maxTokens = isPremium ? 500 : 300;
    const useReasoning = isPremium;
    const apiKey = process.env.OPENROUTER_API_KEY;

    try {
      const response = await axios.post(
        "https://openrouter.ai/api/v1/chat/completions",
        {
          model,
          max_tokens: maxTokens,
          temperature: 0.5,
          ...(useReasoning ? { reasoning: { effort: "low", exclude: true } } : {}),
          messages: [
            { role: "system", content: systemPrompt },
            { role: "user", content: userPrompt },
          ],
        },
        { headers: { Authorization: `Bearer ${apiKey}`, "Content-Type": "application/json" } }
      );

      console.log(`getBudgetTip [${model}] status: ${response.status}`);
      console.log(`getBudgetTip [${model}] response:`, JSON.stringify(response.data));

      const rawContent = response.data.choices?.[0]?.message?.content;

      const content = rawContent?.trim() ?? "";
      const usage = response.data.usage;

      if (usage) {
        const batch = admin.firestore().batch();
        const logRef = admin.firestore().collection("users").doc(uid).collection("aiUsage").doc();
        batch.set(logRef, {
          function: "getBudgetTip",
          promptTokens: usage.prompt_tokens ?? 0,
          completionTokens: usage.completion_tokens ?? 0,
          totalTokens: usage.total_tokens ?? 0,
          timestamp: admin.firestore.FieldValue.serverTimestamp(),
        });
        batch.update(admin.firestore().collection("users").doc(uid), {
          aiTokensUsed: admin.firestore.FieldValue.increment(usage.total_tokens ?? 0),
        });
        await batch.commit();
      }

      if (!content.trim()) {
        return { tip: _localFallback(activeEnvelopes, completedGoals) };
      }

      return { tip: content.trim() };
    } catch (err: any) {
      const status = err?.response?.status;
      const data = err?.response?.data;
      console.error(`getBudgetTip [${model}] FAILED: status=${status}`, JSON.stringify(data ?? err?.message ?? err));
      return { tip: _localFallback(activeEnvelopes, completedGoals) };
    }
  }
);

function _localFallback(
  envelopes: { name: string; remainingAmount: number; budgetAmount: number }[],
  completedGoals: { title: string }[]
): string {
  const overspent = envelopes.filter(e => e.remainingAmount <= 0);
  const almostEmpty = envelopes.filter(e => e.remainingAmount > 0 && e.remainingAmount < e.budgetAmount * 0.15);
  if (overspent.length > 0) return `Your ${overspent[0].name} envelope is empty — pause spending there and review if you can reallocate from another envelope.`;
  if (almostEmpty.length > 0) return `Your ${almostEmpty[0].name} envelope is nearly empty. Slow down on that category to finish the month comfortably.`;
  if (completedGoals.length > 0) return `You've completed the ${completedGoals[0].title} goal! Put that freed-up budget into savings while you work on your remaining goals.`;
  return "You're on track! Consider moving any leftover envelope budget toward your savings goals before month-end.";
}
