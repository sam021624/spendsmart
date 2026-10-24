import { onSchedule } from "firebase-functions/v2/scheduler";
import * as admin from "firebase-admin";
import { logger } from "firebase-functions/v2";

const timeZone = "Asia/Manila";

function todayInManila() {
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).formatToParts(new Date());
  const value = (type: string) => Number(parts.find((part) => part.type === type)?.value);
  return { year: value("year"), month: value("month"), day: value("day") };
}

function monthKey(year: number, month: number) {
  return `${year}-${String(month).padStart(2, "0")}`;
}

function dueDay(year: number, month: number, preferredDay: number) {
  return Math.min(preferredDay, new Date(year, month, 0).getDate());
}

export const recurringBillScheduler = onSchedule(
  { schedule: "35 0 * * *", timeZone, retryCount: 3 },
  async () => {
    const db = admin.firestore();
    const today = todayInManila();
    const occurrenceMonth = monthKey(today.year, today.month);
    const users = await db.collection("users").get();
    let created = 0;

    for (const user of users.docs) {
      const envelopes = user.ref.collection("envelopes");
      const templates = await envelopes.where("isRecurringTemplate", "==", true).get();
      for (const template of templates.docs) {
        const data = template.data();
        if (data.recurrenceActive === false || data.type !== "bill") continue;
        const day = Number(data.recurrenceDay);
        const amount = Number(data.recurringAmount ?? data.budgetAmount);
        if (!Number.isInteger(day) || day < 1 || day > 31 || amount <= 0) continue;
        if (today.day < dueDay(today.year, today.month, day)) continue;
        if (data.lastRecurringOccurrenceMonth === occurrenceMonth) continue;

        const seriesId = typeof data.recurrenceSeriesId === "string" ? data.recurrenceSeriesId : template.id;
        const occurrence = envelopes.doc(`${seriesId}_${today.year}${String(today.month).padStart(2, "0")}`);

        const didCreate = await db.runTransaction(async (transaction) => {
          const [freshTemplate, existingOccurrence] = await Promise.all([
            transaction.get(template.ref),
            transaction.get(occurrence),
          ]);
          const fresh = freshTemplate.data();
          if (!freshTemplate.exists || fresh?.recurrenceActive === false) return false;
          if (existingOccurrence.exists) {
            transaction.update(template.ref, { lastRecurringOccurrenceMonth: occurrenceMonth });
            return false;
          }

          const scheduledDay = dueDay(today.year, today.month, day);
          transaction.set(occurrence, {
            id: occurrence.id,
            name: fresh?.name ?? data.name,
            budgetAmount: amount,
            remainingAmount: amount,
            type: "bill",
            category: fresh?.category ?? "Bills",
            classification: fresh?.classification ?? "needs",
            resetPeriod: "monthly",
            dueDate: `${today.year}-${String(today.month).padStart(2, "0")}-${String(scheduledDay).padStart(2, "0")}T00:00:00.000`,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
            isPaid: false,
            isRecurringOccurrence: true,
            recurrenceSeriesId: seriesId,
            recurrenceDay: day,
            occurrenceMonth,
          });
          transaction.update(template.ref, { lastRecurringOccurrenceMonth: occurrenceMonth });
          return true;
        });
        if (didCreate) created++;
      }
    }
    logger.info(`Created ${created} recurring bill occurrence(s) for ${occurrenceMonth}.`);
  }
);
