import { onDocumentCreated, onDocumentUpdated } from "firebase-functions/v2/firestore";
import { onSchedule } from "firebase-functions/v2/scheduler";
import * as admin from "firebase-admin";

/**
 * Result of a threshold crossing check for a single threshold level.
 */
export interface ThresholdCheckResult {
  thresholdCrossed: boolean;
  level: 80 | 100;
  percentage: number;
  envelopeName: string;
}

/**
 * Pure function that checks whether the 80% or 100% spending threshold
 * was newly crossed by comparing before/after envelope states.
 *
 * - 80% threshold: before remaining/budget > 0.2 AND after remaining/budget <= 0.2
 * - 100% threshold: before remaining > 0 AND after remaining <= 0
 *
 * If the threshold was already crossed in the "before" state, it will NOT
 * fire again (stateless deduplication).
 *
 * Returns an empty array if budgetAmount is 0 (division by zero guard).
 */
export function checkThresholdCrossing(
  before: { budgetAmount: number; remainingAmount: number },
  after: { budgetAmount: number; remainingAmount: number; name: string }
): ThresholdCheckResult[] {
  const results: ThresholdCheckResult[] = [];

  // Guard against division by zero when budgetAmount is 0
  if (after.budgetAmount === 0 || before.budgetAmount === 0) {
    return results;
  }

  const afterPercentageUsed = ((after.budgetAmount - after.remainingAmount) / after.budgetAmount) * 100;
  // Cap at 100 so we never report "160% used"
  const clampedPercentage = Math.min(100, Math.round(afterPercentageUsed));

  // Check 80% threshold crossing
  // Before: remaining/budget > 0.2 (usage < 80%)
  // After: remaining/budget <= 0.2 (usage >= 80%)
  const beforeRatio = before.remainingAmount / before.budgetAmount;
  const afterRatio = after.remainingAmount / after.budgetAmount;

  if (beforeRatio > 0.2 && afterRatio <= 0.2) {
    results.push({
      thresholdCrossed: true,
      level: 80,
      percentage: clampedPercentage,
      envelopeName: after.name,
    });
  }

  // Check 100% threshold crossing
  // Before: remaining > 0
  // After: remaining <= 0
  if (before.remainingAmount > 0 && after.remainingAmount <= 0) {
    results.push({
      thresholdCrossed: true,
      level: 100,
      percentage: clampedPercentage,
      envelopeName: after.name,
    });
  }

  return results;
}

export const onAnnouncementCreated = onDocumentCreated(
  "cms/main_content/announcements/{announcementId}",
  async (event) => {
    const data = event.data?.data();
    if (!data) return;

    const title = data.title as string;
    const body = data.body as string;
    const targetAudience = (data.targetAudience as string) ?? "all";
    const announcementId = event.params.announcementId;

    const usersSnap = await admin.firestore().collection("users").get();
    const batch = admin.firestore().batch();
    const fcmTokens: string[] = [];

    for (const userDoc of usersSnap.docs) {
      const userData = userDoc.data();
      const accountType = (userData.accountType ?? "standard").toLowerCase();
      console.log(`User ${userDoc.id}: accountType=${accountType}, targetAudience=${targetAudience}`);

      if (targetAudience === "premium" && accountType !== "premium") continue;
      if (targetAudience === "standard" && accountType === "premium") continue;

      const notifRef = admin.firestore()
        .collection("users").doc(userDoc.id)
        .collection("notifications").doc(announcementId);

      batch.set(notifRef, {
        id: announcementId, title, body,
        createdAt: data.createdAt ?? admin.firestore.FieldValue.serverTimestamp(),
        isRead: false,
      });

      const notifSettings = await admin.firestore()
        .collection("users").doc(userDoc.id)
        .collection("settings").doc("notifications").get();
      const pushEnabled = notifSettings.data()?.pushEnabled ?? true;
      const token = userData.fcmToken as string | undefined;

      if (token && pushEnabled) {
        fcmTokens.push(token);
      } else {
        console.log(`Skipping user ${userDoc.id}: pushEnabled=${pushEnabled}, hasToken=${!!token}`);
      }
    }

    await batch.commit();

    if (fcmTokens.length > 0) {
      for (let i = 0; i < fcmTokens.length; i += 500) {
        const chunk = fcmTokens.slice(i, i + 500);
        const response = await admin.messaging().sendEachForMulticast({
          tokens: chunk,
          notification: { title, body },
          data: { announcementId },
        });
        console.log(`FCM sent: ${response.successCount} success, ${response.failureCount} failed`);
        response.responses.forEach((r, idx) => {
          if (!r.success) console.error(`Token failed: ${r.error?.code} - ${r.error?.message}`);
        });
      }
    }

    console.log(`Announcement ${announcementId} sent to ${fcmTokens.length} users`);
  }
);

