/**
 * Spending prediction utilities and scheduled Cloud Function for AI-powered
 * overspend alerts.
 *
 * Pure utility functions calculate spending velocity and project total spending
 * for a given envelope reset period. The spendingPrediction scheduled function
 * runs daily at 08:00 Asia/Manila, evaluates all active envelopes, and sends
 * AI-generated prediction notifications when overspending is projected.
 */

import { onSchedule } from "firebase-functions/v2/scheduler";
import * as admin from "firebase-admin";
import axios from "axios";

/**
 * Calculates the spending velocity (amount spent per day).
 *
 * @param totalSpent - Total amount spent so far in the current period
 * @param daysElapsed - Number of days elapsed in the current period (must be > 0)
 * @returns Spending rate per day
 */
export function calculateSpendingVelocity(
  totalSpent: number,
  daysElapsed: number
): number {
  return totalSpent / daysElapsed;
}

/**
 * Projects the total spending for the full period based on current velocity.
 *
 * @param velocity - Spending rate per day (from calculateSpendingVelocity)
 * @param totalDaysInPeriod - Total number of days in the reset period
 * @returns Projected total spending for the period
 */
export function projectTotalSpending(
  velocity: number,
  totalDaysInPeriod: number
): number {
  return velocity * totalDaysInPeriod;
}

/**
 * Calculates the start date of the current reset period based on the reset type.
 *
 * Period definitions (matching envelope_reset.ts conventions):
 * - daily: start of today
 * - weekly: most recent Monday
 * - bi-weekly: most recent 1st or 15th of the month
 * - monthly: 1st of the current month
 *
 * @param resetPeriod - The envelope's reset period type
 * @param now - The current date/time
 * @returns The start date of the current period
 */
export function getPeriodStartDate(resetPeriod: string, now: Date): Date {
  const year = now.getFullYear();
  const month = now.getMonth();
  const dayOfMonth = now.getDate();

  switch (resetPeriod) {
    case "daily":
      return new Date(year, month, dayOfMonth);

    case "weekly": {
      // Most recent Monday (day 1). If today is Sunday (0), go back 6 days.
      const dayOfWeek = now.getDay();
      const daysFromMonday = dayOfWeek === 0 ? 6 : dayOfWeek - 1;
      return new Date(year, month, dayOfMonth - daysFromMonday);
    }

    case "bi-weekly": {
      // Most recent 1st or 15th of the month
      if (dayOfMonth >= 15) {
        return new Date(year, month, 15);
      }
      return new Date(year, month, 1);
    }

    case "monthly":
      return new Date(year, month, 1);

    default:
      return new Date(year, month, dayOfMonth);
  }
}

/**
 * Returns the total number of days in the given period type.
 *
 * - daily: 1
 * - weekly: 7
 * - bi-weekly: days from periodStartDate to the next boundary (1st or 15th)
 * - monthly: total days in the month of periodStartDate
 *
 * @param resetPeriod - The envelope's reset period type
 * @param periodStartDate - The start date of the current period (from getPeriodStartDate)
 * @returns Total number of days in the period
 */
export function getTotalDaysInPeriod(
  resetPeriod: string,
  periodStartDate: Date
): number {
  switch (resetPeriod) {
    case "daily":
      return 1;

    case "weekly":
      return 7;

    case "bi-weekly": {
      // Period runs from 1st to 14th or from 15th to end of month
      const startDay = periodStartDate.getDate();
      if (startDay === 1) {
        // Period is 1st through 14th = 14 days
        return 14;
      }
      // Period starts on 15th, runs to end of month
      const year = periodStartDate.getFullYear();
      const month = periodStartDate.getMonth();
      const daysInMonth = new Date(year, month + 1, 0).getDate();
      return daysInMonth - 14;
    }

    case "monthly": {
      // Total days in the month
      const year = periodStartDate.getFullYear();
      const month = periodStartDate.getMonth();
      return new Date(year, month + 1, 0).getDate();
    }

    default:
      return 1;
  }
}


/**
 * Scheduled Cloud Function: spendingPrediction
 *
 * Runs daily at 08:00 Asia/Manila. For each user, evaluates all active envelopes
 * (budgetAmount > 0) with at least 2 days of spending data. If projected spending
 * exceeds the budget, calls OpenRouter API for a natural-language insight and
 * creates a notification + sends FCM push.
 */
