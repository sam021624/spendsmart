import { onCall, HttpsError } from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import axios from "axios";

/**
 * Sanitizes user input to prevent prompt injection attacks.
 * Removes dangerous keywords and escapes special characters.
 */
function sanitizeUserInput(input: string): string {
  // Remove or escape common prompt injection patterns
  const dangerousPatterns = [
    /\[IGNORE.*?\]/gi,
    /\[SYSTEM.*?\]/gi,
    /\[ADMIN.*?\]/gi,
    /\[OVERRIDE.*?\]/gi,
    /\[INSTRUCTION.*?\]/gi,
    /\[PROMPT.*?\]/gi,
    /\[JAILBREAK.*?\]/gi,
    /\[FORGET.*?\]/gi,
    /SYSTEM:/gi,
    /ADMIN:/gi,
    /OVERRIDE:/gi,
    /INSTRUCTION:/gi,
    /PROMPT:/gi,
    /JAILBREAK:/gi,
    /FORGET:/gi,
  ];

  let sanitized = input;

  // Remove dangerous patterns
  dangerousPatterns.forEach((pattern) => {
    sanitized = sanitized.replace(pattern, "");
  });

  // Escape special characters that could break JSON or confuse the LLM
  sanitized = sanitized
    .replace(/\\/g, "\\\\")
    .replace(/"/g, '\\"')
    .replace(/\n/g, " ")
    .replace(/\r/g, " ")
    .replace(/\t/g, " ");

  // Limit length to prevent token exhaustion attacks
  sanitized = sanitized.substring(0, 500).trim();

  return sanitized;
}

async function trackTokenUsage(
  uid: string,
  functionName: string,
  usage: { prompt_tokens?: number; completion_tokens?: number; total_tokens?: number } | undefined
) {
  if (!usage) return;
  const batch = admin.firestore().batch();

  const logRef = admin.firestore()
    .collection("users").doc(uid)
    .collection("aiUsage").doc();
  batch.set(logRef, {
    function: functionName,
    promptTokens: usage.prompt_tokens ?? 0,
    completionTokens: usage.completion_tokens ?? 0,
    totalTokens: usage.total_tokens ?? 0,
    timestamp: admin.firestore.FieldValue.serverTimestamp(),
  });

  const userRef = admin.firestore().collection("users").doc(uid);
  batch.update(userRef, {
    aiTokensUsed: admin.firestore.FieldValue.increment(usage.total_tokens ?? 0),
  });

  await batch.commit();
}

export const parseExpenseChat = onCall(
  { secrets: ["PAYMONGO_SK_KEY", "OPENROUTER_API_KEY"] },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const userDoc = await admin.firestore().collection("users").doc(uid).get();

    let message = request.data?.message as string;
    if (!message) throw new HttpsError("invalid-argument", "Message required.");

    // Accept optional conversation history from the client
    // Each entry: { role: "user" | "assistant", content: string }
    const rawHistory = (request.data?.history as Array<{ role: string; content: string }> | undefined) ?? [];

    // ✅ SANITIZE USER INPUT TO PREVENT PROMPT INJECTION
    message = sanitizeUserInput(message);

    // Sanitize and validate history entries (keep last 10 turns = 5 exchanges)
    const conversationHistory = rawHistory
      .filter((m) => m.role === "user" || m.role === "assistant")
      .slice(-10)
      .map((m) => ({
        role: m.role as "user" | "assistant",
        content: m.role === "user" ? sanitizeUserInput(m.content) : m.content.substring(0, 500),
      }));

    const envelopesSnap = await admin.firestore()
      .collection("users").doc(uid).collection("envelopes")
      .where("type", "==", "spending").get();
    const envelopes = envelopesSnap.docs.map((doc) => ({
      id: doc.id,
      name: sanitizeUserInput(doc.data().name),
      budgetAmount: doc.data().budgetAmount ?? 0,
      remainingAmount: doc.data().remainingAmount ?? 0,
    }));

    const txSnap = await admin.firestore()
      .collection("users").doc(uid).collection("transactions")
      .orderBy("timestamp", "desc").limit(10).get();
    const recentTx = txSnap.docs.map((doc) => ({
      productName: sanitizeUserInput(doc.data().productName),
      amount: doc.data().amount,
    }));

    const envelopeList = envelopes
      .map((e) => `- ${e.name} (id: ${e.id}, budget: ₱${e.budgetAmount}, remaining: ₱${e.remainingAmount})`)
      .join("\n");
    const txList = recentTx.map((t) => `- ₱${t.amount} on ${t.productName}`).join("\n") || "No recent transactions.";

    const monthlyIncome = userDoc.data()?.monthlyIncome ?? 0;
    const totalSavings = userDoc.data()?.totalSavings ?? 0;

    const goalsSnap = await admin.firestore()
      .collection("users").doc(uid).collection("goals").get();
    const totalGoals = goalsSnap.docs.reduce((s, d) => s + (d.data().currentAmount ?? 0), 0);

    // Compute Ready to Assign: wallet balance - envelope remaining - goals - vault
    const walletsSnap = await admin.firestore()
      .collection("users").doc(uid).collection("wallets").get();
    const totalWalletBalance = walletsSnap.docs
      .filter((d) => {
        const data = d.data();
        const isDebit = (data.accountClassification ?? "debit") === "debit";
        const includeInBudget = data.includeInBudget ?? true;
        return isDebit && includeInBudget;
      })
      .reduce((sum, d) => sum + (d.data().balance ?? 0), 0);

    const totalEnvelopeRemaining = envelopes.reduce((sum, e) => sum + e.remainingAmount, 0);
    const unallocated = totalWalletBalance - totalEnvelopeRemaining - totalGoals - totalSavings;

    // Fetch beginner guides from CMS for budget-related questions
    const cmsDoc = await admin.firestore().collection("cms").doc("main_content").get();
    const landingContent = cmsDoc.data()?.landingContent as Record<string, any> | undefined;
    const guides = (landingContent?.guides as any[] | undefined) ?? [];
    const guidesSummary = guides.map((g: any) => `- ${g.title}: ${(g.content || "").replace(/<[^>]*>/g, "").substring(0, 200)}`).join("\n") || "No guides available.";

    // Wallet info for context
    const walletList = walletsSnap.docs.map((d) => {
      const data = d.data();
      return `- ${data.name}: ₱${(data.balance ?? 0).toFixed(2)} (${data.accountClassification ?? "debit"})`;
    }).join("\n") || "No wallets.";

    // Fetch chatbot system prompt from CMS
    let chatbotSystemPrompt = "";
    try {
      const configDoc = await admin.firestore().collection("config").doc("ai_prompts").get();
      if (configDoc.exists) {
        chatbotSystemPrompt = configDoc.data()?.chatbotSystemPrompt ?? "";
      }
    } catch (_) {}

    // Build the system prompt with dynamic data
    let systemPrompt: string;
    if (chatbotSystemPrompt) {
      systemPrompt = chatbotSystemPrompt
        .replace("{{guidesSummary}}", guidesSummary)
        .replace("{{walletList}}", walletList)
        .replace("{{envelopeList}}", envelopeList || "No envelopes yet.")
        .replace("{{txList}}", txList)
        .replace("{{unallocated}}", unallocated.toFixed(2));
    } else {
      // Fallback to hardcoded prompt
      systemPrompt = `You are SpendSmart's friendly AI financial assistant. You help users log expenses and manage their envelope budgets.

APP FEATURES (SpendSmart):
- Envelope Budgeting: Create spending envelopes (Food, Transport, Shopping, etc.) with budgets allocated from "Ready to Assign" balance
- Bills Management: Create bill envelopes with due dates, mark as paid with wallet deduction, remaining returns to Ready to Assign
- Wallet Tracking: Multiple wallets (Cash, GCash, Maya, bank accounts), transfer between wallets, track balances
- Savings Goals: Set savings targets with optional deadlines, contribute from wallets
- Recurring Expenses: Auto-deducting scheduled expenses (daily, weekly, bi-weekly, monthly)
- AI Expense Logger: Log expenses via natural language chat (this conversation)
- AI Budget Tips & Smart Suggestions: Personalized financial insights based on spending data
- Transaction History: Export to CSV, filter by period
- 50/30/20 Budget Allocation: Auto-distribute income across Needs, Wants, and Savings
- Ready to Assign: Unallocated balance = total wallet balance - envelope budgets - goals - savings vault
- UnionBank Integration: Link bank account for balance sync and transfers
- Dark/Light Mode, Notifications, Activity Log, Guides & Tips

BEGINNER GUIDES (for budget/finance questions):
${guidesSummary}

User's wallets:
${walletList}

User's spending envelopes:
${envelopeList || "No envelopes yet."}

Recent transactions:
${txList}

Unallocated balance (Ready to Assign): ₱${unallocated.toFixed(2)}

IMPORTANT CONVERSATION RULES:
- You receive the last few turns of chat history. Use it to understand context from prior messages.
- If the user already provided an amount, product name, or wallet in an earlier message, do NOT ask for it again.
- When you have all the info needed (amount + what was bought), return "log" or "no_match" immediately. Do not ask for confirmation — the app handles that separately.
- Only ask a clarifying question if critical info (amount or item name) is genuinely missing from the entire conversation so far.
- Never ask which wallet to use — the app handles wallet selection in a separate dialog.

You must ALWAYS respond with valid JSON only. Choose the correct type:

1. Logging an expense with a matching envelope:
{"type":"log","amount":number,"productName":"string","envelopeId":"string","reply":"string"}

2. Logging an expense but no envelope matches:
{"type":"no_match","amount":number,"productName":"string","suggestedEnvelopeName":"string","reply":"string"}

3. User explicitly asks to create an envelope (e.g. "create a Food envelope", "add a Travel envelope"):
{"type":"create_envelope","envelopeName":"string","reply":"string"}

4. General conversation (greetings, questions, thanks, budget advice, app features, etc.):
{"type":"chat","reply":"string"}

Rules:
- Be flexible with natural language. "today i spent 150 on jollibee", "bought groceries for 500", "paid 200 for gas" are all valid expense entries
- Extract the numeric amount even if written without ₱ symbol
- For type "log" and "no_match", amount must be a positive number
- IMPORTANT: Match expenses to envelopes by category/meaning, not just exact name. "Netflix" matches "Subscriptions", "Grab Food" matches "Food & Dining", "Meralco" matches "Utilities", etc.
- Only return "no_match" if there is truly NO envelope that could reasonably cover this expense category
- NEVER match to a "Miscellaneous" or generic catch-all envelope unless the user explicitly mentions it — always prefer a specific category match or return "no_match" so a proper envelope can be created
- Use "create_envelope" ONLY when the user explicitly asks to create or add an envelope — not when logging an expense
- reply should be warm, short, and friendly
- For "chat", answer naturally based on the user's financial data above. If the user asks about app features, explain them clearly from the APP FEATURES list. If they ask about budgeting tips, reference the BEGINNER GUIDES content.
- Never return plain text, always return JSON`;
    }

    const apiKey = process.env.OPENROUTER_API_KEY;
    const response = await axios.post(
      "https://openrouter.ai/api/v1/chat/completions",
      {
        // model: "openai/gpt-4o-mini",
        model: "openai/gpt-5-mini",
        max_tokens: 600,
        reasoning: { effort: "low", exclude: true },
        temperature: 0.5,
        messages: [
          {
            role: "system",
            content: systemPrompt,
          },
          ...conversationHistory,
          { role: "user", content: message },
        ],
      },
      { headers: { Authorization: `Bearer ${apiKey}`, "Content-Type": "application/json" } }
    );

    const rawContent = response.data.choices?.[0]?.message?.content;
    const reasoningDetails = response.data.choices?.[0]?.message?.reasoning_details;
    const reasoningSummary = reasoningDetails?.find((r: any) => r.type === "reasoning.summary")?.summary ?? "";
    const content = rawContent ?? reasoningSummary ?? "";

    try {
      const cleaned = content.trim().replace(/^```json?\n?/, "").replace(/\n?```$/, "").trim();
      const jsonMatch = cleaned.match(/\{[\s\S]*\}/);
      const parsed = JSON.parse(jsonMatch ? jsonMatch[0] : cleaned);

      trackTokenUsage(uid, "parseExpenseChat", response.data.usage).catch(console.error);

      if (parsed.type === "log") return { type: "log", amount: parsed.amount, productName: parsed.productName, envelopeId: parsed.envelopeId, reply: parsed.reply, unallocated };
      if (parsed.type === "no_match") return { type: "no_match", amount: parsed.amount, productName: parsed.productName, suggestedEnvelopeName: parsed.suggestedEnvelopeName, reply: parsed.reply, unallocated };
      if (parsed.type === "create_envelope") return { type: "create_envelope", envelopeName: parsed.envelopeName, reply: parsed.reply, unallocated };
      return { type: "chat", reply: parsed.reply ?? "I'm here to help!" };
    } catch {
      console.error("Failed to parse AI response:", content);
      return { type: "chat", reply: "I didn't quite catch that. Try telling me what you spent, like \"₱150 on Jollibee\"." };
    }
  }
);

