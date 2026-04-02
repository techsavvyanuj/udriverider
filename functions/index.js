const functions = require("firebase-functions");
const admin = require("firebase-admin");
const express = require('express');
const cors = require('cors');
const Razorpay = require('razorpay');
const crypto = require('crypto');

admin.initializeApp();

const app = express();
app.use(cors({ origin: true }));
app.use(express.json());

// Razorpay constants (should be configured via firebase-functions config)
// Use dummy values if not configured to avoid crash, but log warning
const key_id = (functions.config() && functions.config().razorpay) ? functions.config().razorpay.key_id : 'YOUR_KEY_ID';
const key_secret = (functions.config() && functions.config().razorpay) ? functions.config().razorpay.key_secret : 'YOUR_KEY_SECRET';
const webhook_secret = (functions.config() && functions.config().razorpay) ? functions.config().razorpay.webhook_secret : 'YOUR_WEBHOOK_SECRET';

const razorpay = new Razorpay({
  key_id: key_id,
  key_secret: key_secret,
});

app.post('/order', async (req, res) => {
  try {
    const { amount, currency, receipt, booking_id } = req.body;
    if (!amount || !currency) {
      return res.status(400).json({ error: "Amount and currency are required" });
    }
    const options = {
      amount: Math.round(amount * 100), // amount in the smallest currency unit
      currency: currency.toUpperCase(),
      receipt: receipt || (booking_id ? `booking_${booking_id}` : `receipt_${Date.now()}`),
      payment_capture: 1, // Automatically capture payment
      notes: {
        booking_id: booking_id || '',
      },
    };
    const order = await razorpay.orders.create(options);
    res.json(order);
  } catch (error) {
    console.error("Order creation error:", error);
    res.status(500).send(error);
  }
});

app.post('/verify', async (req, res) => {
  try {
    const { razorpay_order_id, razorpay_payment_id, razorpay_signature, booking_id } = req.body;
    if (!razorpay_order_id || !razorpay_payment_id || !razorpay_signature) {
      return res.status(400).json({ error: "Missing required verification fields" });
    }
    
    // Payment signature verification
    const hmac = crypto.createHmac('sha256', key_secret);
    hmac.update(razorpay_order_id + "|" + razorpay_payment_id);
    const generated_signature = hmac.digest('hex');

    if (generated_signature === razorpay_signature) {
      // Fetch full payment details (matching Laravel controller behavior)
      let paymentData = {};
      try {
        paymentData = await razorpay.payments.fetch(razorpay_payment_id);
      } catch (fetchError) {
        console.warn("Could not fetch full payment details:", fetchError);
      }

      // Update booking status in database (matching Laravel controller logic)
      if (booking_id) {
        try {
          await admin.database().ref('ride_requests').child(booking_id).update({
            paymentStatus: 'completed',
            transactionId: razorpay_payment_id,
            paymentMethod: 'razorpay',
            responseData: JSON.stringify(paymentData),
            updatedAt: admin.database.ServerValue.TIMESTAMP
          });
        } catch (dbError) {
          console.error("Database update error:", dbError);
        }
      }
      res.json({ status: 'success', message: 'Payment verified successfully', payment: paymentData });
    } else {
      res.status(400).json({ status: 'failure', message: 'Invalid signature' });
    }
  } catch (error) {
    console.error("Verification error:", error);
    res.status(500).send(error);
  }
});

app.post('/webhook', async (req, res) => {
  try {
    const signature = req.headers['x-razorpay-signature'];
    if (!signature) {
      return res.status(400).send('Missing signature');
    }

    // Use Razorpay SDK utility for webhook verification
    const isValid = Razorpay.validateWebhookSignature(
      JSON.stringify(req.body),
      signature,
      webhook_secret
    );

    if (isValid) {
      const event = req.body.event;
      const payload = req.body.payload;
      const booking_id = payload?.payment?.entity?.notes?.booking_id || payload?.order?.entity?.notes?.booking_id;
      
      console.log(`Webhook received: ${event} for booking: ${booking_id}`);

      if ((event === 'payment.captured' || event === 'payment.authorized') && booking_id) {
        await admin.database().ref('ride_requests').child(booking_id).update({
          paymentStatus: 'completed',
          gateway_name: 'razorpay',
          webhook_verified: true,
          updatedAt: admin.database.ServerValue.TIMESTAMP
        });
      }

      res.status(200).send('Webhook processed');
    } else {
      res.status(400).send('Invalid webhook signature');
    }
  } catch (error) {
    console.error("Webhook error:", error);
    res.status(500).send(error);
  }
});

exports.razorpay = functions.https.onRequest(app);


exports.getNearbyDrivers = functions.https.onCall(async (data, context) => {
  const { lat, lng, radiusKm } = data;

  if (typeof lat !== "number" || typeof lng !== "number" || typeof radiusKm !== "number") {
    throw new functions.https.HttpsError("invalid-argument", "lat, lng, and radiusKm must be numbers");
  }

  try {
    const driversRef = admin.firestore()
      .collection("drivers")
      .where("is_available", "==", true)
      .where("approvedStatus", "==", "pending")
      .where("driverStatus", "==", "inactive");

    const snapshot = await driversRef.get();

    const toRadians = (deg) => (deg * Math.PI) / 180;
    const EARTH_RADIUS_KM = 6371;

    const calculateDistance = (lat1, lng1, lat2, lng2) => {
      const dLat = toRadians(lat2 - lat1);
      const dLng = toRadians(lng2 - lng1);
      const a = Math.sin(dLat / 2) ** 2 +
                Math.cos(toRadians(lat1)) *
                Math.cos(toRadians(lat2)) *
                Math.sin(dLng / 2) ** 2;
      return EARTH_RADIUS_KM * (2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a)));
    };

    const nearbyDrivers = [];

    snapshot.forEach((doc) => {
      const data = doc.data();
      const geo = data.location?.geopoint;

      if (geo?.latitude && geo?.longitude) {
        const distance = calculateDistance(lat, lng, geo.latitude, geo.longitude);
        if (distance <= radiusKm) {
          nearbyDrivers.push({ id: doc.id, ...data, distance });
        }
      }
    });

    nearbyDrivers.sort((a, b) => a.distance - b.distance);

    return nearbyDrivers;
  } catch (error) {
    console.error("Error fetching nearby drivers:", error);
    throw new functions.https.HttpsError("internal", "Unable to fetch nearby drivers.");
  }
});
