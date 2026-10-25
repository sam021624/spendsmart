# Appendix B. Relevant Source Code
## B.1 — AI Feature 1: Chat-Based Expense Logging 

```typescript
// functions/src/ai.ts — parseExpenseChat (core excerpt)
export const parseExpenseChat = onCall(
  { secrets: ["OPENROUTER_API_KEY"] },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");
    const uid = request.auth.uid;

    let message = request.data?.message as string;
    if (!message) throw new HttpsError("invalid-argument", "Message required.");
    message = sanitizeUserInput(message); // removes prompt injection patterns

    // Load spending envelopes for LLM context
    const envelopesSnap = await admin.firestore()
      .collection("users").doc(uid).collection("envelopes")
      .where("type", "==", "spending").get();
    const envelopes = envelopesSnap.docs.map(doc => ({
      id: doc.id,
      name: sanitizeUserInput(doc.data().name),
      budgetAmount:    doc.data().budgetAmount    ?? 0,
      remainingAmount: doc.data().remainingAmount ?? 0,
    }));

    // Load 10 most recent transactions
    const txSnap = await admin.firestore()
      .collection("users").doc(uid).collection("transactions")
      .orderBy("timestamp", "desc").limit(10).get();
    const recentTx = txSnap.docs.map(doc => ({
      productName: sanitizeUserInput(doc.data().productName),
      amount:      doc.data().amount,
    }));

    // Compute Ready to Assign balance for context
    const walletsSnap = await admin.firestore()
      .collection("users").doc(uid).collection("wallets").get();
    const totalWalletBalance = walletsSnap.docs
      .filter(d => (d.data().accountClassification ?? "debit") === "debit"
                && (d.data().includeInBudget ?? true))
      .reduce((sum, d) => sum + (d.data().balance ?? 0), 0);
    const unallocated =
      totalWalletBalance -
      envelopes.reduce((s, e) => s + e.remainingAmount, 0);

    const envelopeList = envelopes
      .map(e => `- ${e.name} (id: ${e.id}, budget: ₱${e.budgetAmount}, remaining: ₱${e.remainingAmount})`)
      .join("\n");
    const txList = recentTx
      .map(t => `- ₱${t.amount} on ${t.productName}`).join("\n")
      || "No recent transactions.";

    // Call OpenRouter LLM with financial context
    const response = await axios.post(
      "https://openrouter.ai/api/v1/chat/completions",
      {
        model: "openai/gpt-5-mini",
        max_tokens: 600,
        temperature: 0.5,
        messages: [
          { role: "system", content: buildSystemPrompt(envelopeList, txList, unallocated) },
          { role: "user",   content: message },
        ],
      },
      { headers: { Authorization: `Bearer ${process.env.OPENROUTER_API_KEY}` } }
    );

    // Parse structured JSON: { type, amount, productName, envelopeId, reply }
    const cleaned = response.data.choices[0].message.content
      .trim().replace(/^```json?\n?/, "").replace(/\n?```$/, "");
    const parsed = JSON.parse(cleaned.match(/\{[\s\S]*\}/)?.[0] ?? cleaned);
    trackTokenUsage(uid, "parseExpenseChat", response.data.usage).catch(console.error);
    return parsed;
  }
);
```

---

## B.2 — AI Feature 2: Budget Tip / AI Financial Coach

```typescript
// functions/src/budget_tip.ts — getBudgetTip (core excerpt)
export const getBudgetTip = onCall(
  { secrets: ["OPENROUTER_API_KEY"], timeoutSeconds: 120 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");
    const uid = request.auth.uid;
    const userData = (await admin.firestore().collection("users").doc(uid).get()).data() ?? {};
    const isPremium = userData.accountType === "premium";

    // Load full financial snapshot from Firestore
    const envelopesSnap = await admin.firestore()
      .collection("users").doc(uid).collection("envelopes").get();
    const activeEnvelopes = envelopesSnap.docs
      .map(d => ({ name: d.data().name, budgetAmount: d.data().budgetAmount ?? 0,
                   remainingAmount: d.data().remainingAmount ?? 0 }))
      .filter(e => e.budgetAmount > 0);

    const envelopeLines = activeEnvelopes.map(e => {
      const pct = ((1 - e.remainingAmount / e.budgetAmount) * 100).toFixed(0);
      const status = e.remainingAmount < 0 ? "OVERSPENT"
        : e.remainingAmount === 0 ? "FULLY USED"
        : e.remainingAmount < e.budgetAmount * 0.2 ? "ALMOST EMPTY" : "OK";
      return `  • ${e.name}: spent ₱${(e.budgetAmount - e.remainingAmount).toFixed(2)} of ₱${e.budgetAmount.toFixed(2)} (${pct}% used) [${status}]`;
    }).join("\n") || "  • No envelopes with budget set yet.";

    // Build and fill user prompt template (wallets, bills, goals, transactions)
    const today   = new Date();
    const daysInMonth = new Date(today.getFullYear(), today.getMonth() + 1, 0).getDate();
    const daysLeft    = daysInMonth - today.getDate();

    // ... wallet, bill, goal, and transaction data

    const model     = "openai/gpt-5-mini";
    const maxTokens = 500;

    const response = await axios.post(
      "https://openrouter.ai/api/v1/chat/completions",
      {
        model, max_tokens: maxTokens, temperature: 0.5,
        ...(isPremium ? { reasoning: { effort: "low", exclude: true } } : {}),
        messages: [
          { role: "system", content: FINANCIAL_COACH_SYSTEM_PROMPT },
          { role: "user",   content: buildUserPrompt(envelopeLines, daysLeft, daysInMonth) },
        ],
      },
      { headers: { Authorization: `Bearer ${process.env.OPENROUTER_API_KEY}` } }
    );

    const tip = response.data.choices?.[0]?.message?.content?.trim() ?? "";
    // Track token usage in aiUsage subcollection
    trackTokenUsage(uid, "getBudgetTip", response.data.usage).catch(console.error);
    return { tip: tip || _localFallback(activeEnvelopes, []) };
  }
);

// fallback used when the API is unavailable
function _localFallback(envelopes, completedGoals) {
  const overspent   = envelopes.filter(e => e.remainingAmount <= 0);
  const almostEmpty = envelopes.filter(e =>
    e.remainingAmount > 0 && e.remainingAmount < e.budgetAmount * 0.15);
  if (overspent.length   > 0) return `Your ${overspent[0].name} envelope is empty — pause spending there.`;
  if (almostEmpty.length > 0) return `Your ${almostEmpty[0].name} envelope is nearly empty. Slow down to finish the month comfortably.`;
  return "You're on track! Consider moving leftover budget toward your savings goals.";
}
```

---

## B.3 — AI Feature 3: Smart Budget Suggestions

```typescript
// functions/src/ai.ts — getSmartSuggestions (core excerpt)
export const getSmartSuggestions = onCall(
  { secrets: ["OPENROUTER_API_KEY"], timeoutSeconds: 120 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");
    const uid = request.auth.uid;

    // Load envelopes, unpaid bills, goals, wallets
    const envelopes = (await admin.firestore()
      .collection("users").doc(uid).collection("envelopes").get())
      .docs.map(d => ({
        id: d.id, name: sanitizeUserInput(d.data().name),
        budgetAmount: d.data().budgetAmount ?? 0, remainingAmount: d.data().remainingAmount ?? 0,
        category: d.data().category ?? "Other",
      }));

    const bills = (await admin.firestore()
      .collection("users").doc(uid).collection("bills")
      .where("isPaid", "==", false).get())
      .docs.map(d => ({
        id: d.id, name: sanitizeUserInput(d.data().name),
        amount: d.data().amount ?? 0, envelopeId: d.data().envelopeId ?? "",
        dueDate: d.data().dueDate ?? "",
      }));

    const goals = (await admin.firestore()
      .collection("users").doc(uid).collection("goals").get())
      .docs.map(d => ({
        id: d.id, title: sanitizeUserInput(d.data().title),
        targetAmount: d.data().targetAmount ?? 0, currentAmount: d.data().currentAmount ?? 0,
      }));

    const totalWalletBalance = (await admin.firestore()
      .collection("users").doc(uid).collection("wallets").get()).docs
      .filter(d => (d.data().accountClassification ?? "debit") === "debit"
                && (d.data().includeInBudget ?? true))
      .reduce((sum, d) => sum + (d.data().balance ?? 0), 0);

    const unallocated =
      totalWalletBalance -
      envelopes.reduce((s, e) => s + e.remainingAmount, 0) -
      goals.reduce((s, g) => s + g.currentAmount, 0);

    // Build plain-text financial snapshot for the LLM
    const snapshot = [
      `Ready to Assign: ₱${unallocated.toFixed(2)}`,
      `\nEnvelopes:\n${envelopes.map(e =>
        `- ${e.name} (budget: ₱${e.budgetAmount}, remaining: ₱${e.remainingAmount})`).join("\n")}`,
      `\nUnpaid Bills:\n${bills.length
        ? bills.map(b => `- ${b.name}: ₱${b.amount}, due ${b.dueDate}`).join("\n") : "None"}`,
      `\nGoals:\n${goals.length
        ? goals.map(g => `- ${g.title}: ₱${g.currentAmount} / ₱${g.targetAmount}`).join("\n") : "None"}`,
    ].join("");

    const response = await axios.post(
      "https://openrouter.ai/api/v1/chat/completions",
      {
        model: "openai/gpt-5-mini", max_tokens: 800, temperature: 0.3,
        messages: [
          { role: "system", content: SUGGESTIONS_SYSTEM_PROMPT },
          { role: "user",   content: snapshot },
        ],
      },
      { headers: { Authorization: `Bearer ${process.env.OPENROUTER_API_KEY}` } }
    );

    // Returns: [{ title, subtitle, actionType, actionLabel, color, billId, envelopeId, amount }]
    const cleaned = response.data.choices[0].message.content
      .trim().replace(/^```json?\n?/, "").replace(/\n?```$/, "");
    const suggestions = JSON.parse(cleaned.match(/\[[\s\S]*\]/)?.[0] ?? cleaned);
    trackTokenUsage(uid, "getSmartSuggestions", response.data.usage).catch(console.error);
    return { suggestions };
  }
);
```

---

## B.4 — AI Feature 4: Spending Prediction Alerts (`spendingPrediction`)

```typescript
// functions/src/spending_prediction.ts — spendingPrediction (core excerpt)
export const spendingPrediction = onSchedule(
  { schedule: "0 8 * * *", timeZone: "Asia/Manila", secrets: ["OPENROUTER_API_KEY"] },
  async () => {
    const usersSnap = await admin.firestore().collection("users").get();

    for (const userDoc of usersSnap.docs) {
      const userId  = userDoc.id;
      const token   = userDoc.data().fcmToken as string | undefined;

      const envelopesSnap = await admin.firestore()
        .collection("users").doc(userId)
        .collection("envelopes").where("budgetAmount", ">", 0).get();

      for (const envelopeDoc of envelopesSnap.docs) {
        const { name: envelopeName, budgetAmount, resetPeriod } = envelopeDoc.data();
        const envelopeId = envelopeDoc.id;

        const now         = new Date();
        const periodStart = getPeriodStartDate(resetPeriod, now);
        const totalDays   = getTotalDaysInPeriod(resetPeriod, periodStart);
        const daysElapsed = Math.floor((now.getTime() - periodStart.getTime()) / 86400000);
        if (daysElapsed < 2) continue; // need at least 2 days of data

        // Sum transactions in current period
        const txSnap = await admin.firestore()
          .collection("users").doc(userId).collection("transactions")
          .where("envelopeId", "==", envelopeId)
          .where("timestamp", ">=", admin.firestore.Timestamp.fromDate(periodStart))
          .get();
        const totalSpent = txSnap.docs.reduce((s, d) => s + ((d.data().amount as number) ?? 0), 0);

        // Calculate velocity and projected total spend
        const velocity  = calculateSpendingVelocity(totalSpent, daysElapsed); 
        const projected = projectTotalSpending(velocity, totalDays);
        if (projected <= budgetAmount) continue;

        const overspendAmount = projected - budgetAmount;
        const periodLabel     = resetPeriod === "weekly" ? "week"
          : resetPeriod === "daily" ? "day" : "month";

        // Ask LLM for a natural-language insight
        let notificationBody: string;
        try {
          const prompt =
            `The user has an envelope budget "${envelopeName}" of ₱${budgetAmount.toFixed(2)} ` +
            `for this ${periodLabel}. At ₱${velocity.toFixed(2)}/day over ${daysElapsed} days, ` +
            `they will spend ₱${projected.toFixed(2)} — ₱${overspendAmount.toFixed(2)} over budget. ` +
            `Give a 1-2 sentence insight and one actionable suggestion. Be specific and encouraging.`;

          const response = await axios.post(
            "https://openrouter.ai/api/v1/chat/completions",
            { model: "openai/gpt-5-mini", max_tokens: 200, temperature: 0.5,
              messages: [{ role: "user", content: prompt }] },
            { headers: { Authorization: `Bearer ${process.env.OPENROUTER_API_KEY}` }, timeout: 30000 }
          );
          notificationBody =
            response.data.choices?.[0]?.message?.content?.trim() ||
            `You'll likely overspend on ${envelopeName} by ₱${overspendAmount.toFixed(2)} this ${periodLabel}.`;
        } catch {
          // Fallback to template message if API fails
          notificationBody =
            `Based on your pattern, you'll likely overspend on ${envelopeName} ` +
            `by ₱${overspendAmount.toFixed(2)} this ${periodLabel}.`;
        }

        // Save notification to Firestore and push via FCM
        await admin.firestore()
          .collection("users").doc(userId).collection("notifications").add({
            type: "ai_prediction", envelopeId,
            projectedOverspend: overspendAmount,
            title: "Spending Prediction 🔮",
            body: notificationBody,
            isRead: false,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
          });

        if (token) {
          await admin.messaging().send({
            token,
            notification: { title: "Spending Prediction 🔮", body: notificationBody },
            data: { envelopeId, projectedOverspend: overspendAmount.toFixed(2) },
          });
        }
      }
    }
  }
);

// Utility functions used above
export function calculateSpendingVelocity(totalSpent: number, daysElapsed: number): number {
  return totalSpent / daysElapsed; // average ₱ spent per day
}

export function projectTotalSpending(velocity: number, totalDaysInPeriod: number): number {
  return velocity * totalDaysInPeriod; // projected total for full period
}
```
