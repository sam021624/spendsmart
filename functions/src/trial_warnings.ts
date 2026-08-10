import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions/v2";
import * as admin from "firebase-admin";
import axios from "axios";

const DAY_IN_MILLISECONDS = 24 * 60 * 60 * 1000;
const TIME_ZONE = "Asia/Manila";
const SENDER = { name: "SpendSmart", email: "sambraca8@gmail.com" };

interface TrialWarningConfig {
  isActive: boolean;
  emailTriggerDays: number[];
  emailSubject: string;
  emailBody: string;
}

function parseDays(value: unknown): number[] {
  const values = Array.isArray(value)
    ? value
    : typeof value === "string"
      ? value.split(",")
      : [];
  return [...new Set(values
    .map((value) => Number.parseInt(String(value).trim(), 10))
    .filter((day) => Number.isInteger(day) && day > 0))]
    .sort((first, second) => second - first);
}

function warningConfig(data: FirebaseFirestore.DocumentData): TrialWarningConfig {
  return {
    isActive: data.isActive === true,
    emailTriggerDays: parseDays(data.emailTriggerDays),
    emailSubject: typeof data.emailSubject === "string" ? data.emailSubject.trim() : "",
    emailBody: typeof data.emailBody === "string" ? data.emailBody.trim() : "",
  };
}

function escapeHtml(value: string): string {
  return value.replace(/[&<>'"]/g, (character) => ({
    "&": "&amp;", "<": "&lt;", ">": "&gt;", "'": "&#39;", '"': "&quot;",
  }[character] ?? character));
}

function renderTemplate(template: string, username: string, daysLeft: number): string {
  return template
    .replaceAll("{{username}}", username)
    .replaceAll("{{daysLeft}}", String(daysLeft));
}

async function claimReminder(
  db: admin.firestore.Firestore,
  reminderRef: FirebaseFirestore.DocumentReference,
  trialExpiry: admin.firestore.Timestamp,
  daysLeft: number,
): Promise<boolean> {
  return db.runTransaction(async (transaction) => {
    const existing = await transaction.get(reminderRef);
    const existingData = existing.data();
    if (existing.exists && existingData?.status !== "failed") return false;

    const attempts = typeof existingData?.attempts === "number"
      ? existingData.attempts + 1
      : 1;
    transaction.set(reminderRef, {
      status: "sending",
      attempts,
      trialExpiry,
      daysLeft,
      claimedAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
    return true;
  });
}

async function sendReminderEmail(
  config: TrialWarningConfig,
  email: string,
  username: string,
  daysLeft: number,
): Promise<void> {
  const apiKey = process.env.BREVO_API_KEY;
  if (!apiKey) throw new Error("BREVO_API_KEY is not configured.");

  const subject = renderTemplate(config.emailSubject, username, daysLeft);
  const body = escapeHtml(renderTemplate(config.emailBody, username, daysLeft))
    .replace(/\n/g, "<br>");
  await axios.post(
    "https://api.brevo.com/v3/smtp/email",
    {
      sender: SENDER,
      to: [{ email }],
      subject,
      htmlContent: `<div style="font-family: sans-serif; max-width: 560px; margin: 0 auto; color: #1a1a1a; line-height: 1.5;">${body}</div>`,
    },
    {
      headers: { "api-key": apiKey, "Content-Type": "application/json" },
    },
  );
}

/**
 * Sends configurable trial-expiry emails at the day offsets in
 * config/trial_warnings.emailTriggerDays. A per-user marker makes each
 * trial-expiry/day pair idempotent, including Cloud Scheduler retries.
 */
export const sendTrialExpiryWarnings = onSchedule(
  {
    schedule: "0 9 * * *",
    timeZone: TIME_ZONE,
    retryCount: 3,
    secrets: ["BREVO_API_KEY"],
  },
  async () => {
    const db = admin.firestore();
    const configSnapshot = await db.collection("config").doc("trial_warnings").get();
    if (!configSnapshot.exists) {
      logger.info("Trial warning configuration does not exist.");
      return;
    }

    const config = warningConfig(configSnapshot.data() ?? {});
    if (!config.isActive ||
        config.emailTriggerDays.length === 0 ||
        !config.emailSubject ||
        !config.emailBody) {
      logger.info("Trial warning emails are disabled or incomplete.");
      return;
    }

    const now = admin.firestore.Timestamp.now();
    const maximumDays = config.emailTriggerDays[0];
    const latestExpiry = admin.firestore.Timestamp.fromMillis(
      now.toMillis() + (maximumDays + 1) * DAY_IN_MILLISECONDS,
    );
    const users = await db
      .collection("users")
      .where("trialExpiry", ">", now)
      .where("trialExpiry", "<=", latestExpiry)
      .get();

    let sent = 0;
    let failures = 0;
    for (const user of users.docs) {
      const userData = user.data();
      if (userData.accountType === "premium" ||
          !(userData.trialExpiry instanceof admin.firestore.Timestamp) ||
          typeof userData.email !== "string" ||
          userData.email.trim() === "") {
        continue;
      }

      const trialExpiry = userData.trialExpiry;
      const daysLeft = Math.ceil(
        (trialExpiry.toMillis() - now.toMillis()) / DAY_IN_MILLISECONDS,
      );
      if (!config.emailTriggerDays.includes(daysLeft)) continue;

      const reminderRef = user.ref
        .collection("trialWarningEmails")
        .doc(`${trialExpiry.toMillis()}-${daysLeft}`);
      if (!await claimReminder(db, reminderRef, trialExpiry, daysLeft)) continue;

      try {
        await sendReminderEmail(
          config,
          userData.email.trim(),
          typeof userData.username === "string" && userData.username.trim()
              ? userData.username.trim()
              : "there",
          daysLeft,
        );
        await reminderRef.update({
          status: "sent",
          sentAt: admin.firestore.FieldValue.serverTimestamp(),
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        sent++;
      } catch (error) {
        failures++;
        const detail = error instanceof Error ? error.message : String(error);
        await reminderRef.update({
          status: "failed",
          lastError: detail,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        logger.error(`Failed trial warning for ${user.id}: ${detail}`);
      }
    }

    logger.info(`Sent ${sent} trial-expiry warning email(s).`);
    if (failures > 0) {
      throw new Error(`${failures} trial-expiry warning email(s) failed.`);
    }
  },
);
