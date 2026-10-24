import { HttpsError, onCall } from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import axios from "axios";

const SIMULATOR_BASE_URL =
  "https://asia-southeast1-spendsmart-bank-simulator.cloudfunctions.net/api";
const UUID_V4_PATTERN =
  /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

interface WithdrawalQuote {
  principal: number;
  fee: number;
  totalDebit: number;
  availableBalance: number;
  hasSufficientFunds: boolean;
}

interface WithdrawalResult {
  principal: number;
  fee: number;
  totalDebit: number;
  transactionId: string;
  referenceId: string;
  newBalance: number;
}

interface WithdrawalRequest {
  linkedBankId: string;
  cashWalletId: string;
  amount: number;
  amountCents: number;
  description: string;
}

function asNonEmptyString(value: unknown, field: string): string {
  if (typeof value !== "string" || value.trim().length === 0) {
    throw new HttpsError("invalid-argument", `${field} is required.`);
  }
  return value.trim();
}

function amountInCents(value: unknown): number {
  if (typeof value !== "number" || !Number.isFinite(value)) {
    throw new HttpsError("invalid-argument", "Amount must be a valid number.");
  }
  const cents = Math.round(value * 100);
  if (cents < 1 || cents > 999999999 || Math.abs(value - cents / 100) > 0.000001) {
    throw new HttpsError("invalid-argument", "Amount must be between ₱0.01 and ₱9,999,999.99 with at most two decimal places.");
  }
  return cents;
}

function money(value: unknown, field: string): number {
  if (typeof value !== "number" || !Number.isFinite(value) || value < 0) {
    throw new HttpsError("internal", `Simulator returned an invalid ${field}.`);
  }
  return Math.round(value * 100) / 100;
}


function parseQuote(data: unknown): WithdrawalQuote {
  const source = data as Record<string, unknown>;
  return {
    principal: money(source.principal, "principal"),
    fee: money(source.fee, "fee"),
    totalDebit: money(source.totalDebit, "totalDebit"),
    availableBalance: money(source.availableBalance, "availableBalance"),
    hasSufficientFunds: source.hasSufficientFunds === true,
  };
}

function parseResult(data: unknown): WithdrawalResult {
  const source = data as Record<string, unknown>;
  return {
    principal: money(source.principal, "principal"),
    fee: money(source.fee, "fee"),
    totalDebit: money(source.totalDebit, "totalDebit"),
    transactionId: asNonEmptyString(source.transactionId, "simulator transactionId"),
    referenceId: asNonEmptyString(source.referenceId, "simulator referenceId"),
    newBalance: money(source.newBalance, "newBalance"),
  };
}

function simulatorFailure(error: unknown): HttpsError {
  if (axios.isAxiosError(error)) {
    const status = error.response?.status;
    const body = error.response?.data as { error?: unknown } | undefined;
    const message = typeof body?.error === "string" ? body.error : "Bank simulator request failed.";
    if (status === 401) {
      return new HttpsError("failed-precondition", "Your linked-bank session has expired. Relink the bank and try again.");
    }
    if (status === 400 || status === 404 || status === 409) {
      return new HttpsError("failed-precondition", message);
    }
  }
  console.error("[linked-bank-withdrawal] Simulator request failed", error);
  return new HttpsError("internal", "The bank simulator could not complete the withdrawal. Please try again.");
}

async function getLinkedBank(uid: string, linkedBankId: string) {
  const document = await admin.firestore()
    .collection("users").doc(uid).collection("linkedBanks").doc(linkedBankId).get();
  if (!document.exists) {
    throw new HttpsError("not-found", "Linked bank account not found.");
  }
  const data = document.data()!;
  const accessToken = asNonEmptyString(data.accessToken, "Linked-bank access token");
  return { data, accessToken };
}

async function getWithdrawalQuote(accessToken: string, amount: number): Promise<WithdrawalQuote> {
  try {
    const response = await axios.post(
      `${SIMULATOR_BASE_URL}/withdrawals/quote`,
      { amount, description: "Cash withdrawal" },
      { headers: { Authorization: `Bearer ${accessToken}`, "Content-Type": "application/json" } },
    );
    return parseQuote(response.data);
  } catch (error) {
    throw simulatorFailure(error);
  }
}

async function executeWithdrawal(
  accessToken: string,
  operationId: string,
  amount: number,
): Promise<WithdrawalResult> {
  try {
    const response = await axios.post(
      `${SIMULATOR_BASE_URL}/withdrawals`,
      { amount, description: "Cash withdrawal" },
      {
        headers: {
          Authorization: `Bearer ${accessToken}`,
          "Content-Type": "application/json",
          "Idempotency-Key": operationId,
        },
      },
    );
    if (response.data?.success !== true) {
      throw new Error("Simulator did not confirm the withdrawal.");
    }
    return parseResult(response.data);
  } catch (error) {
    throw simulatorFailure(error);
  }
}

