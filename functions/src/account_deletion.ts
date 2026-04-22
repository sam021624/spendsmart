import { onSchedule } from "firebase-functions/v2/scheduler";
import * as admin from "firebase-admin";

/**
 * Scheduled function that runs daily at 2 AM UTC to check for accounts
 * that have passed their scheduledDeletionDate and permanently delete them.
 *
 * Deploy with: firebase deploy --only functions:processScheduledAccountDeletions
 */
export const processScheduledAccountDeletions = onSchedule(
  { schedule: "0 2 * * *", timeZone: "UTC" },
  async () => {
    const db = admin.firestore();
    const auth = admin.auth();
    const now = admin.firestore.Timestamp.now();

    try {
      // Find all users with scheduledDeletionDate in the past
      const usersSnapshot = await db
        .collection("users")
        .where("scheduledDeletionDate", "<=", now)
        .get();

      if (usersSnapshot.empty) {
        console.log("No accounts scheduled for deletion.");
        return;
      }

      console.log(`Found ${usersSnapshot.size} account(s) to delete.`);

      const deletionPromises = usersSnapshot.docs.map(async (userDoc) => {
        const uid = userDoc.id;
        console.log(`Deleting account: ${uid}`);

        try {
          const subcollections = [
            "envelopes",
            "bills",
            "transactions",
            "goals",
            "chatHistory",
            "activityLog",
            "paymentHistory",
          ];

          for (const subcollection of subcollections) {
            const snapshot = await db
              .collection("users")
              .doc(uid)
              .collection(subcollection)
              .get();

            if (!snapshot.empty) {
              const batch = db.batch();
              snapshot.docs.forEach((doc) => batch.delete(doc.ref));
              await batch.commit();
            }
          }

          // Delete user document
          await userDoc.ref.delete();

          // Delete Firebase Auth account
          await auth.deleteUser(uid);

          console.log(`Successfully deleted account: ${uid}`);
        } catch (error) {
          console.error(`Failed to delete account ${uid}:`, error);
        }
      });

      await Promise.all(deletionPromises);
      console.log("Account deletion process completed.");
    } catch (error) {
      console.error("Error processing scheduled account deletions:", error);
    }
  }
);
