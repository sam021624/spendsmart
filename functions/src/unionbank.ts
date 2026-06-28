import { onCall, HttpsError } from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import axios, { AxiosRequestConfig } from "axios";

const UBP_BASE_URL = "https://api-uat.unionbankph.com/partners/sb";

// ---------------------------------------------------------------------------
// Helper: common headers for all UBP API requests
// ---------------------------------------------------------------------------

function ubpHeaders(accessToken?: string): Record<string, string> {
  const clientId = (process.env.UBP_CLIENT_ID || "").trim();
  const clientSecret = (process.env.UBP_CLIENT_SECRET || "").trim();
  const partnerId = (process.env.UBP_PARTNER_ID || "").trim();

  const headers: Record<string, string> = {
    "accept": "application/json",
    "content-type": "application/json",
    "x-ibm-client-id": clientId,
    "x-ibm-client-secret": clientSecret,
    "x-partner-id": partnerId,
  };

  if (accessToken) {
    headers["authorization"] = `Bearer ${accessToken}`;
  }

  return headers;
}

// ---------------------------------------------------------------------------
// Helper: Get partner access token (server-to-server)
// ---------------------------------------------------------------------------

async function getPartnerAccessToken(scope: string): Promise<string> {
  const clientId = (process.env.UBP_CLIENT_ID || "").trim();
  const username = (process.env.UBP_PARTNER_USERNAME || "").trim();
  const password = (process.env.UBP_PARTNER_PASSWORD || "").trim();

  const response = await axios.post(
    `${UBP_BASE_URL}/partners/v1/oauth2/token`,
    new URLSearchParams({
      grant_type: "password",
      client_id: clientId,
      username,
      password,
      scope,
    }),
    {
      headers: {
        "accept": "application/json",
        "content-type": "application/x-www-form-urlencoded",
      },
    }
  );

  return response.data.access_token as string;
}

// ---------------------------------------------------------------------------
// Helper: Exchange customer auth code for access token
// ---------------------------------------------------------------------------

async function exchangeCustomerCode(code: string): Promise<{ accessToken: string; metadata: string }> {
  const clientId = (process.env.UBP_CLIENT_ID || "").trim();
  const redirectUri = (process.env.UBP_REDIRECT_URI || "").trim();

  const response = await axios.post(
    `${UBP_BASE_URL}/customers/v1/oauth2/token`,
    new URLSearchParams({
      grant_type: "authorization_code",
      client_id: clientId,
      redirect_uri: redirectUri,
      code,
    }),
    {
      headers: {
        "accept": "application/json",
        "content-type": "application/x-www-form-urlencoded",
      },
    }
  );

  return {
    accessToken: response.data.access_token as string,
    metadata: response.data.metadata as string ?? "",
  };
}

// ---------------------------------------------------------------------------
// initiateUnionBankLinking
// Returns the authorization URL where the user logs in to UnionBank Online.
// ---------------------------------------------------------------------------

