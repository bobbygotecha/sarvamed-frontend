import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/api/api_client.dart';
import 'package:sarvamed/core/data/api_exception.dart';
import 'package:sarvamed/core/device/checkout.dart';
import 'package:sarvamed/core/device/push.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/features/auth/auth_controller.dart';
import 'package:sarvamed/native/data/order.dart';
import 'package:sarvamed/native/data/payments.dart';

/// Answers each call from [routes] ("POST /payments" → a reply or a
/// function of the body) and keeps the calls.
class ScriptedApi extends ApiClient {
  ScriptedApi(this.routes);
  final Map<String, Object? Function(Object? body)> routes;
  final List<(String, Object?)> calls = [];

  @override
  Future<Object?> send(String method, String path, {Map<String, Object?>? query, Object? body}) async {
    final key = '$method $path';
    calls.add((key, body));
    final r = routes[key];
    if (r == null) throw ApiException('not_found', status: 404, message: key);
    final v = r(body);
    if (v is ApiException) throw v;
    return v;
  }
}

Map<String, dynamic> _razorpay([String status = 'created']) => {
      'paymentId': 'p1',
      'provider': 'razorpay',
      'status': status,
      'amount': 15550,
      'amountRupees': '155.50',
      'currency': 'INR',
      'razorpayOrderId': 'order_N5',
      'keyId': 'rzp_test_1',
    };