const manilaTimeZone = "Asia/Manila";
const billReminderDays = [3, 1, 0] as const;

type CalendarDate = {
  year: number;
  month: number;
  day: number;
};

type BillReminder = {
  dueDate: CalendarDate;
  daysBefore: (typeof billReminderDays)[number];
};

function manilaDate(value: Date = new Date()): CalendarDate {
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone: manilaTimeZone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).formatToParts(value);
  const part = (type: string) => Number(parts.find((item) => item.type === type)?.value);
  return { year: part("year"), month: part("month"), day: part("day") };
}

function addCalendarDays(date: CalendarDate, days: number): CalendarDate {
  const result = new Date(Date.UTC(date.year, date.month - 1, date.day + days));
  return {
    year: result.getUTCFullYear(),
    month: result.getUTCMonth() + 1,
    day: result.getUTCDate(),
  };
}

function calendarDateFrom(value: unknown): CalendarDate | null {
  if (typeof value === "string") {
    const match = /^(\d{4})-(\d{2})-(\d{2})/.exec(value);
    if (match) {
      const [year, month, day] = match.slice(1).map(Number);
      const candidate = new Date(Date.UTC(year, month - 1, day));
      if (
        candidate.getUTCFullYear() === year &&
        candidate.getUTCMonth() + 1 === month &&
        candidate.getUTCDate() === day
      ) {
        return { year, month, day };
      }
    }

    const parsed = new Date(value);
    return Number.isNaN(parsed.getTime()) ? null : manilaDate(parsed);
  }

  if (value instanceof Date) return manilaDate(value);
  if (
    value &&
    typeof value === "object" &&
    "toDate" in value &&
    typeof (value as { toDate?: unknown }).toDate === "function"
  ) {
    return manilaDate((value as { toDate: () => Date }).toDate());
  }
  return null;
}

function dateKey(date: CalendarDate): string {
  return `${date.year}-${String(date.month).padStart(2, "0")}-${String(date.day).padStart(2, "0")}`;
}

function matchingReminder(dueDate: CalendarDate, today: CalendarDate): BillReminder | null {
  for (const daysBefore of billReminderDays) {
    const reminderDate = addCalendarDays(today, daysBefore);
    if (
      dueDate.year === reminderDate.year &&
      dueDate.month === reminderDate.month &&
      dueDate.day === reminderDate.day
    ) {
      return { dueDate, daysBefore };
    }
  }
  return null;
}

function recurringTemplateReminder(
  template: FirebaseFirestore.DocumentData,
  today: CalendarDate
): BillReminder | null {
  const fallbackDueDate = calendarDateFrom(template.dueDate);
  const recurrenceDay = Number(template.recurrenceDay ?? fallbackDueDate?.day);
  if (!Number.isInteger(recurrenceDay) || recurrenceDay < 1 || recurrenceDay > 31) return null;

  for (const daysBefore of billReminderDays) {
    const dueDate = addCalendarDays(today, daysBefore);
    const finalDayOfMonth = new Date(Date.UTC(dueDate.year, dueDate.month, 0)).getUTCDate();
    if (dueDate.day === Math.min(recurrenceDay, finalDayOfMonth)) {
      return { dueDate, daysBefore };
    }
  }
  return null;
}

function reminderCopy(billName: string, daysBefore: number) {
  if (daysBefore === 0) {
    return {
      title: "Bill Due Today 📅",
      body: `${billName} is due today. Don't forget to pay!`,
    };
  }
  if (daysBefore === 1) {
    return {
      title: "Bill Due Tomorrow 📅",
      body: `${billName} is due tomorrow. Don't forget to pay!`,
    };
  }
  return {
    title: "Bill Due Soon 📅",
    body: `${billName} is due in ${daysBefore} days. Plan your payment now.`,
  };
}

/**
 * Sends in-app bill reminders three days before, one day before, and on the
 * due date. It reads active planning bill envelopes and retains legacy bill
 * support while using deterministic notification IDs to prevent duplicates.
 */