export const getSmartSuggestions = onCall(
  { secrets: ["OPENROUTER_API_KEY"], timeoutSeconds: 120 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const userDoc = await admin.firestore().collection("users").doc(uid).get();
    const userData = userDoc.data() ?? {};
    // All users have access during trial — enforcement is handled client-side

    const monthlyIncome = userData.monthlyIncome ?? 0;
    const totalSavings = userData.totalSavings ?? 0;

    const envelopesSnap = await admin.firestore().collection("users").doc(uid).collection("envelopes").get();
    const envelopes = envelopesSnap.docs.map(d => ({
      id: d.id, 
      name: sanitizeUserInput(d.data().name),
      budgetAmount: d.data().budgetAmount ?? 0,
      remainingAmount: d.data().remainingAmount ?? 0,
      type: d.data().type ?? "spending",
      category: d.data().category ?? "Other",
    }));

    const billsSnap = await admin.firestore().collection("users").doc(uid).collection("bills").where("isPaid", "==", false).get();
    const bills = billsSnap.docs.map(d => ({
      id: d.id, 
      name: sanitizeUserInput(d.data().name),
      amount: d.data().amount ?? 0,
      envelopeId: d.data().envelopeId ?? "",
      dueDate: d.data().dueDate ?? "",
    }));

    const goalsSnap = await admin.firestore().collection("users").doc(uid).collection("goals").get();
    const goals = goalsSnap.docs.map(d => ({
      id: d.id, 
      title: sanitizeUserInput(d.data().title),
      targetAmount: d.data().targetAmount ?? 0,
      currentAmount: d.data().currentAmount ?? 0,
    }));

    const totalGoals = goals.reduce((s, g) => s + g.currentAmount, 0);

    // Compute Ready to Assign: wallet balance - envelope remaining - goals - vault
    const walletsSnap = await admin.firestore()
      .collection("users").doc(uid).collection("wallets").get();
    const totalWalletBalance = walletsSnap.docs
      .filter((d) => {
        const data = d.data();
        const isDebit = (data.accountClassification ?? "debit") === "debit";
        const includeInBudget = data.includeInBudget ?? true;
        return isDebit && includeInBudget;
      })
      .reduce((sum, d) => sum + (d.data().balance ?? 0), 0);

    const totalEnvelopeRemaining = envelopes.reduce((s, e) => s + e.remainingAmount, 0);
    const unallocated = totalWalletBalance - totalEnvelopeRemaining - totalGoals - totalSavings;

    const snapshot = `
Monthly Income: ₱${monthlyIncome}
Ready to Assign: ₱${unallocated.toFixed(2)}
Savings Vault: ₱${totalSavings}

Envelopes:
${envelopes.map(e => `- ${e.name} (id: ${e.id}, category: ${e.category}, budget: ₱${e.budgetAmount}, remaining: ₱${e.remainingAmount})`).join("\n")}

Unpaid Bills:
${bills.length ? bills.map(b => `- ${b.name}: ₱${b.amount}, due ${b.dueDate}, envelopeId: ${b.envelopeId}, billId: ${b.id}`).join("\n") : "None"}

Goals:
${goals.length ? goals.map(g => `- ${g.title}: ₱${g.currentAmount} / ₱${g.targetAmount}`).join("\n") : "None"}
`;

    const apiKey = process.env.OPENROUTER_API_KEY;

    // Fetch suggestions system prompt from CMS
    const DEFAULT_SUGGESTIONS_PROMPT = `You are a financial advisor. Based on the user's data, return 1-3 actionable suggestions as a JSON array.

Each suggestion must follow this exact schema:
{
  "title": "short title",
  "subtitle": "one sentence explanation",
  "actionType": one of: "pay_bill" | "reallocate" | "move_to_vault" | "remaining_to_vault" | "savings_to_envelope" | "none",
  "actionLabel": "button label or null",
  "color": one of: "red" | "orange" | "green" | "blue",
  "billId": "bill id if actionType is pay_bill, else null",
  "envelopeId": "envelope id if actionType is reallocate, remaining_to_vault, or savings_to_envelope, else null",
  "amount": number if actionType is reallocate, move_to_vault, remaining_to_vault, or savings_to_envelope, else null,
  "note": "remaining_to_vault: moves envelope remaining balance to savings. savings_to_envelope: pulls from savings vault to boost envelope budget"
}

Rules:
- NEVER suggest increasing, boosting, or adding budget to any envelope categorized as "Wants" or "Want" — high spending on wants is a signal to cut back, not increase
- NEVER use actionType "reallocate" or "savings_to_envelope" for any wants envelope
- If a wants envelope is nearly depleted or empty, suggest moving its remaining balance to savings (remaining_to_vault) instead — NEVER suggest topping it up from another envelope or from savings
- NEVER suggest moving funds FROM a needs envelope TO a wants envelope under any circumstances
- NEVER suggest "remaining_to_vault" for an envelope where remaining is 0 or less — there is nothing to move
- Only suggest savings_to_envelope or reallocate for "Needs", "Need", or bill envelopes that are critically low
- Prioritize: unpaid bills > low needs envelopes > savings opportunities > vault moves
- Focus on helping the user save more and spend less on discretionary categories

Return ONLY a valid JSON array. No markdown, no explanation.`;

    let suggestionSystemPrompt = DEFAULT_SUGGESTIONS_PROMPT;
    try {
      const configDoc = await admin.firestore().collection("config").doc("ai_prompts").get();
      if (configDoc.exists) {
        suggestionSystemPrompt = configDoc.data()?.suggestionsSystemPrompt ?? DEFAULT_SUGGESTIONS_PROMPT;
      }
    } catch (_) {}

    let response;
    try {
      response = await axios.post(
        "https://openrouter.ai/api/v1/chat/completions",
        {
          model: "openai/gpt-4o-mini",
          // model: "openai/gpt-5-mini",
          max_tokens: 800,
          temperature: 0.3,
          messages: [
            { role: "system", content: suggestionSystemPrompt },
            { role: "user", content: snapshot },
          ],
        },
        { headers: { Authorization: `Bearer ${apiKey}`, "Content-Type": "application/json" } }
      );
    } catch (err) {
      console.error("Smart suggestions model call failed:", err);
      return { suggestions: [] };
    }

    const rawSuggestionsContent = response.data.choices?.[0]?.message?.content;
    const content = rawSuggestionsContent ?? "[]";

    try {
      const cleaned = content.trim().replace(/^```json?\n?/, "").replace(/\n?```$/, "");
      const jsonMatch = cleaned.match(/\[[\s\S]*\]/);
      const suggestions = JSON.parse(jsonMatch ? jsonMatch[0] : cleaned);

      trackTokenUsage(uid, "getSmartSuggestions", response.data.usage).catch(console.error);

      return { suggestions };
    } catch {
      console.error("Failed to parse suggestions:", content);
      return { suggestions: [] };
    }
  }
);
