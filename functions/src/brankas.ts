import { onCall, HttpsError } from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import axios from "axios";

const BRANKAS_SANDBOX_HOST = "https://direct.sandbox.bnk.to";

/**
 * Initiates bank account linking flow.
 * Returns a login URL where user authenticates with their bank.
 */
export const initiateBankLinking = onCall(
  { secrets: ["BRANKAS_API_KEY", "BRANKAS_DESTINATION_ACCOUNT_ID"], timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const bankCode = request.data?.bankCode as string;

    if (!bankCode) {
      throw new HttpsError("invalid-argument", "Bank code required.");
    }

    const apiKey = process.env.BRANKAS_API_KEY;
    if (!apiKey) {
      throw new HttpsError("internal", "BRANKAS_API_KEY not configured.");
    }

    const destinationAccountId = (process.env.BRANKAS_DESTINATION_ACCOUNT_ID || "").trim();
    if (!destinationAccountId) {
      throw new HttpsError("internal", "BRANKAS_DESTINATION_ACCOUNT_ID not configured.");
    }

    try {
      console.log(`[initiateBankLinking] Starting for uid=${uid}, bankCode=${bankCode}`);
      console.log(`[initiateBankLinking] destinationAccountId="${destinationAccountId}" (len=${destinationAccountId.length})`);

      // Initiate checkout using the correct Brankas Direct API payload structure
      // reference_id must be max 36 chars — use a short UUID
      const referenceId = crypto.randomUUID();
      const response = await axios.post(
        `${BRANKAS_SANDBOX_HOST}/v1/checkout`,
        {
          customer: {
            fname: "SpendSmart",
            lname: "User",
            email: "user@spendsmart.app",
          },
          reference_id: referenceId,
          amount: {
            cur: "PHP",
            num: "100", // PHP 1.00 in minor units (centavos) - minimum for sandbox
          },
          from: {
            country: "PH",
            bank_code: bankCode,
          },
          memo: "SpendSmart bank account linking",
          destination_account_id: destinationAccountId,
          client: {
            display_name: "SpendSmart",
            return_url: `https://spendsmart-5b05d.firebaseapp.com/bank-callback?uid=${uid}&ref=${referenceId}`,
            fail_url: `https://spendsmart-5b05d.firebaseapp.com/bank-callback?uid=${uid}&ref=${referenceId}&status=failed`,
          },
        },
        {
          headers: {
            "x-api-key": apiKey,
            "Content-Type": "application/json",
          },
        }
      );

      const loginUrl = response.data.redirect_uri || response.data.short_redirect_uri;
      const transactionId = response.data.transaction_id || referenceId;

      console.log(`[initiateBankLinking] Success! transactionId=${transactionId}, loginUrl=${loginUrl}`);

      // Store reference for later retrieval
      await admin.firestore().collection("users").doc(uid).update({
        brankasBankLinkingRef: transactionId,
        brankasBankCode: bankCode,
        brankasLinkingInitiatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return { loginUrl, referenceId: transactionId };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[initiateBankLinking] Error:", JSON.stringify(errorMsg));
      console.error("[initiateBankLinking] HTTP status:", error.response?.status);
      throw new HttpsError("internal", `Failed to initiate bank linking: ${JSON.stringify(errorMsg)}`);
    }
  }
);

/**
 * Completes bank account linking after user authenticates.
 * Exchanges reference ID for access token.
 */
export const completeBankLinking = onCall(
  { secrets: ["BRANKAS_API_KEY"], timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const referenceId = request.data?.referenceId as string;

    if (!referenceId) {
      throw new HttpsError("invalid-argument", "Reference ID required.");
    }

    const apiKey = process.env.BRANKAS_API_KEY;
    if (!apiKey) {
      throw new HttpsError("internal", "BRANKAS_API_KEY not configured.");
    }

    try {
      console.log(`[completeBankLinking] Completing for uid=${uid}, referenceId=${referenceId}`);

      // Get the transaction details using the transaction ID
      const response = await axios.get(
        `${BRANKAS_SANDBOX_HOST}/v1/transaction/${referenceId}`,
        {
          headers: {
            "x-api-key": apiKey,
            "Content-Type": "application/json",
          },
        }
      );

      const transaction = response.data;
      if (!transaction) {
        throw new HttpsError("internal", "Transaction not found.");
      }

      const accessToken = referenceId; // Use transaction ID as access token
      const accountNumber = transaction.account_number || transaction.from?.identifier || "unknown";
      const bankCode = transaction.bank_code || transaction.from?.bank_code || "unknown";

      console.log(`[completeBankLinking] Got access token for account=${accountNumber}`);

      // Store access token securely
      await admin.firestore().collection("users").doc(uid).update({
        brankasAccessToken: accessToken,
        brankasAccountNumber: accountNumber,
        brankasBankCode: bankCode,
        brankasLinkedAt: admin.firestore.FieldValue.serverTimestamp(),
        brankasBankLinkingRef: admin.firestore.FieldValue.delete(),
      });

      return { success: true, message: "Bank account linked successfully." };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[completeBankLinking] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", `Failed to complete bank linking: ${JSON.stringify(errorMsg)}`);
    }
  }
);

/**
 * Fetches bank account balance and recent transactions.
 */
export const getBankData = onCall(
  { secrets: ["BRANKAS_API_KEY"], timeoutSeconds: 60 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const userDoc = await admin.firestore().collection("users").doc(uid).get();
    const userData = userDoc.data();

    if (!userData?.brankasAccessToken) {
      throw new HttpsError("failed-precondition", "Bank account not linked.");
    }

    const apiKey = process.env.BRANKAS_API_KEY;
    if (!apiKey) {
      throw new HttpsError("internal", "BRANKAS_API_KEY not configured.");
    }

    try {
      console.log(`[getBankData] Fetching for uid=${uid}`);

      const accessToken = userData.brankasAccessToken;

      // Get account balance
      const balanceResponse = await axios.post(
        `${BRANKAS_SANDBOX_HOST}/api/v1/balance/get`,
        {
          access_token: accessToken,
        },
        {
          headers: {
            "x-api-key": apiKey,
            "Content-Type": "application/json",
          },
        }
      );

      const balance = balanceResponse.data.balance ?? 0;
      const currency = balanceResponse.data.currency ?? "PHP";

      console.log(`[getBankData] Balance: ${balance} ${currency}`);

      // Get transaction history (last 90 days)
      const fromDate = new Date(Date.now() - 90 * 24 * 60 * 60 * 1000);
      const toDate = new Date();

      const txResponse = await axios.post(
        `${BRANKAS_SANDBOX_HOST}/api/v1/transactions/get`,
        {
          access_token: accessToken,
          from_date: fromDate.toISOString().split("T")[0],
          to_date: toDate.toISOString().split("T")[0],
        },
        {
          headers: {
            "x-api-key": apiKey,
            "Content-Type": "application/json",
          },
        }
      );

      const transactions = (txResponse.data.transactions || []).map((tx: any) => ({
        id: tx.id,
        date: tx.date,
        description: tx.description,
        amount: tx.amount,
        type: tx.type, // "debit" or "credit"
        balance: tx.balance,
      }));

      console.log(`[getBankData] Fetched ${transactions.length} transactions`);

      // Update last sync time
      await admin.firestore().collection("users").doc(uid).update({
        brankasLastSyncedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return { balance, currency, transactions };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[getBankData] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", "Failed to fetch bank data.");
    }
  }
);

/**
 * Unlinks bank account (removes access token).
 */
export const unlinkBankAccount = onCall(
  { secrets: ["BRANKAS_API_KEY"], timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;

    try {
      console.log(`[unlinkBankAccount] Unlinking for uid=${uid}`);

      await admin.firestore().collection("users").doc(uid).update({
        brankasAccessToken: admin.firestore.FieldValue.delete(),
        brankasAccountNumber: admin.firestore.FieldValue.delete(),
        brankasBankCode: admin.firestore.FieldValue.delete(),
        brankasLinkedAt: admin.firestore.FieldValue.delete(),
        brankasLastSyncedAt: admin.firestore.FieldValue.delete(),
      });

      return { success: true, message: "Bank account unlinked." };
    } catch (error: any) {
      console.error("[unlinkBankAccount] Error:", error.message);
      throw new HttpsError("internal", "Failed to unlink bank account.");
    }
  }
);
