import { onSchedule } from "firebase-functions/v2/scheduler";
import * as admin from "firebase-admin";
import { logger } from "firebase-functions/v2";

/**
 * Scheduled Cloud Function that runs every day at midnight (Asia/Manila).
 * Handles envelope budget rollover based on each envelope's `resetPeriod`.
 *
 * ROLLOVER LOGIC:
 * - Unspent budget carries forward (surplus rolls over)
 * - Overspent budget carries forward as debt (reduces next period's available)
 * - Formula: newRemaining = budgetAmount + previousRemaining
 *   (if previousRemaining was -100, new period starts with budget - 100)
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

        // ROLLOVER: carry forward the difference
        // If user underspent (remaining > 0): surplus rolls over
        // If user overspent (remaining < 0): debt carries forward
        const carriedOver = currentRemaining - budgetAmount; // How much was left/owed from spending
        const newRemaining = budgetAmount + carriedOver; // = currentRemaining (but conceptually: fresh budget + carry)

        // Actually, the correct rollover is:
        // newRemaining = budgetAmount + (currentRemaining)
        // where currentRemaining is what's left (positive = surplus, negative = debt)
        // But since remaining IS the leftover, the new period should be:
        // newRemaining = budgetAmount + surplus (or - debt)
        // surplus = currentRemaining (what wasn't spent)
        // So: newRemaining = budgetAmount + currentRemaining
        // Wait — that doubles the budget. Let me think again.
        //
        // At period start: remaining = budget (e.g. 5000)
        // User spends 3000: remaining = 2000 (surplus of 2000)
        // User spends 6000: remaining = -1000 (overspent by 1000)
        //
        // Rollover means:
        // - Surplus: next period gets budget + surplus = 5000 + 2000 = 7000
        // - Overspent: next period gets budget - debt = 5000 - 1000 = 4000
        //
        // Formula: newRemaining = budgetAmount + currentRemaining
        // Wait no — currentRemaining is already the surplus/debt.
        // If remaining = 2000 and budget = 5000: surplus = 2000
        // New remaining = 5000 + 2000 = 7000 ✓
        //
        // If remaining = -1000 and budget = 5000: debt = 1000
        // New remaining = 5000 + (-1000) = 4000 ✓
        //
        // So the formula IS: newRemaining = budgetAmount + currentRemaining

        const rolledOverRemaining = budgetAmount + currentRemaining;

        batch.update(envDoc.ref, {
          remainingAmount: rolledOverRemaining,
          lastResetAt: admin.firestore.FieldValue.serverTimestamp(),
          lastRolloverAmount: currentRemaining, // Store what was carried for transparency
        });

        rolloverDetails.push({
          name: data.name as string,
          carried: currentRemaining,
          newAvailable: rolledOverRemaining,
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
