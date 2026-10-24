import { onSchedule } from "firebase-functions/v2/scheduler";
import * as admin from "firebase-admin";
import { logger } from "firebase-functions/v2";

/**
 * Calculates the next execution date for a recurring expense based on frequency.
 *
 * - daily: adds exactly 1 day
 * - weekly: adds exactly 7 days
 * - bi-weekly: adds exactly 14 days
 * - monthly: adds 1 month, clamped to month end (e.g., Jan 31 → Feb 28)
 *
 * This is a pure function with no side effects.
 */
export function calculateNextExecutionDate(
  currentDate: Date,
  frequency: "daily" | "weekly" | "bi-weekly" | "monthly"
): Date {
  const result = new Date(currentDate.getTime());

  switch (frequency) {
    case "daily":
      result.setDate(result.getDate() + 1);
      break;
    case "weekly":
      result.setDate(result.getDate() + 7);
      break;
    case "bi-weekly":
      result.setDate(result.getDate() + 14);
      break;
    case "monthly": {
      const originalDay = result.getDate();
      // Move to next month by setting to day 1 first, then advancing month
      result.setMonth(result.getMonth() + 1, 1);
      // Get the last day of the new month
      const lastDayOfMonth = new Date(
        result.getFullYear(),
        result.getMonth() + 1,
        0
      ).getDate();
      // Clamp to month end if original day exceeds available days
      result.setDate(Math.min(originalDay, lastDayOfMonth));
      break;
    }
  }

  return result;
}

/**
 * Scheduled Cloud Function that runs daily at 00:30 Asia/Manila.
 * Executes all due recurring expenses by deducting from wallets and envelopes,
 * creating transaction records, and sending notifications.
 *
 * Runs after the envelope reset function (00:00) to ensure envelopes are
 * reset before recurring expenses are deducted for the new period.
 */
