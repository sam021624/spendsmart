import { onCall, onRequest, HttpsError } from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import axios from "axios";

admin.initializeApp();

export const createCheckout = onCall(
  {
    secrets: ["PAYMONGO_SK_KEY"],
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Login required.");
    }

    const plan = request.data?.plan as string;
    if (!["monthly", "annual"].includes(plan)) {
      throw new HttpsError("invalid-argument", "Invalid plan.");
    }

    const isAnnual = plan === "annual";
    const amount = isAnnual ? 99900 : 9900; // in centavos
    const planName = isAnnual
      ? "SpendSmart Premium (Annual)"
      : "SpendSmart Premium (Monthly)";

    const secretKey = process.env.PAYMONGO_SK_KEY;

    const authHeader = `Basic ${Buffer.from(secretKey + ":").toString("base64")}`;

    const userId = request.auth.uid;

    try {
      const response = await axios.post(
        "https://api.paymongo.com/v1/checkout_sessions",
        {
          data: {
            attributes: {
              send_email_receipt: true,
              show_description: true,
              line_items: [
                {
                  currency: "PHP",
                  amount: amount,
                  name: planName,
                  quantity: 1,
                },
              ],
              payment_method_types: ["card", "gcash", "paymaya"],
              metadata: { userId: userId, plan: plan },
            },
          },
        },
        {
          headers: {
            "Content-Type": "application/json",
            Authorization: authHeader,
          },
        },
      );

      return { checkoutUrl: response.data.data.attributes.checkout_url };
    } catch (error: any) {
      const detail = error?.response?.data ?? error?.message ?? String(error);
      console.error("PayMongo error:", JSON.stringify(detail));
      throw new HttpsError("internal", JSON.stringify(detail));
    }
  },
);

export const paymongoWebhook = onRequest(async (req, res) => {
  if (req.method !== "POST") {
    res.status(405).send("Method Not Allowed");
    return;
  }

  const event = req.body;
  console.log("Webhook received:", JSON.stringify(event));

  const eventType = event?.data?.attributes?.type;
  console.log("Event type:", eventType);

  if (eventType === "checkout_session.payment.paid") {
    const session = event.data.attributes.data;
    console.log("Session data:", JSON.stringify(session));

    const userId = session?.attributes?.metadata?.userId;
    const plan = session?.attributes?.metadata?.plan;
    console.log("userId:", userId, "plan:", plan);

    if (!userId) {
      res.status(400).send("Missing userId in metadata");
      return;
    }

    const expiry = new Date();
    if (plan === "annual") {
      expiry.setFullYear(expiry.getFullYear() + 1);
    } else {
      expiry.setDate(expiry.getDate() + 30);
    }

    await admin.firestore().collection("users").doc(userId).update({
      accountType: "premium",
      subscriptionExpiry: expiry,
    });

    console.log(`User ${userId} upgraded to premium until ${expiry}`);
  }

  res.status(200).send("OK");
});
