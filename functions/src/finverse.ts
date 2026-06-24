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

      // Try to fetch payment methods for this user
      try {
        const customerToken = await getCustomerAccessToken();
        const pmResp = await axios.get(
          `${FINVERSE_SANDBOX_HOST}/payment_methods`,
          {
            headers: { Authorization: `Bearer ${loginIdentityToken}` },
          }
        );

        const paymentMethods = pmResp.data.payment_methods ?? [];
        if (paymentMethods.length > 0) {
          const paymentMethodId = paymentMethods[0].payment_method_id;
          console.log(`[completeBankLinking] Found payment_method_id: ${paymentMethodId}`);
          await admin.firestore().collection("users").doc(uid).update({
            finversePaymentMethodId: paymentMethodId,
          });
        } else {
          console.log("[completeBankLinking] No payment methods found for this user");
        }
      } catch (pmError: any) {
        // Non-critical — payment methods may not be available yet
        console.log("[completeBankLinking] Could not fetch payment methods:", pmError.response?.data ?? pmError.message);
      }

      return { success: true, message: "Bank account linked successfully.", bankName, accountNumber };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[completeBankLinking] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", `Failed to complete bank linking: ${JSON.stringify(errorMsg)}`);
    }
  }
);

/**
 * Initiates a payment mandate setup via Finverse Link UI.
 * Uses POST /mandates/link to create a direct debit mandate authorization.
 * Returns a link_url where the user authorizes payment access.
 */
export const initiatePaymentSetup = onCall(
  { secrets: ["FINVERSE_CLIENT_ID", "FINVERSE_CLIENT_SECRET"], timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;

    try {
      console.log(`[initiatePaymentSetup] Starting for uid=${uid}`);

      const customerToken = await getCustomerAccessToken();
      const redirectUri = `https://spendsmart-5b05d.web.app/bank-callback`;

      // Step 1: Create a mandate
      // NOTE: recipient_account.account_id must be obtained from Finverse support.
      // Using placeholder — contact support@finverse.com with your Team ID to get this.
      const SETTLEMENT_ACCOUNT_ID = "01GKKA4AHFEEASP2D2J7F07YJB";

      console.log(`[initiatePaymentSetup] Creating mandate...`);
      const mandateResponse = await axios.post(
        `${FINVERSE_SANDBOX_HOST}/mandates`,
        {
          mandate_details: {
            currency: "HKD",
            description: "SpendSmart Direct Debit",
            start_date: new Date().toISOString().split("T")[0],
            end_date: "2027-12-31",
            transaction_limits: {
              max_period_amount: 9999900,
              max_period_count: 100,
              max_transaction_amount: 9999900,
              period: "MONTHLY",
            },
          },
          recipient_account: {
            account_id: SETTLEMENT_ACCOUNT_ID,
          },
          sender: {
            external_user_id: uid,
            name: "SpendSmart User",
            email: "sambraca8@gmail.com",
            user_type: "INDIVIDUAL",
          },
        },
        {
          headers: {
            Authorization: `Bearer ${customerToken}`,
            "Content-Type": "application/json",
            "Idempotency-Key": `mandate-${uid}-${Date.now()}`,
            "X-Request-Id": `${Date.now()}`,
          },
        }
      );

      console.log(`[initiatePaymentSetup] Mandate response:`, JSON.stringify(mandateResponse.data));
      const mandateId = mandateResponse.data.mandate_id ?? mandateResponse.data.id ?? "";
      console.log(`[initiatePaymentSetup] Created mandate: ${mandateId}`);

      // Step 2: Create a link for the mandate authorization
      const response = await axios.post(
        `${FINVERSE_SANDBOX_HOST}/mandates/link`,
        {
          mandate_id: mandateId,
          redirect_uri: redirectUri,
          state: `payment_${uid}`,
          ui_mode: "redirect",
          link_customizations: {
            title: "SpendSmart Payment Setup",
          },
        },
        {
          headers: {
            Authorization: `Bearer ${customerToken}`,
            "Content-Type": "application/json",
          },
        }
      );

      const linkUrl = response.data.link_url ?? response.data.url ?? "";
      console.log(`[initiatePaymentSetup] Got mandate link URL for uid=${uid}`);
      console.log(`[initiatePaymentSetup] Response:`, JSON.stringify(response.data));

      if (!linkUrl) {
        throw new Error("No link URL returned from Finverse");
      }

      // Store mandate_id for later use
      await admin.firestore().collection("users").doc(uid).update({
        finverseMandateId: mandateId,
      });

      return { loginUrl: linkUrl, referenceId: `payment_${uid}` };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[initiatePaymentSetup] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", `Failed to initiate payment setup: ${JSON.stringify(errorMsg)}`);
    }
  }
);