function requestFrom(data: unknown, includeOperationId: boolean): WithdrawalRequest & { operationId?: string } {
  const source = (data ?? {}) as Record<string, unknown>;
  const linkedBankId = asNonEmptyString(source.linkedBankId, "linkedBankId");
  const cashWalletId = asNonEmptyString(source.cashWalletId, "cashWalletId");
  const amountCents = amountInCents(source.amount);
  const request: WithdrawalRequest & { operationId?: string } = {
    linkedBankId,
    cashWalletId,
    amount: amountCents / 100,
    amountCents,
    description: "Cash withdrawal",
  };
  if (includeOperationId) {
    const operationId = asNonEmptyString(source.operationId, "operationId");
    if (!UUID_V4_PATTERN.test(operationId)) {
      throw new HttpsError("invalid-argument", "operationId must be a UUID v4.");
    }
    request.operationId = operationId;
  }
  return request;
}


function hasMatchingOperation(
  data: FirebaseFirestore.DocumentData,
  request: WithdrawalRequest,
): boolean {
  return data.linkedBankId === request.linkedBankId &&
    data.cashWalletId === request.cashWalletId &&
    data.amountCents === request.amountCents &&
    data.description === request.description;
}

function assertMatchingOperation(
  data: FirebaseFirestore.DocumentData,
  request: WithdrawalRequest,
): void {
  if (!hasMatchingOperation(data, request)) {
    throw new HttpsError(
      "already-exists",
      "This withdrawal ID was already used for different details.",
    );
  }
}

async function findPendingMatchingOperationId(
  db: FirebaseFirestore.Firestore,
  uid: string,
  request: WithdrawalRequest,
): Promise<string | undefined> {
  const pendingOperations = await db
    .collection("users").doc(uid).collection("linkedBankOperations")
    .where("status", "==", "pending")
    .get();
  const matching = pendingOperations.docs.filter((document) =>
    hasMatchingOperation(document.data(), request),
  );
  if (matching.length > 1) {
    throw new HttpsError(
      "failed-precondition",
      "Multiple pending withdrawals match these details. Contact support before retrying.",
    );
  }
  return matching[0]?.id;
}

function completedResult(
  operationId: string,
  data: FirebaseFirestore.DocumentData,
) {
  return {
    operationId,
    cashWalletId: data.cashWalletId as string,
    cashWalletName: data.cashWalletName as string,
    principal: data.principal as number,
    fee: data.fee as number,
    totalDebit: data.totalDebit as number,
    newBankBalance: data.newBankBalance as number,
    simulatorTransactionId: data.simulatorTransactionId as string,
  };
}

function normalizedWalletField(
  data: FirebaseFirestore.DocumentData,
  fieldNames: string[],
): string | undefined {
  for (const fieldName of fieldNames) {
    const value = data[fieldName];
    if (typeof value === "string" && value.trim().length > 0) {
      return value.trim().toLowerCase().replace(/[\s-]+/g, "_");
    }
  }
  return undefined;
}

function assertCashWallet(data: FirebaseFirestore.DocumentData): void {
  const type = normalizedWalletField(data, ["type", "walletType", "wallet_type"]);
  const classification = normalizedWalletField(data, [
    "accountClassification",
    "account_classification",
    "accountType",
    "account_type",
  ]);
  const cashTypes = new Set([
    "cash",
    "cash_wallet",
    "cashwallet",
    "cash_account",
    "cash_on_hand",
    "physical_cash",
    "physicalcash",
  ]);
  const debitTypes = new Set(["debit", "debit_account", "debitaccount"]);
  if (!cashTypes.has(type ?? "") || (classification !== undefined && !debitTypes.has(classification))) {
    throw new HttpsError("failed-precondition", "Select a debit Cash wallet for this withdrawal.");
  }
}

export const quoteLinkedBankCashWithdrawal = onCall(
  { timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const input = (request.data ?? {}) as Record<string, unknown>;
    const linkedBankId = asNonEmptyString(input.linkedBankId, "linkedBankId");
    const amount = amountInCents(input.amount) / 100;
    const { accessToken } = await getLinkedBank(request.auth.uid, linkedBankId);
    const quote = await getWithdrawalQuote(accessToken, amount);

    if (Math.round(quote.principal * 100) !== Math.round(amount * 100)) {
      throw new HttpsError("internal", "Simulator returned an unexpected withdrawal principal.");
    }
    return quote;
  },
);

