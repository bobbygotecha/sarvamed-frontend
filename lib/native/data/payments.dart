import '../../core/api/api_client.dart';
import '../../core/data/api_exception.dart';
import '../../core/device/checkout.dart';
import 'format.dart';

/// Payment statuses that mean the money arrived, and ones that mean it won't.
bool isPaidStatus(Object? s) => const {'paid', 'succeeded', 'captured'}.contains('$s');
bool isFailedStatus(Object? s) => const {'failed', 'expired', 'cancelled'}.contains('$s');

/// Money in paise (an int) or rupees (a "155.50" string), as paise.
int? paiseOf(Object? amount, {Object? rupeesValue}) {
  if (amount is num) return amount.round();
  final r = double.tryParse('${rupeesValue ?? amount ?? ''}');
  return r == null ? null : (r * 100).round();
}

/// "₹155.50" for 15550 paise.
String paiseText(int paise) => rupees((paise / 100).toStringAsFixed(2));

/// A payment as `POST /payments` and `GET /payments/{id}` describe it.
/// `amount` is in paise; older servers sent rupees there and
/// `checkout.{gateway,gatewayOrderId,keyId}` instead of the top-level names.
class PaymentInfo {
  const PaymentInfo({
    required this.id,
    required this.provider,
    required this.status,
    this.amountPaise,
    this.currency = 'INR',
    this.gatewayOrderId,
    this.keyId,
    this.upiIntent,
    this.failureReason,
  });

  final String id;
  final String provider; // razorpay | fake
  final String status;
  final int? amountPaise;
  final String currency;
  final String? gatewayOrderId;
  final String? keyId;
  final String? upiIntent;
  final String? failureReason;

  factory PaymentInfo.fromJson(Map<String, dynamic> j) {
    final c = j['checkout'] is Map ? Map<String, dynamic>.from(j['checkout'] as Map) : const <String, dynamic>{};
    String? s(Object? v) => v == null || '$v'.isEmpty ? null : '$v';
    return PaymentInfo(
      id: '${j['paymentId'] ?? j['id'] ?? ''}',
      provider: s(j['provider']) ?? s(c['gateway']) ?? 'fake',
      status: '${j['status'] ?? 'created'}',
      amountPaise: paiseOf(j['amount'], rupeesValue: j['amountRupees']),
      currency: s(j['currency']) ?? 'INR',
      gatewayOrderId: s(j['razorpayOrderId']) ?? s(c['razorpayOrderId']) ?? s(c['gatewayOrderId']),
      keyId: s(j['keyId']) ?? s(c['keyId']) ?? s(c['key']),
      upiIntent: s(c['upiIntentUrl']) ?? s(c['upiIntent']),
      failureReason: s(j['failureReason']),
    );
  }

  bool get paid => isPaidStatus(status);
  bool get failed => isFailedStatus(status);

  /// Razorpay with everything its window needs.
  bool get razorpay => provider == 'razorpay' && keyId != null && gatewayOrderId != null;
}

enum PayOutcome { paid, failed, cancelled, pending }

class PayResult {
  const PayResult(this.outcome, {this.payment, this.reason});
  final PayOutcome outcome;
  final PaymentInfo? payment;
  final String? reason;
}

/// Pays an approved online order:
///
/// 1. `POST /payments {orderId, method: "online"}`.
/// 2. Razorpay: opens the payment window, then sends what it returned to
///    `POST /payments/{id}/verify`. A "failed" verify is checked once more
///    with `GET /payments/{id}`, since the gateway's webhook may already have
///    marked it paid.
/// 3. The test gateway ("fake"): `verify` with no body confirms it outside
///    production; anywhere else (409 `payment_test_mode`) the app waits for
///    the server as before ([PayOutcome.pending]: poll `GET /payments/{id}`).
Future<PayResult> payOnline(ApiClient api, PaymentCheckout checkout, String orderId,
    {String description = '', String? contact, String? email, void Function(PaymentInfo p)? started}) async {
  final PaymentInfo p;
  try {
    p = PaymentInfo.fromJson(
        Map<String, dynamic>.from(await api.send('POST', '/payments', body: {'orderId': orderId, 'method': 'online'}) as Map));
  } on ApiException catch (e) {
    if (e.code == 'already_paid') return const PayResult(PayOutcome.paid);
    rethrow;
  }
  started?.call(p);
  if (p.paid) return PayResult(PayOutcome.paid, payment: p);
  if (p.failed) return PayResult(PayOutcome.failed, payment: p, reason: p.failureReason);

  if (p.razorpay) {
    final r = await checkout.open(CheckoutRequest(
      keyId: p.keyId!,
      gatewayOrderId: p.gatewayOrderId!,
      amountPaise: p.amountPaise ?? 0,
      currency: p.currency,
      description: description,
      contact: contact,
      email: email,
    ));
    switch (r) {
      case CheckoutPaid(:final paymentId, :final orderId, :final signature):
        try {
          final v = await api.send('POST', '/payments/${p.id}/verify', body: {
            'razorpayPaymentId': paymentId,
            'razorpayOrderId': orderId,
            'razorpaySignature': signature,
          });
          if (v is Map && isPaidStatus(v['status'])) return PayResult(PayOutcome.paid, payment: p);
        } catch (_) {
          // Ask the server below.
        }
        return await _recheck(api, p);
      case CheckoutCancelled():
        return PayResult(PayOutcome.cancelled, payment: p);
      case CheckoutFailed(:final message):
        return PayResult(PayOutcome.failed, payment: p, reason: message);
      case CheckoutPending():
        return PayResult(PayOutcome.pending, payment: p);
    }
  }

  if (p.provider == 'fake') {
    try {
      final v = await api.send('POST', '/payments/${p.id}/verify', body: const <String, dynamic>{});
      if (v is Map && isPaidStatus(v['status'])) return PayResult(PayOutcome.paid, payment: p);
    } catch (_) {
      // Production refuses test payments (payment_test_mode): wait for the server.
    }
  }
  return PayResult(PayOutcome.pending, payment: p);
}

/// One more look at a payment the app couldn't confirm.
Future<PayResult> _recheck(ApiClient api, PaymentInfo p) async {
  try {
    final now = PaymentInfo.fromJson(await api.getMap('/payments/${p.id}'));
    if (now.paid) return PayResult(PayOutcome.paid, payment: now);
    return PayResult(PayOutcome.failed, payment: now, reason: now.failureReason);
  } catch (_) {
    return PayResult(PayOutcome.failed, payment: p);
  }
}

/// How the last online payment ended, for the failed screen.
PayOutcome? lastPayOutcome;
String? lastPayReason;