/**
 * Completes payment mandate setup after user authorizes via Finverse Link UI.
 * Exchanges the code for a token and fetches the payment_method_id.
 */
export const completePaymentSetup = onCall(
  { secrets: ["FINVERSE_CLIENT_ID", "FINVERSE_CLIENT_SECRET"], timeoutSeconds: 60 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const code = request.data?.code as string;

    if (!code) {
      throw new HttpsError("invalid-argument", "Authorization code required.");
    }

    try {
      console.log(`[completePaymentSetup] Exchanging code for uid=${uid}`);

      const customerToken = await getCustomerAccessToken();
      const clientId = (process.env.FINVERSE_CLIENT_ID || "").trim();
      const redirectUri = `https://spendsmart-5b05d.web.app/bank-callback`;

      // Exchange code for token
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

      const paymentToken = tokenResponse.data.access_token as string;
      const loginIdentityId = tokenResponse.data.login_identity_id as string;

      console.log(`[completePaymentSetup] Got token, login_identity_id=${loginIdentityId}`);

      // Wait for mandate to be ready
      await new Promise((r) => setTimeout(r, 3000));

      // Fetch payment methods
      const pmResp = await axios.get(
        `${FINVERSE_SANDBOX_HOST}/payment_methods`,
        { headers: { Authorization: `Bearer ${paymentToken}` } }
      );

      const paymentMethods = pmResp.data.payment_methods ?? [];
      let paymentMethodId: string | null = null;

      if (paymentMethods.length > 0) {
        paymentMethodId = paymentMethods[0].payment_method_id;
        console.log(`[completePaymentSetup] Found payment_method_id: ${paymentMethodId}`);
      } else {
        console.log("[completePaymentSetup] No payment methods returned yet");
      }

      // Store on user doc
      await admin.firestore().collection("users").doc(uid).update({
        finversePaymentMethodId: paymentMethodId,
        finversePaymentToken: paymentToken,
        finversePaymentSetupAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return {
        success: true,
        paymentMethodId,
        message: paymentMethodId
          ? "Payment setup complete. You can now send payments."
          : "Authorization complete but payment method not yet available. Try again shortly.",
      };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[completePaymentSetup] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", `Failed to complete payment setup: ${JSON.stringify(errorMsg)}`);
    }
  }
);

/**
 * Fetches payment methods for the linked bank account.
 * Call this if payment_method_id wasn't captured during initial linking.
 * Stores the first available payment_method_id on the user doc.
 */
export const fetchPaymentMethods = onCall(
  { secrets: ["FINVERSE_CLIENT_ID", "FINVERSE_CLIENT_SECRET"], timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const userDoc = await admin.firestore().collection("users").doc(uid).get();
    const userData = userDoc.data();

    if (!userData?.finverseLoginIdentityId) {
      throw new HttpsError("failed-precondition", "Bank account not linked.");
    }

    const loginIdentityId = userData.finverseLoginIdentityId as string;
    const storedToken = userData.finverseLoginIdentityToken as string | undefined;

    try {
      // Try with stored token first, fall back to customer token
      let token = storedToken;
      let paymentMethods: any[] = [];

      const tryFetch = async (t: string) => {
        const resp = await axios.get(
          `${FINVERSE_SANDBOX_HOST}/payment_methods`,
          { headers: { Authorization: `Bearer ${t}` } }
        );
        return resp.data.payment_methods ?? [];
      };

      try {
        if (token) {
          paymentMethods = await tryFetch(token);
        } else {
          throw new Error("No stored token");
        }
      } catch (e: any) {
        // Fall back to customer token
        const customerToken = await getCustomerAccessToken();
        paymentMethods = await tryFetch(customerToken);
      }

      if (paymentMethods.length > 0) {
        const paymentMethodId = paymentMethods[0].payment_method_id;
        await admin.firestore().collection("users").doc(uid).update({
          finversePaymentMethodId: paymentMethodId,
        });
        return { success: true, paymentMethodId, total: paymentMethods.length };
      }

      return { success: true, paymentMethodId: null, total: 0, message: "No payment methods found." };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[fetchPaymentMethods] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", "Failed to fetch payment methods.");
    }
  }
);

/**
 * Refreshes the login identity access token using the login identity ID.
 * Uses the customer token with the login_identity grant type.
 * Returns a fresh access token or throws if refresh fails.
 *
 * NOTE: If this fails on Finverse sandbox, the user may need to re-link.
 */
async function refreshLoginIdentityToken(loginIdentityId: string): Promise<string> {
  const customerToken = await getCustomerAccessToken();
  const clientId = (process.env.FINVERSE_CLIENT_ID || "").trim();
  const redirectUri = `https://spendsmart-5b05d.web.app/bank-callback`;

  const response = await axios.post(
    `${FINVERSE_SANDBOX_HOST}/auth/token`,
    new URLSearchParams({
      client_id: clientId,
      grant_type: "login_identity",
      login_identity_id: loginIdentityId,
      redirect_uri: redirectUri,
    }),
    {
      headers: {
        "Content-Type": "application/x-www-form-urlencoded",
        Authorization: `Bearer ${customerToken}`,
      },
    }
  );

  return response.data.access_token as string;
}

/**
 * Gets a valid login identity token — tries stored token first, then refreshes.
 * If refresh also fails, throws an error indicating re-linking is needed.
 */
async function getValidLoginIdentityToken(uid: string, loginIdentityId: string, storedToken?: string): Promise<string> {
  // If we have a stored token, try it first
  if (storedToken) {
    try {
      // Quick validation — try to hit a lightweight endpoint
      await axios.get(
        `${FINVERSE_SANDBOX_HOST}/login_identity`,
        { headers: { Authorization: `Bearer ${storedToken}` } }
      );
      return storedToken;
    } catch (e: any) {
      if (e.response?.status !== 401 && e.response?.status !== 403) {
        // Non-auth error, token might still be valid
        return storedToken;
      }
      console.log("[getValidLoginIdentityToken] Stored token expired, attempting refresh...");
    }
  }

  // Try to refresh
  try {
    const freshToken = await refreshLoginIdentityToken(loginIdentityId);
    // Store the refreshed token
    await admin.firestore().collection("users").doc(uid).update({
      finverseLoginIdentityToken: freshToken,
    });
    return freshToken;
  } catch (refreshError: any) {
    console.error("[getValidLoginIdentityToken] Refresh failed:", refreshError.response?.data ?? refreshError.message);
    throw new HttpsError(
      "failed-precondition",
      "Bank session expired. Please re-link your bank account."
    );
  }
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

/**
 * Initiates a payment via Finverse Payment API.
 * Creates a payment instruction that debits the user's linked bank account.
 *
 * Required data:
 * - amount: number (e.g. 100.50)
 * - currency: string (e.g. "PHP" or "HKD")
 * - description: string (payment description/reference)
 * - recipientName: string (name of the recipient)
 * - recipientAccountNumber: string (recipient's account number)
 * - recipientBankCode: string (recipient's bank/institution code)
 */
export const initiatePayment = onCall(
  { secrets: ["FINVERSE_CLIENT_ID", "FINVERSE_CLIENT_SECRET"], timeoutSeconds: 60 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const { amount, currency, description, recipientName, recipientAccountNumber, recipientBankCode } = request.data ?? {};

    // Validate inputs
    if (!amount || amount <= 0) {
      throw new HttpsError("invalid-argument", "Amount must be greater than 0.");
    }
    if (!currency) {
      throw new HttpsError("invalid-argument", "Currency is required.");
    }
    if (!description) {
      throw new HttpsError("invalid-argument", "Description is required.");
    }
    if (!recipientName || !recipientAccountNumber) {
      throw new HttpsError("invalid-argument", "Recipient details are required.");
    }

    const userDoc = await admin.firestore().collection("users").doc(uid).get();
    const userData = userDoc.data();

    if (!userData?.finverseLoginIdentityId) {
      throw new HttpsError("failed-precondition", "Bank account not linked.");
    }

    const loginIdentityId = userData.finverseLoginIdentityId as string;

    try {
      console.log(`[initiatePayment] Starting payment for uid=${uid}, amount=${amount} ${currency}`);

      // Get a fresh login identity token
      let token: string;
      try {
        token = await getValidLoginIdentityToken(uid, loginIdentityId, userData.finverseLoginIdentityToken);
      } catch (e) {
        // If token refresh fails, use customer token
        console.log("[initiatePayment] Login identity token unavailable, using customer token");
        token = await getCustomerAccessToken();
      }

      // Create payment instruction
      const amountInCents = Math.round(amount * 100);
      const txRef = `${Date.now()}`;
      const idempotencyKey = `${uid}-${txRef}`;

      // Use mandate_id for payment (from the mandate setup)
      const mandateId = userData.finverseMandateId as string | undefined
        || "01KSY91CY9Q9EYQSBKW7RS7DHC";

      const paymentPayload: Record<string, any> = {
        amount: amountInCents,
        currency: "HKD",
        payment_details: {
          description: description,
          external_transaction_reference: txRef,
          transaction_reference_id: txRef,
          mandate_id: mandateId,
        },
        metadata: {
          user_id: uid,
          initiated_from: "spendsmart_app",
        },
      };

      let paymentResponse;
      try {
        paymentResponse = await axios.post(
          `${FINVERSE_SANDBOX_HOST}/payments`,
          paymentPayload,
          {
            headers: {
              Authorization: `Bearer ${token}`,
              "Content-Type": "application/json",
              "Idempotency-Key": idempotencyKey,
              "X-Request-Id": txRef,
            },
          }
        );
      } catch (tokenError: any) {
        // If first token fails, try customer token
        if (tokenError.response?.status === 401 || tokenError.response?.status === 403) {
          console.log("[initiatePayment] Token rejected, retrying with customer token...");
          const customerToken = await getCustomerAccessToken();

          paymentResponse = await axios.post(
            `${FINVERSE_SANDBOX_HOST}/payments`,
            paymentPayload,
            {
              headers: {
                Authorization: `Bearer ${customerToken}`,
                "Content-Type": "application/json",
                "Idempotency-Key": idempotencyKey,
                "X-Request-Id": txRef,
              },
            }
          );
        } else {
          throw tokenError;
        }
      }

      const paymentId = paymentResponse.data.payment_id ?? paymentResponse.data.id ?? "";
      const paymentStatus = paymentResponse.data.status ?? "initiated";

      console.log(`[initiatePayment] Payment created: id=${paymentId}, status=${paymentStatus}`);

      // Store payment record in Firestore
      await admin.firestore()
        .collection("users")
        .doc(uid)
        .collection("payments")
        .doc(paymentId || undefined)
        .set({
          paymentId,
          amount,
          currency,
          description,
          recipientName,
          recipientAccountNumber,
          recipientBankCode: recipientBankCode ?? null,
          status: paymentStatus,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });

      return {
        success: true,
        paymentId,
        status: paymentStatus,
        message: "Payment initiated successfully.",
      };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[initiatePayment] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", `Failed to initiate payment: ${JSON.stringify(errorMsg)}`);
    }
  }
);

/**
 * Gets the status of a previously initiated payment.
 */
export const getPaymentStatus = onCall(
  { secrets: ["FINVERSE_CLIENT_ID", "FINVERSE_CLIENT_SECRET"], timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const paymentId = request.data?.paymentId as string;

    if (!paymentId) {
      throw new HttpsError("invalid-argument", "Payment ID is required.");
    }

    const userDoc = await admin.firestore().collection("users").doc(uid).get();
    const userData = userDoc.data();

    if (!userData?.finverseLoginIdentityId) {
      throw new HttpsError("failed-precondition", "Bank account not linked.");
    }

    const loginIdentityId = userData.finverseLoginIdentityId as string;

    try {
      let token = userData.finverseLoginIdentityToken as string | undefined;

      if (!token) {
        token = await refreshLoginIdentityToken(loginIdentityId);
        await admin.firestore().collection("users").doc(uid).update({
          finverseLoginIdentityToken: token,
        });
      }

      let statusResponse;
      try {
        statusResponse = await axios.get(
          `${FINVERSE_SANDBOX_HOST}/payments/${paymentId}`,
          { headers: { Authorization: `Bearer ${token}` } }
        );
      } catch (tokenError: any) {
        if (tokenError.response?.status === 401 || tokenError.response?.status === 403) {
          token = await refreshLoginIdentityToken(loginIdentityId);
          await admin.firestore().collection("users").doc(uid).update({
            finverseLoginIdentityToken: token,
          });
          statusResponse = await axios.get(
            `${FINVERSE_SANDBOX_HOST}/payments/${paymentId}`,
            { headers: { Authorization: `Bearer ${token}` } }
          );
        } else {
          throw tokenError;
        }
      }

      const status = statusResponse.data.status ?? "unknown";
      const paymentData = statusResponse.data;

      // Update local record
      await admin.firestore()
        .collection("users")
        .doc(uid)
        .collection("payments")
        .doc(paymentId)
        .update({ status, updatedAt: admin.firestore.FieldValue.serverTimestamp() });

      return {
        paymentId,
        status,
        amount: paymentData.amount,
        description: paymentData.description,
      };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[getPaymentStatus] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", "Failed to get payment status.");
    }
  }
);

/**
 * Fetches all payment links from Finverse.
 * Use this to find your settlement account ID (recipient_account.account_id).
 * As per Finverse support: create a payment link, complete a test payment,
 * then call this to retrieve the recipient_account.account_id field.
 */
export const getPaymentLinks = onCall(
  { secrets: ["FINVERSE_CLIENT_ID", "FINVERSE_CLIENT_SECRET"], timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    try {
      console.log("[getPaymentLinks] Fetching payment links...");

      const customerToken = await getCustomerAccessToken();

      const response = await axios.get(
        `${FINVERSE_SANDBOX_HOST}/payment_links`,
        {
          headers: {
            Authorization: `Bearer ${customerToken}`,
            "Content-Type": "application/json",
          },
        }
      );

      const paymentLinks = response.data.payment_links ?? response.data ?? [];

      console.log(`[getPaymentLinks] Found ${Array.isArray(paymentLinks) ? paymentLinks.length : 'unknown'} payment links`);
      console.log("[getPaymentLinks] Full response:", JSON.stringify(response.data));

      // Extract settlement account IDs if available
      const settlementAccounts = Array.isArray(paymentLinks)
        ? paymentLinks.map((link: any) => ({
            paymentLinkId: link.payment_link_id ?? link.id ?? "",
            status: link.status ?? "",
            recipientAccountId: link.recipient_account?.account_id ?? null,
            recipientAccount: link.recipient_account ?? null,
            amount: link.amount ?? null,
            currency: link.currency ?? null,
            createdAt: link.created_at ?? null,
          }))
        : [];

      return {
        success: true,
        paymentLinks: settlementAccounts,
        raw: response.data,
      };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[getPaymentLinks] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", `Failed to fetch payment links: ${JSON.stringify(errorMsg)}`);
    }
  }
);

/**
 * Creates a payment link via Finverse.
 * After creating, complete the test payment via the returned URL,
 * then call getPaymentLinks to retrieve your settlement account ID.
 */
export const createPaymentLink = onCall(
  { secrets: ["FINVERSE_CLIENT_ID", "FINVERSE_CLIENT_SECRET"], timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const amount = request.data?.amount ?? 100;
    const currency = request.data?.currency ?? "HKD";
    const description = request.data?.description ?? "SpendSmart test payment";

    try {
      console.log(`[createPaymentLink] Creating payment link: ${amount} ${currency}`);

      const customerToken = await getCustomerAccessToken();

      const response = await axios.post(
        `${FINVERSE_SANDBOX_HOST}/payment_links`,
        {
          amount: Math.round(amount * 100), // amount in cents
          currency,
          description,
          metadata: {
            user_id: uid,
            purpose: "settlement_account_discovery",
          },
        },
        {
          headers: {
            Authorization: `Bearer ${customerToken}`,
            "Content-Type": "application/json",
            "Idempotency-Key": `pl-${uid}-${Date.now()}`,
          },
        }
      );

      const paymentLinkId = response.data.payment_link_id ?? response.data.id ?? "";
      const paymentUrl = response.data.url ?? response.data.payment_url ?? response.data.link_url ?? "";

      console.log(`[createPaymentLink] Created: id=${paymentLinkId}`);
      console.log("[createPaymentLink] Full response:", JSON.stringify(response.data));

      return {
        success: true,
        paymentLinkId,
        paymentUrl,
        raw: response.data,
      };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[createPaymentLink] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", `Failed to create payment link: ${JSON.stringify(errorMsg)}`);
    }
  }
);