export const initiateUnionBankLinking = onCall(
  {
    secrets: ["UBP_CLIENT_ID", "UBP_CLIENT_SECRET", "UBP_PARTNER_ID", "UBP_REDIRECT_URI"],
    timeoutSeconds: 30,
  },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;

    try {
      console.log(`[initiateUnionBankLinking] Starting for uid=${uid}`);

      const clientId = (process.env.UBP_CLIENT_ID || "").trim();
      const partnerId = (process.env.UBP_PARTNER_ID || "").trim();
      const redirectUri = (process.env.UBP_REDIRECT_URI || "").trim();

      // Scopes: balance, account info, transaction history, transfers, payments
      const scope = "account_info account_inquiry transfers instapay transfers_pesonet payments";

      // Build the authorization URL
      const authUrl = `${UBP_BASE_URL}/customers/v1/oauth2/authorize` +
        `?response_type=code` +
        `&client_id=${encodeURIComponent(clientId)}` +
        `&redirect_uri=${encodeURIComponent(redirectUri)}` +
        `&scope=${encodeURIComponent(scope)}` +
        `&type=linking` +
        `&partnerId=${encodeURIComponent(partnerId)}` +
        `&partnerRefId=${encodeURIComponent(uid)}`;

      // Store linking initiation
      await admin.firestore().collection("users").doc(uid).update({
        ubpLinkingInitiatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      console.log(`[initiateUnionBankLinking] Auth URL generated for uid=${uid}`);

      return { loginUrl: authUrl, referenceId: uid };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[initiateUnionBankLinking] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", `Failed to initiate UnionBank linking: ${JSON.stringify(errorMsg)}`);
    }
  }
);

// ---------------------------------------------------------------------------
// completeUnionBankLinking
// Exchanges the auth code for a customer token, fetches account info.
// ---------------------------------------------------------------------------

export const completeUnionBankLinking = onCall(
  {
    secrets: ["UBP_CLIENT_ID", "UBP_CLIENT_SECRET", "UBP_PARTNER_ID", "UBP_REDIRECT_URI"],
    timeoutSeconds: 60,
  },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const code = request.data?.code as string;

    if (!code) {
      throw new HttpsError("invalid-argument", "Authorization code required.");
    }

    try {
      console.log(`[completeUnionBankLinking] Exchanging code for uid=${uid}`);

      // Exchange code for access token
      const { accessToken, metadata } = await exchangeCustomerCode(code);

      // Fetch account info using the session token (metadata)
      const partnerId = (process.env.UBP_PARTNER_ID || "").trim();
      const clientId = (process.env.UBP_CLIENT_ID || "").trim();
      const clientSecret = (process.env.UBP_CLIENT_SECRET || "").trim();

      let accountNumber = "****";
      try {
        const accountInfoResp = await axios.post(
          `${UBP_BASE_URL}/customers/v1/accounts/info`,
          { sessionToken: metadata },
          {
            headers: {
              "accept": "application/json",
              "content-type": "application/json",
              "x-ibm-client-id": clientId,
              "x-ibm-client-secret": clientSecret,
              "x-partner-id": partnerId,
              "authorization": `Bearer ${accessToken}`,
            },
          }
        );
        accountNumber = accountInfoResp.data.masked_an ?? "****";
        console.log(`[completeUnionBankLinking] Account: ${accountNumber}`);
      } catch (infoErr: any) {
        console.log("[completeUnionBankLinking] Account info fetch note:", infoErr.response?.data ?? infoErr.message);
      }

      // Store UnionBank data in Firestore
      await admin.firestore().collection("users").doc(uid).update({
        ubpAccessToken: accessToken,
        ubpAccountNumber: accountNumber,
        ubpBankName: "UnionBank",
        ubpLinkedAt: admin.firestore.FieldValue.serverTimestamp(),
        ubpSessionMetadata: metadata,
      });

      return {
        success: true,
        bankName: "UnionBank",
        accountNumber,
      };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[completeUnionBankLinking] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", `Failed to complete UnionBank linking: ${JSON.stringify(errorMsg)}`);
    }
  }
);

// ---------------------------------------------------------------------------
// getUnionBankData
// Fetches balance and transaction history.
// ---------------------------------------------------------------------------