void main() {
  group('payment info', () {
    test('reads paise, Razorpay ids and the older checkout shape', () {
      final p = PaymentInfo.fromJson(_razorpay());
      expect(p.amountPaise, 15550);
      expect(p.razorpay, isTrue);
      expect(paiseText(p.amountPaise!), '₹155.50');
      final old = PaymentInfo.fromJson({
        'paymentId': 'p2',
        'status': 'succeeded',
        'amount': '140.00',
        'checkout': {'gateway': 'razorpay', 'gatewayOrderId': 'order_X', 'keyId': 'rzp_live_x'},
      });
      expect(old.amountPaise, 14000);
      expect(old.razorpay, isTrue);
      expect(old.paid, isTrue);
      expect(PaymentInfo.fromJson({'paymentId': 'p3', 'provider': 'fake', 'status': 'created'}).razorpay, isFalse);
    });

    test('an order reads its payment block and refund (paise), and the older refund', () {
      final o = OrderInfo.fromJson({
        'publicId': 'SM-1',
        'status': 'cancelled',
        'paymentMethod': 'online',
        'payment': {
          'status': 'paid',
          'method': 'online',
          'provider': 'razorpay',
          'amount': 15550,
          'refund': {'status': 'failed', 'amount': 15550},
        },
      });
      expect(o.paymentStatus, 'paid');
      expect(o.refundInfo!.failed, isTrue);
      expect(o.refundInfo!.amount, '₹155.50');
      final older = OrderInfo.fromJson({
        'publicId': 'SM-2',
        'status': 'cancelled',
        'refund': {'status': 'processed', 'amount': '90.00', 'to': 'wallet'},
      });
      expect(older.refundInfo!.done, isTrue);
      expect(older.refundInfo!.toWallet, isTrue);
      final failed = OrderInfo.fromJson({
        'publicId': 'SM-3',
        'status': 'approved',
        'paymentMethod': 'online',
        'payment': {'status': 'failed', 'method': 'online'},
      });
      expect(failed.paymentFailed, isTrue);
    });
  });

  group('pay online', () {
    test('Razorpay: opens Checkout with the server ids, verifies, paid', () async {
      final api = ScriptedApi({
        'POST /payments': (_) => _razorpay(),
        'POST /payments/p1/verify': (b) => {'paymentId': 'p1', 'status': 'paid'},
      });
      final checkout = FakeCheckout();
      final r = await payOnline(api, checkout, 'SM-1', contact: '9876543210');
      expect(r.outcome, PayOutcome.paid);
      expect(checkout.opened.single.keyId, 'rzp_test_1');
      expect(checkout.opened.single.gatewayOrderId, 'order_N5');
      expect(checkout.opened.single.amountPaise, 15550);
      expect(api.calls.first.$2, {'orderId': 'SM-1', 'method': 'online'});
      expect(api.calls[1].$2, {'razorpayPaymentId': 'pay_test', 'razorpayOrderId': 'order_test', 'razorpaySignature': 'sig_test'});
    });

    test('a failed verify is checked once more: the webhook may have marked it paid', () async {
      final api = ScriptedApi({
        'POST /payments': (_) => _razorpay(),
        'POST /payments/p1/verify': (_) => {'paymentId': 'p1', 'status': 'failed'},
        'GET /payments/p1': (_) => _razorpay('succeeded'),
      });
      expect((await payOnline(api, FakeCheckout(), 'SM-1')).outcome, PayOutcome.paid);
      final still = ScriptedApi({
        'POST /payments': (_) => _razorpay(),
        'POST /payments/p1/verify': (_) => {'paymentId': 'p1', 'status': 'failed'},
        'GET /payments/p1': (_) => _razorpay('failed'),
      });
      expect((await payOnline(still, FakeCheckout(), 'SM-1')).outcome, PayOutcome.failed);
    });

    test('closing the window is cancelled; a declined payment is failed', () async {
      final api = ScriptedApi({'POST /payments': (_) => _razorpay()});
      expect((await payOnline(api, FakeCheckout(const CheckoutCancelled()), 'SM-1')).outcome, PayOutcome.cancelled);
      final r = await payOnline(api, FakeCheckout(const CheckoutFailed('Card declined')), 'SM-1');
      expect(r.outcome, PayOutcome.failed);
      expect(r.reason, 'Card declined');
      expect(api.calls.where((c) => c.$1.contains('verify')), isEmpty);
    });

    test('the test gateway confirms with an empty verify; in production the app waits', () async {
      final fake = ScriptedApi({
        'POST /payments': (_) => {'paymentId': 'f1', 'provider': 'fake', 'status': 'created', 'amount': 100},
        'POST /payments/f1/verify': (b) => {'paymentId': 'f1', 'status': 'paid'},
      });
      final checkout = FakeCheckout();
      expect((await payOnline(fake, checkout, 'SM-1')).outcome, PayOutcome.paid);
      expect(checkout.opened, isEmpty);
      expect(fake.calls.last.$2, isEmpty);
      final prod = ScriptedApi({
        'POST /payments': (_) => {'paymentId': 'f1', 'provider': 'fake', 'status': 'created'},
        'POST /payments/f1/verify': (_) => const ApiException('payment_test_mode', status: 409),
      });
      final r = await payOnline(prod, checkout, 'SM-1');
      expect(r.outcome, PayOutcome.pending);
      expect(r.payment!.id, 'f1');
    });

    test('an order that is already paid needs nothing more', () async {
      final api = ScriptedApi({'POST /payments': (_) => const ApiException('already_paid', status: 409)});
      expect((await payOnline(api, FakeCheckout(), 'SM-1')).outcome, PayOutcome.paid);
    });
  });

  group('push', () {
    test('a tap carries the link, or makes one from the order', () {
      expect(PushTap.fromData({'link': 'sarvamed://orders/SM-1', 'type': 'track_order'})!.link, 'sarvamed://orders/SM-1');
      final t = PushTap.fromData({'orderId': 'SM-2'})!;
      expect(t.link, 'sarvamed://orders/SM-2');
      expect(PushTap.fromData({'title': 'Hello'}), isNull);
    });

    test('registers after sign-in and unregisters on sign-out (live, push on)', () async {
      final api = ScriptedApi({
        'POST /devices': (_) => null,
        'DELETE /devices/dev-1': (_) => null,
      });
      final push = _OnPush();
      final c = ProviderContainer(overrides: [
        sampleDataProvider.overrideWith((ref) => false),
        apiClientProvider.overrideWithValue(api),
        deviceIdProvider.overrideWithValue('dev-1'),
        customerPushProvider.overrideWithValue(push),
      ]);
      addTearDown(c.dispose);
      await registerPushDevice(c.read);
      expect(api.calls.single.$1, 'POST /devices');
      expect((api.calls.single.$2 as Map)['pushToken'], 'tok-1');
      expect(c.read(pushTokenProvider), 'tok-1');
      await unregisterPushDevice(c.read);
      expect(api.calls.last.$1, 'DELETE /devices/dev-1');
      expect(push.deleted, isTrue);
      expect(c.read(pushTokenProvider), isNull);
    });

    test('push off (the default) sends nothing', () async {
      final api = ScriptedApi({});
      final c = ProviderContainer(overrides: [
        sampleDataProvider.overrideWith((ref) => false),
        apiClientProvider.overrideWithValue(api),
        deviceIdProvider.overrideWithValue('dev-1'),
      ]);
      addTearDown(c.dispose);
      await registerPushDevice(c.read);
      await unregisterPushDevice(c.read);
      expect(api.calls, isEmpty);
    });
  });
}

class _OnPush implements CustomerPush {
  bool deleted = false;

  @override
  bool get enabled => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<String?> token() async => 'tok-1';

  @override
  Future<void> deleteToken() async => deleted = true;

  @override
  Stream<String> get tokenRefreshed => const Stream<String>.empty();

  @override
  Stream<PushTap> get opened => const Stream<PushTap>.empty();
}
