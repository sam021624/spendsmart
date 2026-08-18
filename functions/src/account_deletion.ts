import { logger } from "firebase-functions/v2";
import { onSchedule } from "firebase-functions/v2/scheduler";
import * as admin from "firebase-admin";

const CLAIM_TIMEOUT_MILLISECONDS = 15 * 60 * 1000;

type DeletionClaim = {
  reference: FirebaseFirestore.DocumentReference;
  uid: string;
  claimId: string;
};

function isTimestamp(value: unknown): value is admin.firestore.Timestamp {
  return value instanceof admin.firestore.Timestamp;
}

function isDue(data: FirebaseFirestore.DocumentData, now: admin.firestore.Timestamp): boolean {
  return isTimestamp(data.scheduledDeletionDate) &&
    data.scheduledDeletionDate.toMillis() <= now.toMillis();
}

async function claimDueDeletion(
  db: admin.firestore.Firestore,
  reference: FirebaseFirestore.DocumentReference,
  now: admin.firestore.Timestamp,
): Promise<DeletionClaim | null> {
  const claimId = db.collection("_deletionClaims").doc().id;

  return db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(reference);
      if (!snapshot.exists || !isDue(snapshot.data() ?? {}, now)) return null;

      const claimedAt = snapshot.data()?.deletionClaimedAt;
      if (isTimestamp(claimedAt) &&
          claimedAt.toMillis() > now.toMillis() - CLAIM_TIMEOUT_MILLISECONDS) {
        return null;
      }

      transaction.update(reference, {
        deletionClaimId: claimId,
        deletionClaimedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      return { reference, uid: reference.id, claimId };
  });
}

async function isClaimStillActive(
  claim: DeletionClaim,
  now: admin.firestore.Timestamp,
): Promise<boolean> {
  const snapshot = await claim.reference.get();
  return snapshot.exists &&
    snapshot.data()?.deletionClaimId === claim.claimId &&
    isDue(snapshot.data() ?? {}, now);
}

async function releaseClaim(
  db: admin.firestore.Firestore,
  claim: DeletionClaim,
): Promise<void> {
  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(claim.reference);
    if (snapshot.exists && snapshot.data()?.deletionClaimId === claim.claimId) {
      transaction.update(claim.reference, {
        deletionClaimId: admin.firestore.FieldValue.delete(),
        deletionClaimedAt: admin.firestore.FieldValue.delete(),
      });
    }
  });
}

/**
 * Permanently removes due accounts. A transaction claims and immediately
 * re-checks each request so a grace-period login that clears
 * scheduledDeletionDate is never deleted by a stale scheduler query.
 */
export const processScheduledAccountDeletions = onSchedule(
  { schedule: "0 2 * * *", timeZone: "UTC", retryCount: 3 },
  async () => {
    const db = admin.firestore();
    const auth = admin.auth();
    const now = admin.firestore.Timestamp.now();
    const dueUsers = await db
      .collection("users")
      .where("scheduledDeletionDate", "<=", now)
      .get();

    let deleted = 0;
    let failures = 0;
    for (const userDocument of dueUsers.docs) {
      const claim = await claimDueDeletion(db, userDocument.ref, now);
      if (claim == null) continue;

      try {
        if (!await isClaimStillActive(claim, now)) {
          logger.info(`Skipping restored account ${claim.uid}.`);
          continue;
        }

        try {
          await auth.deleteUser(claim.uid);
        } catch (error) {
          const code = (error as { code?: string }).code;
          if (code !== "auth/user-not-found") throw error;
        }

        // recursiveDelete removes the profile document and every nested
        // collection, including wallet transactions and goal contributions.
        await db.recursiveDelete(claim.reference);
        deleted++;
        logger.info(`Permanently deleted account ${claim.uid}.`);
      } catch (error) {
        failures++;
        await releaseClaim(db, claim);
        logger.error(`Failed to delete account ${claim.uid}:`, error);
      }
    }

    logger.info(`Permanently deleted ${deleted} due account(s).`);
    if (failures > 0) {
      throw new Error(`${failures} account deletion(s) failed.`);
    }
  },
);
