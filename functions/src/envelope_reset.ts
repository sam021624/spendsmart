import { onSchedule } from "firebase-functions/v2/scheduler";
import * as admin from "firebase-admin";
import { logger } from "firebase-functions/v2";

/**
 * Scheduled Cloud Function that runs every day at midnight (Asia/Manila).
 * Handles envelope budget rollover based on each envelope's `resetPeriod`.
 *
 * ROLLOVER LOGIC:
 * - The ending balance becomes the next period's limit and starting balance.
 * - For example, ₱1,000 with ₱300 left becomes ₱300 / ₱300.
 * - A negative ending balance remains a carried debt.
 *
 * Reset periods:
 * - daily: rolls over every day
 * - weekly: rolls over every Monday
 * - bi-weekly: rolls over every 1st and 15th of the month
 * - monthly: rolls over on the 1st of each month
 *
 * Also sends a notification to the user summarizing the rollover.
 */
export const resetEnvelopes = onSchedule(
  {
    schedule: "0 0 * * *", // Every day at midnight
    timeZone: "Asia/Manila",
    retryCount: 3,
  },
  async () => {
    const db = admin.firestore();
    const now = new Date();
    const dayOfWeek = now.getDay(); // 0=Sun, 1=Mon, ...
    const dayOfMonth = now.getDate();

    // Determine which reset periods should trigger today
    const periodsToReset: string[] = ["daily"];

    if (dayOfWeek === 1) {
      periodsToReset.push("weekly");
    }

    if (dayOfMonth === 1 || dayOfMonth === 15) {
      periodsToReset.push("bi-weekly");
    }

    if (dayOfMonth === 1) {
      periodsToReset.push("monthly");
    }

    logger.info(`Rollover check for ${now.toISOString()}. Periods: ${periodsToReset.join(", ")}`);

    // Get all users
    const usersSnapshot = await db.collection("users").get();
    let totalReset = 0;

    for (const userDoc of usersSnapshot.docs) {
      const userId = userDoc.id;
      const userData = userDoc.data();
      const fcmToken = userData.fcmToken as string | undefined;

      const envelopesRef = db
        .collection("users")
        .doc(userId)
        .collection("envelopes");

      // Query envelopes that match any of the reset periods for today
      // Only reset 'spending' type envelopes (not 'bill' type)
      const envelopesSnapshot = await envelopesRef
        .where("resetPeriod", "in", periodsToReset)
        .get();

      if (envelopesSnapshot.empty) continue;

      const batch = db.batch();
      let count = 0;
      const rolloverDetails: { name: string; carried: number; newAvailable: number }[] = [];

      for (const envDoc of envelopesSnapshot.docs) {
        const data = envDoc.data();
        const type = data.type as string ?? "spending";

        // Skip bill-type envelopes — they don't reset
        if (type === "bill") continue;

        const budgetAmount = (data.budgetAmount as number) ?? 0;
        const currentRemaining = (data.remainingAmount as number) ?? 0;
        const previousRolloverAmount =
          typeof data.lastRolloverAmount === "number"
            ? data.lastRolloverAmount
            : null;

        // Repair the exact state written by the former additive formula:
        // remaining = budget + previous rollover. It duplicated the budget
        // rather than using the ending balance as the next period's limit.
        const isLegacyRolloverMismatch =
          data.lastResetAt != null &&
          previousRolloverAmount !== null &&
          Math.abs(
            currentRemaining - (budgetAmount + previousRolloverAmount),
          ) < 0.001;
        const carriedAmount =
          isLegacyRolloverMismatch && previousRolloverAmount !== null
            ? previousRolloverAmount
            : currentRemaining;

        batch.update(envDoc.ref, {
          budgetAmount: carriedAmount,
          remainingAmount: carriedAmount,
          lastRolloverAt: admin.firestore.FieldValue.serverTimestamp(),
          lastRolloverAmount: admin.firestore.FieldValue.delete(),
          lastResetAt: admin.firestore.FieldValue.delete(),
        });

        rolloverDetails.push({
          name: data.name as string,
          carried: carriedAmount,
          newAvailable: carriedAmount,
        });

        count++;
      }

      if (count > 0) {
        await batch.commit();
        totalReset += count;

        // Send rollover notification
        const surplusEnvelopes = rolloverDetails.filter(d => d.carried > 0);
        const debtEnvelopes = rolloverDetails.filter(d => d.carried < 0);
        const evenEnvelopes = rolloverDetails.filter(d => d.carried === 0);

        let notifBody = `${count} envelope${count === 1 ? "" : "s"} rolled over for the new period.`;
        if (surplusEnvelopes.length > 0) {
          const totalSurplus = surplusEnvelopes.reduce((s, d) => s + d.carried, 0);
          notifBody += ` ₱${totalSurplus.toFixed(0)} surplus carried forward.`;
        }
        if (debtEnvelopes.length > 0) {
          const totalDebt = debtEnvelopes.reduce((s, d) => s + Math.abs(d.carried), 0);
          notifBody += ` ₱${totalDebt.toFixed(0)} overspent carried as debt.`;
        }

        // Store notification
        await db.collection("users").doc(userId).collection("notifications").add({
          title: "Budget Rollover 🔄",
          body: notifBody,
          type: "budget_rollover",
          details: rolloverDetails,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          isRead: false,
        });

        // Send FCM push notification
        if (fcmToken) {
          try {
            await admin.messaging().send({
              token: fcmToken,
              notification: {
                title: "Budget Rollover 🔄",
                body: notifBody,
              },
            });
          } catch (fcmError) {
            logger.warn(`FCM send failed for user ${userId}: ${fcmError}`);
          }
        }

        logger.info(`Rolled over ${count} envelopes for user ${userId}. Details: ${JSON.stringify(rolloverDetails)}`);
      }
    }

    logger.info(`Envelope rollover complete. Total envelopes processed: ${totalReset}`);
  }
);
