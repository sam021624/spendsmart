import { onCall, HttpsError } from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import { Resend } from "resend";

const OTP_EXPIRY_MINUTES = 10;

export const sendOtp = onCall(
  { secrets: ["RESEND_API_KEY"] },
  async (request) => {
    const email = request.data?.email as string;
    if (!email) throw new HttpsError("invalid-argument", "Email is required.");

    const code = Math.floor(100000 + Math.random() * 900000).toString();
    const expiresAt = Date.now() + OTP_EXPIRY_MINUTES * 60 * 1000;

    // Store OTP in Firestore (keyed by email, not uid — user doesn't exist yet)
    await admin.firestore().collection("otps").doc(email).set({
      code,
      expiresAt,
      verified: false,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    const resend = new Resend(process.env.RESEND_API_KEY);
    await resend.emails.send({
      from: "SpendSmart <onboarding@resend.dev>",
      to: email,
      subject: "Your SpendSmart verification code",
      html: `
        <div style="font-family: sans-serif; max-width: 480px; margin: 0 auto;">
          <h2 style="color: #1a1a1a;">Verify your email</h2>
          <p style="color: #555;">Use the code below to complete your SpendSmart sign up. It expires in ${OTP_EXPIRY_MINUTES} minutes.</p>
          <div style="background: #f4f4f4; border-radius: 12px; padding: 24px; text-align: center; margin: 24px 0;">
            <span style="font-size: 36px; font-weight: bold; letter-spacing: 8px; color: #1a1a1a;">${code}</span>
          </div>
          <p style="color: #999; font-size: 12px;">If you didn't request this, you can safely ignore this email.</p>
        </div>
      `,
    });

    return { success: true };
  }
);

export const verifyOtp = onCall(async (request) => {
  const email = request.data?.email as string;
  const code = request.data?.code as string;

  if (!email || !code) {
    throw new HttpsError("invalid-argument", "Email and code are required.");
  }

  const doc = await admin.firestore().collection("otps").doc(email).get();
  if (!doc.exists) {
    throw new HttpsError("not-found", "No OTP found for this email.");
  }

  const data = doc.data()!;

  if (data.verified) {
    throw new HttpsError("already-exists", "OTP already used.");
  }
  if (Date.now() > data.expiresAt) {
    throw new HttpsError("deadline-exceeded", "OTP has expired.");
  }
  if (data.code !== code) {
    throw new HttpsError("unauthenticated", "Invalid OTP.");
  }

  // Mark as verified
  await admin.firestore().collection("otps").doc(email).update({ verified: true });

  return { success: true };
});