export const withdrawLinkedBankToCash = onCall(
  { timeoutSeconds: 60 },
  async (request) => {
    if (!request.auth) throw new HttpsError("unauthenticated", "Login required.");

    const uid = request.auth.uid;
    const input = requestFrom(request.data, true);
    const requestedOperationId = input.operationId!;
    const db = admin.firestore();
    const operationId =
      await findPendingMatchingOperationId(db, uid, input) ??
      requestedOperationId;
    const operationRef = db
      .collection("users").doc(uid).collection("linkedBankOperations").doc(operationId);
    const walletRef = db
      .collection("users").doc(uid).collection("wallets").doc(input.cashWalletId);

    const existingResult = await db.runTransaction(async (transaction) => {
      const [operationSnapshot, walletSnapshot] = await Promise.all([
        transaction.get(operationRef),
        transaction.get(walletRef),
      ]);
      if (operationSnapshot.exists) {
        const operation = operationSnapshot.data()!;
        assertMatchingOperation(operation, input);
        return operation.status === "completed"
          ? completedResult(operationId, operation)
          : null;
      }
      if (!walletSnapshot.exists) {
        throw new HttpsError("not-found", "Cash wallet not found.");
      }
      assertCashWallet(walletSnapshot.data()!);
      transaction.create(operationRef, {
        operationId,
        linkedBankId: input.linkedBankId,
        cashWalletId: input.cashWalletId,
        amount: input.amount,
        amountCents: input.amountCents,
        description: input.description,
        status: "pending",
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      return null;
    });
    if (existingResult) return existingResult;

    const { data: bank, accessToken } = await getLinkedBank(uid, input.linkedBankId);
    const quote = await getWithdrawalQuote(accessToken, input.amount);
    if (!quote.hasSufficientFunds) {
      throw new HttpsError("failed-precondition", "Withdrawal amount exceeds the available linked-bank balance.");
    }
    if (Math.round(quote.principal * 100) !== input.amountCents) {
      throw new HttpsError("internal", "Simulator returned an unexpected withdrawal principal.");
    }

    const simulatorResult = await executeWithdrawal(accessToken, operationId, input.amount);
    if (Math.round(simulatorResult.principal * 100) !== input.amountCents) {
      throw new HttpsError("internal", "Simulator completed an unexpected withdrawal amount.");
    }

    return db.runTransaction(async (transaction) => {
      const [operationSnapshot, walletSnapshot] = await Promise.all([
        transaction.get(operationRef),
        transaction.get(walletRef),
      ]);
      if (!operationSnapshot.exists) {
        throw new HttpsError("aborted", "Withdrawal operation record is missing.");
      }
      const operation = operationSnapshot.data()!;
      assertMatchingOperation(operation, input);
      if (operation.status === "completed") {
        return completedResult(operationId, operation);
      }
      if (!walletSnapshot.exists) {
        throw new HttpsError("not-found", "Cash wallet not found.");
      }
      const wallet = walletSnapshot.data()!;
      assertCashWallet(wallet);

      const walletTransactionRef = walletRef.collection("transactions").doc(operationId);
      transaction.update(walletRef, {
        balance: admin.firestore.FieldValue.increment(simulatorResult.principal),
      });
      transaction.create(walletTransactionRef, {
        type: "income",
        amount: simulatorResult.principal,
        description: `Withdrawal from ${bank.bankName ?? "linked bank"}`,
        date: admin.firestore.Timestamp.now(),
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        operationType: "linkedBankCashWithdrawal",
        operationId,
        linkedBankId: input.linkedBankId,
        simulatorTransactionId: simulatorResult.transactionId,
        referenceId: simulatorResult.referenceId,
        fee: simulatorResult.fee,
        totalDebit: simulatorResult.totalDebit,
      });
      transaction.update(operationRef, {
        status: "completed",
        cashWalletName: wallet.name ?? "Cash wallet",
        principal: simulatorResult.principal,
        fee: simulatorResult.fee,
        totalDebit: simulatorResult.totalDebit,
        newBankBalance: simulatorResult.newBalance,
        simulatorTransactionId: simulatorResult.transactionId,
        simulatorReferenceId: simulatorResult.referenceId,
        completedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      return {
        operationId,
        cashWalletId: input.cashWalletId,
        cashWalletName: wallet.name ?? "Cash wallet",
        principal: simulatorResult.principal,
        fee: simulatorResult.fee,
        totalDebit: simulatorResult.totalDebit,
        newBankBalance: simulatorResult.newBalance,
        simulatorTransactionId: simulatorResult.transactionId,
      };
    });
  },
);