export const dailyBillReminder = onSchedule(
  { schedule: "0 9 * * *", timeZone: manilaTimeZone, retryCount: 3 },
  async () => {
    const db = admin.firestore();
    const today = manilaDate();
    const usersSnap = await db.collection("users").get();
    let createdCount = 0;

    for (const userDoc of usersSnap.docs) {
      const userData = userDoc.data();
      const settingsSnap = await userDoc.ref.collection("settings").doc("notifications").get();
      const billReminders = settingsSnap.data()?.billReminders ?? true;
      if (!billReminders) continue;

      const pushEnabled = settingsSnap.data()?.pushEnabled ?? true;
      const token = userData.fcmToken as string | undefined;
      const envelopesSnap = await userDoc.ref
        .collection("envelopes")
        .where("type", "==", "bill")
        .get();
      const envelopeIds = new Set(envelopesSnap.docs.map((doc) => doc.id));

      const sendReminder = async ({
        source,
        billId,
        billName,
        envelopeId,
        reminder,
      }: {
        source: "envelope" | "legacy" | "recurring";
        billId: string;
        billName: string;
        envelopeId?: string;
        reminder: BillReminder;
      }) => {
        const dueDateKey = dateKey(reminder.dueDate);
        const notificationId = `bill_reminder_${source}_${billId}_${dueDateKey}_${reminder.daysBefore}`;
        const notificationRef = userDoc.ref.collection("notifications").doc(notificationId);
        const { title, body } = reminderCopy(billName, reminder.daysBefore);

        const created = await db.runTransaction(async (transaction) => {
          if ((await transaction.get(notificationRef)).exists) return false;
          transaction.create(notificationRef, {
            type: "bill_reminder",
            envelopeId: envelopeId ?? null,
            billId,
            dueDate: dueDateKey,
            daysBefore: reminder.daysBefore,
            title,
            body,
            isRead: false,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
          });
          return true;
        });
        if (!created) return;

        createdCount++;
        if (!pushEnabled || !token) {
          console.log(
            `Created in-app bill reminder for ${userDoc.id}; FCM skipped: pushEnabled=${pushEnabled}, hasToken=${!!token}`
          );
          return;
        }

        try {
          await admin.messaging().send({
            token,
            notification: { title, body },
            data: {
              type: "bill_reminder",
              billId,
              dueDate: dueDateKey,
              daysBefore: String(reminder.daysBefore),
              ...(envelopeId ? { envelopeId } : {}),
            },
          });
        } catch (error) {
          console.error(`FCM bill reminder failed for ${userDoc.id}:`, error);
        }
      };

      for (const envelopeDoc of envelopesSnap.docs) {
        const envelope = envelopeDoc.data();
        if (envelope.isRecurringTemplate === true) {
          if (envelope.recurrenceActive === false) continue;
          const reminder = recurringTemplateReminder(envelope, today);
          if (!reminder) continue;

          const seriesId = typeof envelope.recurrenceSeriesId === "string"
            ? envelope.recurrenceSeriesId
            : envelopeDoc.id;
          const occurrenceId = `${seriesId}_${reminder.dueDate.year}${String(reminder.dueDate.month).padStart(2, "0")}`;
          // On the due date, a generated occurrence is the payable bill. It
          // owns the reminder to avoid duplicate template and occurrence alerts.
          if (reminder.daysBefore === 0 && envelopeIds.has(occurrenceId)) continue;

          await sendReminder({
            source: "recurring",
            billId: envelopeDoc.id,
            billName: typeof envelope.name === "string" ? envelope.name : "Your bill",
            envelopeId: envelopeDoc.id,
            reminder,
          });
          continue;
        }

        const remainingAmount = Number(envelope.remainingAmount);
        if (envelope.isPaid === true || !Number.isFinite(remainingAmount) || remainingAmount <= 0) {
          continue;
        }
        const dueDate = calendarDateFrom(envelope.dueDate);
        if (!dueDate) continue;
        const reminder = matchingReminder(dueDate, today);
        if (!reminder) continue;

        await sendReminder({
          source: "envelope",
          billId: envelopeDoc.id,
          billName: typeof envelope.name === "string" ? envelope.name : "Your bill",
          envelopeId: envelopeDoc.id,
          reminder,
        });
      }

      // Keep existing legacy bills supported without duplicating records that
      // already have an active planning-bill envelope.
      const legacyBillsSnap = await userDoc.ref.collection("bills").get();
      for (const billDoc of legacyBillsSnap.docs) {
        const bill = billDoc.data();
        const envelopeId = typeof bill.envelopeId === "string" ? bill.envelopeId : undefined;
        if (bill.isPaid === true || (envelopeId && envelopeIds.has(envelopeId))) continue;
        const dueDate = calendarDateFrom(bill.dueDate);
        if (!dueDate) continue;
        const reminder = matchingReminder(dueDate, today);
        if (!reminder) continue;

        await sendReminder({
          source: "legacy",
          billId: billDoc.id,
          billName: typeof bill.name === "string" ? bill.name : "Your bill",
          envelopeId,
          reminder,
        });
      }
    }

    console.log(`Created ${createdCount} bill reminder(s) for ${dateKey(today)}.`);
  }
);