export const getUnionBankData = onCall(
  {
    secrets: ["UBP_CLIENT_ID", "UBP_CLIENT_SECRET", "UBP_PARTNER_ID", "UBP_PARTNER_USERNAME", "UBP_PARTNER_PASSWORD"],
    timeoutSeconds: 60,
  },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const userDoc = await admin.firestore().collection("users").doc(uid).get();
    const userData = userDoc.data();

    if (!userData?.ubpAccessToken) {
      throw new HttpsError("failed-precondition", "UnionBank account not linked.");
    }

    const accessToken = userData.ubpAccessToken as string;
    const clientId = (process.env.UBP_CLIENT_ID || "").trim();
    const clientSecret = (process.env.UBP_CLIENT_SECRET || "").trim();

    try {
      console.log(`[getUnionBankData] Fetching for uid=${uid}`);

      // Fetch balance using customer token
      const partnerId = (process.env.UBP_PARTNER_ID || "").trim();
      const balanceResp = await axios.get(
        `${UBP_BASE_URL}/portal/accounts/v1/balances`,
        {
          headers: {
            "accept": "application/json",
            "content-type": "application/json",
            "x-ibm-client-id": clientId,
            "x-ibm-client-secret": clientSecret,
            "authorization": `Bearer ${accessToken}`,
            "x-partner-id": partnerId,
          },
        }
      );

      const currentBalance = balanceResp.data.currentBalance ?? 0;

      // Fetch transaction history using customer token
      let transactions: any[] = [];
      try {
        // Query from 2017 to today to catch all transactions including sandbox stubs
        const now = new Date();
        const toDate = now.toISOString().split("T")[0];
        const fromDate = "2017-01-01";

        const txResp = await axios.get(
          `${UBP_BASE_URL}/portal/online/accounts/v1/transactions` +
          `?fromDate=${fromDate}&toDate=${toDate}&limit=20`,
          {
            headers: {
              "accept": "application/json",
              "content-type": "application/json",
              "x-ibm-client-id": clientId,
              "x-ibm-client-secret": clientSecret,
              "authorization": `Bearer ${accessToken}`,
              "x-partner-id": (process.env.UBP_PARTNER_ID || "").trim(),
            },
          }
        );

        transactions = (txResp.data.records ?? []).map((tx: any) => ({
          id: tx.ubpTranId ?? tx.senderRefId ?? "",
          date: tx.tranRequestDate ?? tx.postedDate ?? "",
          description: tx.remarks ?? tx.particulars ?? tx.description ?? "Transaction",
          amount: Math.abs(parseFloat(tx.amount ?? 0)),
          type: tx.tranType === "D" ? "debit" : "credit",
          currency: "PHP",
        }));
      } catch (txError: any) {
        console.log("[getUnionBankData] Transaction fetch note:", txError.response?.data ?? txError.message);
      }

      // Update last synced
      await admin.firestore().collection("users").doc(uid).update({
        ubpLastSyncedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return {
        balance: currentBalance,
        currency: "PHP",
        transactions,
      };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[getUnionBankData] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", "Failed to fetch UnionBank data.");
    }
  }
);

// ---------------------------------------------------------------------------
// unionBankTransfer
// Uses Merchant Payment API to debit the customer's account.
// ---------------------------------------------------------------------------

export const unionBankTransfer = onCall(
  {
    secrets: ["UBP_CLIENT_ID", "UBP_CLIENT_SECRET", "UBP_PARTNER_ID", "UBP_PARTNER_USERNAME", "UBP_PARTNER_PASSWORD"],
    timeoutSeconds: 60,
  },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const {
      amount,
      currency = "PHP",
      accountNumber,
      recipientName,
      remarks,
    } = request.data ?? {};

    if (!amount || amount <= 0) throw new HttpsError("invalid-argument", "Amount must be > 0.");
    if (!accountNumber) throw new HttpsError("invalid-argument", "Account number required.");

    // Get customer token (debits their account)
    const userDoc = await admin.firestore().collection("users").doc(uid).get();
    const userData = userDoc.data();
    const customerToken = userData?.ubpAccessToken as string | undefined;

    if (!customerToken) {
      throw new HttpsError("failed-precondition", "UnionBank account not linked.");
    }

    const clientId = (process.env.UBP_CLIENT_ID || "").trim();
    const clientSecret = (process.env.UBP_CLIENT_SECRET || "").trim();
    const partnerId = (process.env.UBP_PARTNER_ID || "").trim();

    try {
      console.log(`[unionBankTransfer] uid=${uid}, amount=${amount}`);

      const senderRefId = `SS${Date.now().toString().slice(-12)}`;
      const tranRequestDate = new Date().toISOString().replace("Z", "");

      const customerHeaders = {
        "accept": "application/json",
        "content-type": "application/json",
        "x-ibm-client-id": clientId,
        "x-ibm-client-secret": clientSecret,
        "x-partner-id": partnerId,
        "authorization": `Bearer ${customerToken}`,
      };

      // Request OTP (sandbox returns a requestId)
      let requestId = "";
      try {
        const otpResp = await axios.get(
          `${UBP_BASE_URL}/merchants/v5/payments/otp/single`,
          { headers: customerHeaders }
        );
        requestId = otpResp.data.requestId ?? "";
        console.log(`[unionBankTransfer] OTP requestId: ${requestId}`);
      } catch (otpErr: any) {
        console.log("[unionBankTransfer] OTP note:", otpErr.response?.data ?? otpErr.message);
        requestId = "2711C83E7AB7BFE8BB2729B3A8FC8DB1";
      }

      // Process Merchant Payment (debits customer account)
      const paymentBody = {
        senderRefId,
        tranRequestDate,
        requestId,
        otp: "222222", // Default sandbox OTP
        amount: { currency, value: amount.toString() },
        remarks: remarks ?? `Transfer to ${recipientName ?? "Recipient"}`,
        particulars: `SpendSmart transfer to ${accountNumber}`,
        info: [
          { index: 1, name: "Recipient", value: recipientName ?? "Recipient" },
          { index: 2, name: "Account", value: accountNumber },
        ],
      };

      const response = await axios.post(
        `${UBP_BASE_URL}/merchants/v5/payments/single`,
        paymentBody,
        { headers: customerHeaders }
      );

      const result = response.data.payload ?? response.data;
      const paymentId = result.uuid ?? result.ubpTranId ?? senderRefId;
      const status = result.code === "TS" ? "success" : result.state ?? "processing";

      console.log(`[unionBankTransfer] Result: code=${result.code}, state=${result.state}`);

      // Store transaction record
      await admin.firestore()
        .collection("users")
        .doc(uid)
        .collection("ubpTransfers")
        .doc(paymentId)
        .set({
          paymentId,
          senderRefId,
          amount,
          currency,
          recipientName,
          accountNumber,
          category: remarks?.split(" - ")[0] ?? "Other",
          description: remarks ?? `Transfer to ${recipientName}`,
          status,
          ubpTranId: result.ubpTranId ?? "",
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });

      return {
        success: result.code === "TS",
        paymentId,
        status,
        ubpTranId: result.ubpTranId ?? "",
      };
    } catch (error: any) {
      const errorMsg = error.response?.data ?? error.message ?? String(error);
      console.error("[unionBankTransfer] Error:", JSON.stringify(errorMsg));
      throw new HttpsError("internal", `Transfer failed: ${JSON.stringify(errorMsg)}`);
    }
  }
);

// ---------------------------------------------------------------------------
// unlinkUnionBank
// Removes UnionBank tokens from Firestore.
// ---------------------------------------------------------------------------

export const unlinkUnionBank = onCall(
  { timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;

    try {
      console.log(`[unlinkUnionBank] Unlinking for uid=${uid}`);

      await admin.firestore().collection("users").doc(uid).update({
        ubpAccessToken: admin.firestore.FieldValue.delete(),
        ubpAccountToken: admin.firestore.FieldValue.delete(),
        ubpAccountNumber: admin.firestore.FieldValue.delete(),
        ubpBankName: admin.firestore.FieldValue.delete(),
        ubpLinkedAt: admin.firestore.FieldValue.delete(),
        ubpLastSyncedAt: admin.firestore.FieldValue.delete(),
        ubpSessionMetadata: admin.firestore.FieldValue.delete(),
      });

      return { success: true, message: "UnionBank account unlinked." };
    } catch (error: any) {
      console.error("[unlinkUnionBank] Error:", error.message);
      throw new HttpsError("internal", "Failed to unlink UnionBank account.");
    }
  }
);
