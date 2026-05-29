import { onCall, HttpsError } from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import axios from "axios";

const FINVERSE_SANDBOX_HOST = "https://api.prod.finverse.net";

/**
 * Gets a Finverse customer access token using client credentials.
 * This is a server-side token used to call Finverse APIs on behalf of the app.
 */
async function getCustomerAccessToken(): Promise<string> {
  const clientId = (process.env.FINVERSE_CLIENT_ID || "").trim();
  const clientSecret = (process.env.FINVERSE_CLIENT_SECRET || "").trim();

  if (!clientId || !clientSecret) {
    throw new HttpsError("internal", "Finverse credentials not configured.");
  }

  const response = await axios.post(
    `${FINVERSE_SANDBOX_HOST}/auth/customer/token`,
    {
      client_id: clientId,
      client_secret: clientSecret,
      grant_type: "client_credentials",
    },
    { headers: { "Content-Type": "application/json" } }
  );

  return response.data.access_token as string;
}

/**
 * Initiates bank account linking via Finverse.
 * Returns a link_url where the user authenticates with their bank.
 */
export const initiateBankLinking = onCall(
  { secrets: ["FINVERSE_CLIENT_ID", "FINVERSE_CLIENT_SECRET"], timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const institutionId = request.data?.institutionId as string | undefined;

    try {
      console.log(`[initiateBankLinking] Starting for uid=${uid}, institutionId=${institutionId ?? "none"}`);

      const customerToken = await getCustomerAccessToken();
      const clientId = (process.env.FINVERSE_CLIENT_ID || "").trim();
      const redirectUri = `https://spendsmart-5b05d.web.app/bank-callback`;

      const response = await axios.post(
        `${FINVERSE_SANDBOX_HOST}/link/token`,
        {
          client_id: clientId,
          user_id: uid,
          redirect_uri: redirectUri,
          state: uid,
          response_mode: "query",
          response_type: "code",
          grant_type: "client_credentials",
          ui_mode: "redirect",
          ...(institutionId ? { institution_id: institutionId } : {}),
        },
        {
          headers: {
            Authorization: `Bearer ${customerToken}`,
            "Content-Type": "application/json",
          },
        }
      );

      const linkUrl = response.data.link_url as string;

      console.log(`[initiateBankLinking] Got link URL for uid=${uid}`);

      // Store the linking initiation timestamp
      await admin.firestore().collection("users").doc(uid).update({
        finverseLinkingInitiatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return { loginUrl: linkUrl, referenceId: uid };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[initiateBankLinking] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", `Failed to initiate bank linking: ${JSON.stringify(errorMsg)}`);
    }
  }
);

/**
 * Completes bank account linking after user authenticates via Finverse Link UI.
 * Exchanges the authorization code for a login identity access token,
 * then fetches account info.
 */
export const completeBankLinking = onCall(
  { secrets: ["FINVERSE_CLIENT_ID", "FINVERSE_CLIENT_SECRET"], timeoutSeconds: 60 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const code = request.data?.code as string;

    if (!code) {
      throw new HttpsError("invalid-argument", "Authorization code required.");
    }

    try {
      console.log(`[completeBankLinking] Exchanging code for uid=${uid}`);

      const clientId = (process.env.FINVERSE_CLIENT_ID || "").trim();
      const redirectUri = `https://spendsmart-5b05d.web.app/bank-callback`;

      // First get a customer access token
      const customerToken = await getCustomerAccessToken();

      // Exchange authorization code for login identity access token
      const tokenResponse = await axios.post(
        `${FINVERSE_SANDBOX_HOST}/auth/token`,
        new URLSearchParams({
          client_id: clientId,
          code: code,
          redirect_uri: redirectUri,
          grant_type: "authorization_code",
        }),
        {
          headers: {
            "Content-Type": "application/x-www-form-urlencoded",
            Authorization: `Bearer ${customerToken}`,
          },
        }
      );

      const loginIdentityToken = tokenResponse.data.access_token as string;
      const loginIdentityId = tokenResponse.data.login_identity_id as string;

      console.log(`[completeBankLinking] Got login identity token, id=${loginIdentityId}`);

      // Poll login identity status until data is ready (max 30s)
      let status = "";
      for (let i = 0; i < 10; i++) {
        const identityResp = await axios.get(
          `${FINVERSE_SANDBOX_HOST}/login_identity`,
          { headers: { Authorization: `Bearer ${loginIdentityToken}` } }
        );
        status = identityResp.data.login_identity?.status ?? "";
        if (
          status === "DATA_RETRIEVAL_COMPLETE" ||
          status === "DATA_RETRIEVAL_PARTIALLY_SUCCESSFUL" ||
          status === "ERROR"
        ) break;
        await new Promise((r) => setTimeout(r, 3000));
      }

      console.log(`[completeBankLinking] Login identity status=${status}`);

      // Fetch accounts
      const accountsResp = await axios.get(
        `${FINVERSE_SANDBOX_HOST}/accounts`,
        { headers: { Authorization: `Bearer ${loginIdentityToken}` } }
      );

      const accounts = accountsResp.data.accounts ?? [];
      const primaryAccount = accounts[0];
      console.log(`[completeBankLinking] Raw account:`, JSON.stringify(primaryAccount ?? {}));
      const accountNumber = primaryAccount?.account_number_masked ?? primaryAccount?.account_number?.number ?? primaryAccount?.account_number ?? "unknown";
      const bankName = primaryAccount?.account_name ?? primaryAccount?.institution?.name ?? primaryAccount?.institution_name ?? "unknown";

      // Store login identity token and account info in Firestore
      await admin.firestore().collection("users").doc(uid).update({
        finverseLoginIdentityToken: loginIdentityToken,
        finverseLoginIdentityId: loginIdentityId,
        finverseAccountNumber: accountNumber,
        finverseBankName: bankName,
        finverseLinkedAt: admin.firestore.FieldValue.serverTimestamp(),
        finverseLinkToken: admin.firestore.FieldValue.delete(),
      });

      return { success: true, message: "Bank account linked successfully.", bankName, accountNumber };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[completeBankLinking] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", `Failed to complete bank linking: ${JSON.stringify(errorMsg)}`);
    }
  }
);

/**
 * Refreshes the login identity access token using the login identity ID.
 * Returns a fresh access token or throws if refresh fails.
 */
async function refreshLoginIdentityToken(loginIdentityId: string): Promise<string> {
  const customerToken = await getCustomerAccessToken();

  const response = await axios.post(
    `${FINVERSE_SANDBOX_HOST}/auth/token`,
    {
      grant_type: "login_identity",
      login_identity_id: loginIdentityId,
    },
    {
      headers: {
        Authorization: `Bearer ${customerToken}`,
        "Content-Type": "application/json",
      },
    }
  );

  return response.data.access_token as string;
}

/**
 * Fetches bank account balance and recent transactions from Finverse.
 * Automatically refreshes the access token if expired.
 */
export const getBankData = onCall(
  { secrets: ["FINVERSE_CLIENT_ID", "FINVERSE_CLIENT_SECRET"], timeoutSeconds: 60 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const userDoc = await admin.firestore().collection("users").doc(uid).get();
    const userData = userDoc.data();

    if (!userData?.finverseLoginIdentityId) {
      throw new HttpsError("failed-precondition", "Bank account not linked.");
    }

    const loginIdentityId = userData.finverseLoginIdentityId as string;
    let loginIdentityToken = userData.finverseLoginIdentityToken as string | undefined;

    // Helper to fetch data with a given token
    const fetchBankData = async (token: string) => {
      const accountsResp = await axios.get(
        `${FINVERSE_SANDBOX_HOST}/accounts`,
        { headers: { Authorization: `Bearer ${token}` } }
      );

      const accounts = accountsResp.data.accounts ?? [];
      const primaryAccount = accounts[0];
      console.log(`[getBankData] Raw account:`, JSON.stringify(primaryAccount ?? {}));
      const balanceObj = primaryAccount?.balance ?? {};
      const balance = parseFloat(balanceObj?.value ?? balanceObj?.available ?? balanceObj?.current ?? 0) || 0;
      const currency = "PHP";
      const bankName = primaryAccount?.account_name ?? primaryAccount?.institution?.name ?? primaryAccount?.institution_name ?? "Unknown";
      const accountNumber = primaryAccount?.account_number_masked ?? primaryAccount?.account_number?.number ?? primaryAccount?.account_number ?? "Unknown";

      const txResp = await axios.get(
        `${FINVERSE_SANDBOX_HOST}/transactions?limit=500&offset=0`,
        { headers: { Authorization: `Bearer ${token}` } }
      );

      const transactions = (txResp.data.transactions ?? []).map((tx: any) => {
        const rawAmount = parseFloat(tx.amount?.value ?? tx.amount ?? tx.value ?? 0) || 0;
        return {
          id: tx.transaction_id ?? "",
          date: tx.date ?? tx.transaction_date ?? "",
          description: tx.description ?? tx.transaction_description ?? "",
          amount: Math.abs(rawAmount),
          type: rawAmount < 0 ? "debit" : "credit",
          currency: "PHP",
          category: tx.category ?? null,
        };
      });

      return { balance, currency, bankName, accountNumber, transactions };
    };

    try {
      console.log(`[getBankData] Fetching for uid=${uid}`);

      // Try with existing token first
      if (loginIdentityToken) {
        try {
          const result = await fetchBankData(loginIdentityToken);

          await admin.firestore().collection("users").doc(uid).update({
            finverseLastSyncedAt: admin.firestore.FieldValue.serverTimestamp(),
          });

          return result;
        } catch (tokenError: any) {
          const status = tokenError.response?.status;
          // 401 or 403 means token expired — try refresh
          if (status === 401 || status === 403) {
            console.log(`[getBankData] Token expired (${status}), refreshing...`);
          } else {
            throw tokenError;
          }
        }
      }

      // Token missing or expired — refresh it
      console.log(`[getBankData] Refreshing token for loginIdentityId=${loginIdentityId}`);
      const freshToken = await refreshLoginIdentityToken(loginIdentityId);

      // Store the refreshed token
      await admin.firestore().collection("users").doc(uid).update({
        finverseLoginIdentityToken: freshToken,
      });

      // Retry with fresh token
      const result = await fetchBankData(freshToken);

      await admin.firestore().collection("users").doc(uid).update({
        finverseLastSyncedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return result;
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[getBankData] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", "Failed to fetch bank data.");
    }
  }
);

/**
 * Unlinks bank account (removes Finverse tokens from Firestore).
 */
export const unlinkBankAccount = onCall(
  { timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;

    try {
      console.log(`[unlinkBankAccount] Unlinking for uid=${uid}`);

      await admin.firestore().collection("users").doc(uid).update({
        finverseLoginIdentityToken: admin.firestore.FieldValue.delete(),
        finverseLoginIdentityId: admin.firestore.FieldValue.delete(),
        finverseAccountNumber: admin.firestore.FieldValue.delete(),
        finverseBankName: admin.firestore.FieldValue.delete(),
        finverseLinkedAt: admin.firestore.FieldValue.delete(),
        finverseLastSyncedAt: admin.firestore.FieldValue.delete(),
        finverseLinkToken: admin.firestore.FieldValue.delete(),
      });

      return { success: true, message: "Bank account unlinked." };
    } catch (error: any) {
      console.error("[unlinkBankAccount] Error:", error.message);
      throw new HttpsError("internal", "Failed to unlink bank account.");
    }
  }
);
