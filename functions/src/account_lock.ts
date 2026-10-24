import { onCall, HttpsError } from "firebase-functions/v2/https";
import * as admin from "firebase-admin";

/**
 * Locks a user account after too many failed login attempts.
 * This function does NOT require authentication since the user
 * has failed to log in and has no auth session.
 *
 * Accepts: { email: string }
 * Updates the user document's accountStatus to 'locked'.
 */
export const lockAccount = onCall(
  { timeoutSeconds: 10 },
  async (request) => {
    const email = request.data?.email as string;

    if (!email || !email.includes("@")) {
      throw new HttpsError("invalid-argument", "Valid email is required.");
    }

    try {
      // Find user by email
      const usersQuery = await admin.firestore()
        .collection("users")
        .where("email", "==", email)
        .limit(1)
        .get();

      if (usersQuery.empty) {
        // Don't reveal whether the email exists
        return { success: true };
      }

      const userDoc = usersQuery.docs[0];
      await userDoc.ref.update({
        accountStatus: "locked",
        lockedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      console.log(`[lockAccount] Locked account for email=${email}`);
      return { success: true };
    } catch (error: any) {
      console.error("[lockAccount] Error:", error.message);
      throw new HttpsError("internal", "Failed to lock account.");
    }
  }
);

/**
 * Checks if an account is locked by email.
 * Does NOT require authentication.
 *
 * Accepts: { email: string }
 * Returns: { isLocked: boolean }
 */
export const checkAccountStatus = onCall(
  { timeoutSeconds: 10 },
  async (request) => {
    const email = request.data?.email as string;

    if (!email || !email.includes("@")) {
      throw new HttpsError("invalid-argument", "Valid email is required.");
    }

    try {
      const usersQuery = await admin.firestore()
        .collection("users")
        .where("email", "==", email)
        .limit(1)
        .get();

      if (usersQuery.empty) {
        // Don't reveal whether email exists — return not locked
        return { isLocked: false };
      }

      const userData = usersQuery.docs[0].data();
      const isLocked = userData.accountStatus === "locked";

      return { isLocked };
    } catch (error: any) {
      console.error("[checkAccountStatus] Error:", error.message);
      // On error, allow login attempt
      return { isLocked: false };
    }
  }
);

/**
 * Unlocks a user account (reactivates it).
 * Called after successful login or password reset.
 * Requires authentication.
 */
export const unlockAccount = onCall(
  { timeoutSeconds: 10 },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Login required.");
    }

    const uid = request.auth.uid;

    try {
      await admin.firestore().collection("users").doc(uid).update({
        accountStatus: "active",
        lockedAt: admin.firestore.FieldValue.delete(),
      });

      console.log(`[unlockAccount] Unlocked account for uid=${uid}`);
      return { success: true };
    } catch (error: any) {
      console.error("[unlockAccount] Error:", error.message);
      throw new HttpsError("internal", "Failed to unlock account.");
    }
  }
);

/**
 * Unlocks a user account by email (for forgot password flow).
 * Does NOT require authentication since the user hasn't logged in yet.
 *
 * Accepts: { email: string }
 */
export const unlockAccountByEmail = onCall(
  { timeoutSeconds: 10 },
  async (request) => {
    const email = request.data?.email as string;

    if (!email || !email.includes("@")) {
      throw new HttpsError("invalid-argument", "Valid email is required.");
    }

    try {
      const usersQuery = await admin.firestore()
        .collection("users")
        .where("email", "==", email)
        .limit(1)
        .get();

      if (usersQuery.empty) {
        return { success: true };
      }

      const userDoc = usersQuery.docs[0];
      await userDoc.ref.update({
        accountStatus: "active",
        lockedAt: admin.firestore.FieldValue.delete(),
      });

      console.log(`[unlockAccountByEmail] Unlocked account for email=${email}`);
      return { success: true };
    } catch (error: any) {
      console.error("[unlockAccountByEmail] Error:", error.message);
      throw new HttpsError("internal", "Failed to unlock account.");
    }
  }
);