export const recurringExpenseScheduler = onSchedule(
  {
    schedule: "30 0 * * *",
    timeZone: "Asia/Manila",
    retryCount: 3,
  },
  async () => {
    const db = admin.firestore();
    const now = new Date();
    // Normalize today to start of day for comparison
    const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());

    const usersSnapshot = await db.collection("users").get();
    let totalExecuted = 0;
    let totalSkipped = 0;

    for (const userDoc of usersSnapshot.docs) {
      const userId = userDoc.id;
      const userData = userDoc.data();
      const fcmToken = userData.fcmToken as string | undefined;

      // Query recurring expenses that are due and not paused
      const recurringExpensesRef = db
        .collection("users")
        .doc(userId)
        .collection("recurringExpenses");

      const dueExpensesSnapshot = await recurringExpensesRef
        .where("nextExecutionDate", "<=", admin.firestore.Timestamp.fromDate(today))
        .where("isPaused", "!=", true)
        .get();

      if (dueExpensesSnapshot.empty) continue;

      for (const expenseDoc of dueExpensesSnapshot.docs) {
        const expense = expenseDoc.data();
        const expenseId = expenseDoc.id;
        const amount = expense.amount as number;
        const walletId = expense.walletId as string;
        const walletName = expense.walletName as string;
        const envelopeId = expense.envelopeId as string;
        const expenseName = expense.name as string;
        const frequency = expense.frequency as "daily" | "weekly" | "bi-weekly" | "monthly";

        try {
          // Read wallet document
          const walletRef = db.collection("users").doc(userId).collection("wallets").doc(walletId);
          const walletSnap = await walletRef.get();

          if (!walletSnap.exists) {
            logger.warn(`Wallet ${walletId} not found for user ${userId}, expense ${expenseId}`);
            await createFailureNotification(
              db, userId, fcmToken, expenseName, walletName,
              "Wallet not found. Please update your recurring expense."
            );
            totalSkipped++;
            continue;
          }

          const walletData = walletSnap.data()!;
          const walletBalance = walletData.balance as number;
          const walletType = walletData.type as string | undefined;

          // Check if debit wallet has insufficient funds
          if (walletType === "debit" && walletBalance < amount) {
            logger.info(`Insufficient balance for user ${userId}, expense ${expenseId}. Balance: ${walletBalance}, Amount: ${amount}`);
            await createFailureNotification(
              db, userId, fcmToken, expenseName, walletName,
              `Insufficient balance in ${walletName} (₱${walletBalance.toFixed(2)} available, ₱${amount.toFixed(2)} needed)`
            );
            totalSkipped++;
            continue;
          }

          // Read envelope document
          const envelopeRef = db.collection("users").doc(userId).collection("envelopes").doc(envelopeId);
          const envelopeSnap = await envelopeRef.get();

          if (!envelopeSnap.exists) {
            logger.warn(`Envelope ${envelopeId} not found for user ${userId}, expense ${expenseId}`);
            await createFailureNotification(
              db, userId, fcmToken, expenseName, walletName,
              "Envelope not found. Please update your recurring expense."
            );
            totalSkipped++;
            continue;
          }

          const envelopeData = envelopeSnap.data()!;
          const envelopeRemaining = envelopeData.remainingAmount as number;

          // Use Firestore transaction to atomically deduct wallet and envelope, create transaction
          await db.runTransaction(async (transaction) => {
            // Deduct wallet balance
            transaction.update(walletRef, {
              balance: walletBalance - amount,
            });

            // Deduct envelope remainingAmount
            transaction.update(envelopeRef, {
              remainingAmount: envelopeRemaining - amount,
            });

            // Create envelope transaction record
            const transactionRef = db
              .collection("users")
              .doc(userId)
              .collection("transactions")
              .doc();

            transaction.set(transactionRef, {
              id: transactionRef.id,
              productName: expenseName,
              amount: amount,
              walletId: walletId,
              envelopeId: envelopeId,
              timestamp: admin.firestore.FieldValue.serverTimestamp(),
              isAutoExecuted: true,
              recurringExpenseId: expenseId,
            });

            // Create wallet transaction record
            const walletTxRef = walletRef.collection("transactions").doc();

            transaction.set(walletTxRef, {
              type: "expense",
              amount: amount,
              description: expenseName,
              date: admin.firestore.Timestamp.fromDate(new Date()),
              createdAt: admin.firestore.FieldValue.serverTimestamp(),
            });
          });

          // Update nextExecutionDate
          const currentNextDate = (expense.nextExecutionDate as admin.firestore.Timestamp).toDate();
          const newNextDate = calculateNextExecutionDate(currentNextDate, frequency);
          await expenseDoc.ref.update({
            nextExecutionDate: admin.firestore.Timestamp.fromDate(newNextDate),
          });

          // Create confirmation notification and send FCM
          const notifBody = `Auto-deducted ₱${amount} for ${expenseName} from ${walletName}`;
          await db.collection("users").doc(userId).collection("notifications").add({
            title: "Recurring Expense Executed ✅",
            body: notifBody,
            type: "recurring_confirmation",
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
            isRead: false,
            envelopeId: envelopeId,
          });

          if (fcmToken) {
            try {
              await admin.messaging().send({
                token: fcmToken,
                notification: {
                  title: "Recurring Expense Executed ✅",
                  body: notifBody,
                },
              });
            } catch (fcmError) {
              logger.warn(`FCM send failed for user ${userId}: ${fcmError}`);
            }
          }

          totalExecuted++;
          logger.info(`Executed recurring expense ${expenseId} for user ${userId}: ₱${amount} from ${walletName}`);
        } catch (error) {
          logger.error(`Error executing recurring expense ${expenseId} for user ${userId}:`, error);
          await createFailureNotification(
            db, userId, fcmToken, expenseName, walletName,
            "An unexpected error occurred during execution."
          );
          totalSkipped++;
        }
      }
    }

    logger.info(`Recurring expense scheduler complete. Executed: ${totalExecuted}, Skipped: ${totalSkipped}`);
  }
);

/**
 * Helper to create a failure notification and send FCM for a recurring expense
 * that could not be executed.
 */
async function createFailureNotification(
  db: admin.firestore.Firestore,
  userId: string,
  fcmToken: string | undefined,
  expenseName: string,
  walletName: string,
  reason: string
): Promise<void> {
  const notifBody = `Failed to auto-deduct for ${expenseName} from ${walletName}. ${reason}`;

  await db.collection("users").doc(userId).collection("notifications").add({
    title: "Recurring Expense Failed ❌",
    body: notifBody,
    type: "recurring_failure",
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    isRead: false,
  });

  if (fcmToken) {
    try {
      await admin.messaging().send({
        token: fcmToken,
        notification: {
          title: "Recurring Expense Failed ❌",
          body: notifBody,
        },
      });
    } catch (fcmError) {
      logger.warn(`FCM send failed for failure notification, user ${userId}: ${fcmError}`);
    }
  }
}