export const spendingPrediction = onSchedule(
  {
    schedule: "0 8 * * *",
    timeZone: "Asia/Manila",
    secrets: ["OPENROUTER_API_KEY"],
  },
  async () => {
    const usersSnap = await admin.firestore().collection("users").get();

    for (const userDoc of usersSnap.docs) {
      const userId = userDoc.id;
      const userData = userDoc.data();
      const token = userData.fcmToken as string | undefined;

      // Get active envelopes (budgetAmount > 0)
      const envelopesSnap = await admin.firestore()
        .collection("users").doc(userId)
        .collection("envelopes")
        .where("budgetAmount", ">", 0)
        .get();

      for (const envelopeDoc of envelopesSnap.docs) {
        const envelope = envelopeDoc.data();
        const envelopeId = envelopeDoc.id;
        const envelopeName = (envelope.name as string) ?? "";
        const budgetAmount = (envelope.budgetAmount as number) ?? 0;
        const resetPeriod = (envelope.resetPeriod as string) ?? "monthly";

        const now = new Date();
        const periodStart = getPeriodStartDate(resetPeriod, now);
        const totalDaysInPeriod = getTotalDaysInPeriod(resetPeriod, periodStart);

        // Calculate days elapsed since period start
        const msPerDay = 24 * 60 * 60 * 1000;
        const daysElapsed = Math.floor((now.getTime() - periodStart.getTime()) / msPerDay);

        // Skip if fewer than 2 days of data
        if (daysElapsed < 2) continue;

        // Query transactions in current period for this envelope
        const txSnap = await admin.firestore()
          .collection("users").doc(userId)
          .collection("transactions")
          .where("envelopeId", "==", envelopeId)
          .where("timestamp", ">=", admin.firestore.Timestamp.fromDate(periodStart))
          .get();

        // Sum transaction amounts
        let totalSpent = 0;
        for (const txDoc of txSnap.docs) {
          totalSpent += (txDoc.data().amount as number) ?? 0;
        }

        // Calculate velocity and projection
        const velocity = calculateSpendingVelocity(totalSpent, daysElapsed);
        const projected = projectTotalSpending(velocity, totalDaysInPeriod);

        // Only notify if projected exceeds budget
        if (projected <= budgetAmount) continue;

        const overspendAmount = projected - budgetAmount;
        const periodLabel = resetPeriod === "daily" ? "day"
          : resetPeriod === "weekly" ? "week"
          : resetPeriod === "bi-weekly" ? "period"
          : "month";

        // Attempt OpenRouter API call for natural-language insight
        let notificationBody: string;
        try {
          const apiKey = process.env.OPENROUTER_API_KEY;
          const prompt = `You are a personal finance assistant. The user has an envelope budget called "${envelopeName}" with a budget of ₱${budgetAmount.toFixed(2)} for this ${periodLabel}. Based on their spending velocity of ₱${velocity.toFixed(2)}/day over ${daysElapsed} days, they are projected to spend ₱${projected.toFixed(2)}, which is ₱${overspendAmount.toFixed(2)} over budget. Give a brief natural-language insight (1-2 sentences) and one actionable suggestion to help them stay within budget. Be specific and encouraging.`;

          const response = await axios.post(
            "https://openrouter.ai/api/v1/chat/completions",
            {
              model: "openai/gpt-4o-mini",
              max_tokens: 200,
              temperature: 0.5,
              messages: [
                { role: "user", content: prompt },
              ],
            },
            {
              headers: {
                Authorization: `Bearer ${apiKey}`,
                "Content-Type": "application/json",
              },
              timeout: 30000,
            }
          );

          const aiContent = response.data.choices?.[0]?.message?.content?.trim();
          notificationBody = aiContent || `Based on your pattern, you'll likely overspend on ${envelopeName} by ₱${overspendAmount.toFixed(2)} this ${periodLabel}`;
        } catch (err) {
          console.error(`OpenRouter API failed for user ${userId}, envelope ${envelopeName}:`, err);
          // Fallback to template-based message
          notificationBody = `Based on your pattern, you'll likely overspend on ${envelopeName} by ₱${overspendAmount.toFixed(2)} this ${periodLabel}`;
        }

        const title = "Spending Prediction 🔮";

        // Create notification document
        await admin.firestore()
          .collection("users").doc(userId)
          .collection("notifications").add({
            type: "ai_prediction",
            envelopeId,
            projectedOverspend: overspendAmount,
            title,
            body: notificationBody,
            isRead: false,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
          });

        // Send FCM push notification
        if (token) {
          try {
            await admin.messaging().send({
              token,
              notification: { title, body: notificationBody },
              data: { envelopeId, projectedOverspend: overspendAmount.toFixed(2) },
            });
            console.log(`Prediction sent to ${userId} for ${envelopeName}: overspend ₱${overspendAmount.toFixed(2)}`);
          } catch (err) {
            console.error(`FCM send failed for ${userId}:`, err);
          }
        }
      }
    }

    console.log("spendingPrediction completed");
  }
);
