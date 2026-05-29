import { onSchedule } from "firebase-functions/v2/scheduler";
import * as admin from "firebase-admin";
import { logger } from "firebase-functions/v2";

/**
 * Scheduled Cloud Function that runs every day at midnight (UTC+8 for PH).
 * Checks all users' envelopes and resets the `remainingAmount` to `budgetAmount`
 * based on the envelope's `resetPeriod` field.
 *
 * Reset periods:
 * - daily: resets every day
 * - weekly: resets every Monday
 * - bi-weekly: resets every 1st and 15th of the month
 * - monthly: resets on the 1st of each month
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

    logger.info(`Reset check for ${now.toISOString()}. Resetting: ${periodsToReset.join(", ")}`);

    // Get all users
    const usersSnapshot = await db.collection("users").get();
    let totalReset = 0;

    for (const userDoc of usersSnapshot.docs) {
      const envelopesRef = db
        .collection("users")
        .doc(userDoc.id)
        .collection("envelopes");

      // Query envelopes that match any of the reset periods for today
      const envelopesSnapshot = await envelopesRef
        .where("resetPeriod", "in", periodsToReset)
        .get();

      if (envelopesSnapshot.empty) continue;

      // Batch update all matching envelopes
      const batch = db.batch();
      let count = 0;

      for (const envDoc of envelopesSnapshot.docs) {
        const data = envDoc.data();
        const budgetAmount = data.budgetAmount ?? 0;

        // Reset remainingAmount back to budgetAmount
        batch.update(envDoc.ref, {
          remainingAmount: budgetAmount,
          lastResetAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        count++;
      }

      if (count > 0) {
        await batch.commit();
        totalReset += count;
        logger.info(`Reset ${count} envelopes for user ${userDoc.id}`);
      }
    }

    logger.info(`Envelope reset complete. Total envelopes reset: ${totalReset}`);
  }
);
