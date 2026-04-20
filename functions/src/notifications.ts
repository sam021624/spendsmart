import { onDocumentCreated, onDocumentUpdated } from "firebase-functions/v2/firestore";
import { onSchedule } from "firebase-functions/v2/scheduler";
import * as admin from "firebase-admin";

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

export const dailyBillReminder = onSchedule("every day 09:00", async () => {
  const tomorrow = new Date();
  tomorrow.setDate(tomorrow.getDate() + 1);
  const tomorrowStr = tomorrow.toISOString().split("T")[0];

  const usersSnap = await admin.firestore().collection("users").get();

  for (const userDoc of usersSnap.docs) {
    const userData = userDoc.data();
    const token = userData.fcmToken as string | undefined;
    if (!token) continue;

    const settingsSnap = await admin.firestore()
      .collection("users").doc(userDoc.id)
      .collection("settings").doc("notifications").get();
    const billReminders = settingsSnap.data()?.billReminders ?? true;
    const pushEnabled = settingsSnap.data()?.pushEnabled ?? true;
    if (!billReminders || !pushEnabled) continue;

    const billsSnap = await admin.firestore()
      .collection("users").doc(userDoc.id)
      .collection("bills").where("isPaid", "==", false).get();

    for (const billDoc of billsSnap.docs) {
      const bill = billDoc.data();
      const dueDate = bill.dueDate as string | undefined;
      if (!dueDate) continue;
      const dueDateStr = new Date(dueDate).toISOString().split("T")[0];
      if (dueDateStr !== tomorrowStr) continue;

      await admin.messaging().send({
        token,
        notification: {
          title: "Bill Due Tomorrow 📅",
          body: `${bill.name} (PHP ${bill.amount}) is due tomorrow. Don't forget to pay!`,
        },
      });

      await admin.firestore()
        .collection("users").doc(userDoc.id)
        .collection("notifications").add({
          title: "Bill Due Tomorrow 📅",
          body: `${bill.name} (PHP ${bill.amount}) is due tomorrow. Don't forget to pay!`,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          isRead: false,
        });

      console.log(`Bill reminder sent to ${userDoc.id} for ${bill.name}`);
    }
  }
});

export const onEnvelopeUpdated = onDocumentUpdated(
  "users/{userId}/envelopes/{envelopeId}",
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after) return;

    const budget = (after.budgetAmount as number) ?? 0;
    const remaining = (after.remainingAmount as number) ?? 0;
    if (budget <= 0) return;

    const pct = remaining / budget;
    const prevPct = ((before.remainingAmount as number) ?? 0) / budget;
    if (pct >= 0.1 || prevPct < 0.1) return;

    const userId = event.params.userId;
    const userData = (await admin.firestore().collection("users").doc(userId).get()).data();
    const token = userData?.fcmToken as string | undefined;
    if (!token) return;

    const settingsSnap = await admin.firestore()
      .collection("users").doc(userId)
      .collection("settings").doc("notifications").get();
    const overspendingAlerts = settingsSnap.data()?.overspendingAlerts ?? true;
    const pushEnabled = settingsSnap.data()?.pushEnabled ?? true;
    if (!overspendingAlerts || !pushEnabled) return;

    await admin.messaging().send({
      token,
      notification: {
        title: "Envelope Almost Empty ⚠️",
        body: `Your "${after.name}" envelope is almost empty — only PHP ${remaining.toFixed(0)} left.`,
      },
    });

    await admin.firestore()
      .collection("users").doc(userId)
      .collection("notifications").add({
        title: "Envelope Almost Empty ⚠️",
        body: `Your "${after.name}" envelope is almost empty — only PHP ${remaining.toFixed(0)} left.`,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        isRead: false,
      });

    console.log(`Overspending alert sent to ${userId} for ${after.name}`);
  }
);
