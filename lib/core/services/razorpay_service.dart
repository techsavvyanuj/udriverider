import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:ride_on/core/services/config.dart';
import 'package:ride_on/core/services/http.dart';
import 'package:ride_on/core/utils/common_widget.dart';

class RazorpayService {
  late Razorpay _razorpay;
  final BuildContext context;
  final Function(PaymentSuccessResponse) onSuccess;
  final Function(PaymentFailureResponse) onError;

  RazorpayService({
    required this.context,
    required this.onSuccess,
    required this.onError,
  }) {
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    onSuccess(response);
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    onError(response);
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    // Handle external wallet if needed
  }

  Future<void> startPayment({
    required double amount,
    required String bookingId,
    required String name,
    required String email,
    required String contact,
    String currency = 'INR',
  }) async {
    try {
      // 1. Create order on backend
      final orderResponse = await httpPost(
        Config.razorpayOrder,
        {
          "amount": amount,
          "currency": currency,
          "booking_id": bookingId,
        },
        context: context,
      );

      if (orderResponse['order'] == null || orderResponse['order']['id'] == null) {
        showErrorToastMessage("Failed to create Razorpay order");
        return;
      }

      final String orderId = orderResponse['order']['id'];
      final String razorpayKey = orderResponse['key'] ?? Config.razorpayKey;

      // 2. Open Razorpay checkout
      var options = {
        'key': razorpayKey,
        'amount': (amount * 100).toInt(),
        'name': 'Ride On',
        'order_id': orderId,
        'description': 'Payment for Booking #$bookingId',
        'timeout': 300, // in seconds
        'prefill': {
          'contact': contact,
          'email': email,
        }
      };

      _razorpay.open(options);
    } catch (e) {
      debugPrint("Razorpay start error: $e");
      showErrorToastMessage("Payment initiation failed");
    }
  }

  Future<bool> verifyPayment({
    required String orderId,
    required String paymentId,
    required String signature,
    required String bookingId,
  }) async {
    try {
      final verifyResponse = await httpPost(
        Config.razorpayVerify,
        {
          "razorpay_order_id": orderId,
          "razorpay_payment_id": paymentId,
          "razorpay_signature": signature,
          "booking_id": bookingId,
        },
        context: context,
      );

      // The backend returns {message: "Payment verified successfully."} on success
      return verifyResponse['message'] != null && 
             verifyResponse['message'].toString().toLowerCase().contains('success');
    } catch (e) {
      debugPrint("Razorpay verify error: $e");
      return false;
    }
  }

  void dispose() {
    _razorpay.clear();
  }
}