export const onEnvelopeUpdated = onDocumentUpdated(
  "users/{userId}/envelopes/{envelopeId}",
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after) return;

    const userId = event.params.userId;
    const envelopeId = event.params.envelopeId;

    // Use the pure threshold crossing detection function
    const thresholdResults = checkThresholdCrossing(
      {
        budgetAmount: (before.budgetAmount as number) ?? 0,
        remainingAmount: (before.remainingAmount as number) ?? 0,
      },
      {
        budgetAmount: (after.budgetAmount as number) ?? 0,
        remainingAmount: (after.remainingAmount as number) ?? 0,
        name: (after.name as string) ?? "",
      }
    );

    if (thresholdResults.length === 0) return;

    // Read user notification settings
    const settingsSnap = await admin.firestore()
      .collection("users").doc(userId)
      .collection("settings").doc("notifications").get();
    const pushEnabled = settingsSnap.data()?.pushEnabled ?? true;
    const overspendingAlerts = settingsSnap.data()?.overspendingAlerts ?? true;

    // Get user FCM token for push notifications
    const userData = (await admin.firestore().collection("users").doc(userId).get()).data();
    const token = userData?.fcmToken as string | undefined;

    for (const result of thresholdResults) {
      // Determine message based on threshold level
      const title = result.level === 100
        ? "Budget Fully Used 🚨"
        : "Budget Warning ⚠️";
      const body = result.level === 100
        ? `You've used up your entire ${result.envelopeName} budget`
        : `You've used ${result.percentage}% of your ${result.envelopeName} budget`;

      // Always create the Notification_Document regardless of push settings
      await admin.firestore()
        .collection("users").doc(userId)
        .collection("notifications").add({
          type: "threshold_alert",
          envelopeId,
          thresholdLevel: result.level,
          title,
          body,
          isRead: false,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });

      // Send FCM only if pushEnabled AND overspendingAlerts are true
      if (pushEnabled && overspendingAlerts && token) {
        try {
          await admin.messaging().send({
            token,
            notification: { title, body },
            data: { envelopeId, thresholdLevel: String(result.level) },
          });
          console.log(`Threshold alert (${result.level}%) sent to ${userId} for ${result.envelopeName}`);
        } catch (err) {
          console.error(`FCM send failed for ${userId}:`, err);
        }
      } else {
        console.log(
          `Skipping FCM for ${userId}: pushEnabled=${pushEnabled}, overspendingAlerts=${overspendingAlerts}, hasToken=${!!token}`
        );
      }
    }
  }
);

/**
 * Runs every day at 8:00 PM (20:00) UTC+8 (12:00 UTC).
 * For each user who has NOT logged any transactions today,
 * sends a push notification reminding them to log their expenses.
 */
export const dailyExpenseReminder = onSchedule("every day 12:00", async () => {
  const now = new Date();

  // Start of today in UTC (approximates UTC+8 day boundary)
  const startOfToday = new Date(now);
  startOfToday.setUTCHours(0, 0, 0, 0);

  const usersSnap = await admin.firestore().collection("users").get();

  const messages = [
    "Did you spend anything today? Log it now to stay on budget! 💸",
    "Quick check-in: have you tracked your expenses today? 📊",
    "Don't forget to log today's spending before you forget! 🧾",
    "Staying on budget starts with tracking. Log your expenses now! ✅",
    "A few seconds to log your expenses goes a long way. Do it now! 💡",
  ];

  for (const userDoc of usersSnap.docs) {
    const userData = userDoc.data();
    const token = userData.fcmToken as string | undefined;
    if (!token) continue;

    // Check notification settings
    const settingsSnap = await admin.firestore()
      .collection("users").doc(userDoc.id)
      .collection("settings").doc("notifications").get();
    const pushEnabled = settingsSnap.data()?.pushEnabled ?? true;
    const expenseReminders = settingsSnap.data()?.expenseReminders ?? true;
    if (!pushEnabled || !expenseReminders) continue;

    // Check if user has logged any transactions today
    const txSnap = await admin.firestore()
      .collection("users").doc(userDoc.id)
      .collection("transactions")
      .where("timestamp", ">=", admin.firestore.Timestamp.fromDate(startOfToday))
      .limit(1)
      .get();

    // If they already logged something today, skip them
    if (!txSnap.empty) continue;

    // Pick a random reminder message
    const body = messages[Math.floor(Math.random() * messages.length)];
    const title = "Time to Log Your Expenses 📝";

    try {
      await admin.messaging().send({
        token,
        notification: { title, body },
      });

      await admin.firestore()
        .collection("users").doc(userDoc.id)
        .collection("notifications").add({
          title,
          body,
          isRead: false,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });

      console.log(`Expense reminder sent to ${userDoc.id}`);
    } catch (err) {
      console.error(`Failed to send expense reminder to ${userDoc.id}:`, err);
    }
  }
});
