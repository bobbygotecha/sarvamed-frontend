import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

/// What the person did in the payment window.
sealed class CheckoutResult {
  const CheckoutResult();
}

/// Paid: what the gateway handed back, for `POST /payments/{id}/verify`.
class CheckoutPaid extends CheckoutResult {
  const CheckoutPaid({required this.paymentId, required this.orderId, required this.signature});
  final String paymentId;
  final String orderId;
  final String signature;
}

/// The gateway said no (a declined card, a network error).
class CheckoutFailed extends CheckoutResult {
  const CheckoutFailed([this.message]);
  final String? message;
}

/// The person closed the window without paying.
class CheckoutCancelled extends CheckoutResult {
  const CheckoutCancelled();
}

/// Handed to another app (an external wallet): the server learns the result
/// from the gateway, so the app asks the server.
class CheckoutPending extends CheckoutResult {
  const CheckoutPending();
}

/// What the payment window needs, from `POST /payments`.
class CheckoutRequest {
  const CheckoutRequest({
    required this.keyId,
    required this.gatewayOrderId,
    required this.amountPaise,
    this.currency = 'INR',
    this.description = '',
    this.contact,
    this.email,
  });
  final String keyId;
  final String gatewayOrderId;
  final int amountPaise;
  final String currency;
  final String description;
  final String? contact;
  final String? email;
}

/// Opens the gateway's payment window. [RazorpayCheckout] in the app;
/// tests use [FakeCheckout].
abstract interface class PaymentCheckout {
  Future<CheckoutResult> open(CheckoutRequest request);
}

/// Razorpay Checkout (`razorpay_flutter`): UPI, cards, net banking and
/// wallets in Razorpay's own window.
class RazorpayCheckout implements PaymentCheckout {
  @override
  Future<CheckoutResult> open(CheckoutRequest r) async {
    if (kIsWeb) return const CheckoutFailed();
    final rp = Razorpay();
    final done = Completer<CheckoutResult>();
    void finish(CheckoutResult x) {
      if (!done.isCompleted) done.complete(x);
    }

    // The responses are read loosely: the plugin's field types have changed
    // between versions (PaymentSuccessResponse, PaymentFailureResponse).
    rp.on(Razorpay.EVENT_PAYMENT_SUCCESS, (dynamic s) {
      final orderId = _text(s?.orderId);
      finish(CheckoutPaid(
          paymentId: _text(s?.paymentId), orderId: orderId.isEmpty ? r.gatewayOrderId : orderId, signature: _text(s?.signature)));
    });
    rp.on(Razorpay.EVENT_PAYMENT_ERROR, (dynamic f) {
      final message = _text(f?.message);
      final cancelled = f?.code == Razorpay.PAYMENT_CANCELLED || message.toLowerCase().contains('cancel');
      finish(cancelled ? const CheckoutCancelled() : CheckoutFailed(message.isEmpty ? null : message));
    });
    rp.on(Razorpay.EVENT_EXTERNAL_WALLET, (dynamic _) => finish(const CheckoutPending()));
    try {
      rp.open({
        'key': r.keyId,
        'order_id': r.gatewayOrderId,
        'amount': r.amountPaise,
        'currency': r.currency,
        'name': 'SarvaMed',
        if (r.description.isNotEmpty) 'description': r.description,
        'prefill': {
          if ((r.contact ?? '').isNotEmpty) 'contact': r.contact,
          if ((r.email ?? '').isNotEmpty) 'email': r.email,
        },
        'theme': {'color': '#${0x1F5BD8.toRadixString(16).toUpperCase()}'}, // kSapphire
        'retry': {'enabled': true, 'max_count': 2},
      });
    } catch (e) {
      debugPrint('Razorpay did not open: $e');
      finish(const CheckoutFailed());
    }
    try {
      return await done.future;
    } finally {
      try {
        rp.clear();
      } catch (_) {}
    }
  }
}

String _text(Object? v) => v == null ? '' : '$v';

/// For tests: answers every payment window with [result], and keeps what
/// it was asked to open.
class FakeCheckout implements PaymentCheckout {
  FakeCheckout([this.result = const CheckoutPaid(paymentId: 'pay_test', orderId: 'order_test', signature: 'sig_test')]);
  CheckoutResult result;
  final List<CheckoutRequest> opened = [];

  @override
  Future<CheckoutResult> open(CheckoutRequest request) async {
    opened.add(request);
    return result;
  }
}

final paymentCheckoutProvider = Provider<PaymentCheckout>((ref) => RazorpayCheckout());
