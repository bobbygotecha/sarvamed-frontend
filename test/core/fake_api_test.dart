import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/api/fake_api.dart';
import 'package:sarvamed/core/data/api_exception.dart';

void main() {
  test('profile and family follow the contract shape', () async {
    final api = FakeApi();
    final me = await api.getMap('/me');
    expect((me['personalDetails'] as Map)['name'], 'Ananya Sharma');
    final fam = await api.getList('/family-members');
    expect(fam.length, 3);
    expect((fam.first as Map).keys, containsAll(['id', 'name', 'relation', 'bloodGroup', 'isMinor']));
  });

  test('cart totals, coupon and order placement', () async {
    final api = FakeApi();
    await api.send('PUT', '/cart/items/1', body: {'qty': 2});
    await api.send('PUT', '/cart/items/2', body: {'qty': 1});
    var cart = await api.getMap('/cart');
    expect(cart['subtotal'], '322.00');
    await api.send('POST', '/cart/coupon', body: {'code': 'save10'});
    cart = await api.getMap('/cart');
    expect(cart['couponDiscount'], '32.00');
    final order = await api.send('POST', '/orders/from-cart', body: {}) as Map;
    expect(order['status'], 'paid');
    expect((await api.getMap('/cart'))['items'], isEmpty);
    expect(((await api.getMap('/orders'))['items'] as List).length, 5);
  });

  test('bad coupon uses the error shape', () async {
    final api = FakeApi();
    expect(api.send('POST', '/cart/coupon', body: {'code': 'NOPE'}), throwsA(isA<ApiException>()));
  });

  test('wallet top-up and dose actions change state', () async {
    final api = FakeApi();
    await api.send('POST', '/wallet/topup', body: {'amount': '500'});
    expect((await api.getMap('/wallet'))['balance'], '920.00');
    await api.send('POST', '/doses/3/taken');
    final doses = (await api.getMap('/doses'))['doses'] as List;
    expect((doses.last as Map)['status'], 'taken');
  });

  test('notifications read-all and default address', () async {
    final api = FakeApi();
    expect((await api.getMap('/notifications/unread-count'))['unread'], 3);
    await api.send('POST', '/notifications/read-all');
    expect((await api.getMap('/notifications/unread-count'))['unread'], 0);
    await api.send('POST', '/addresses/2/default');
    final a = await api.getList('/addresses');
    expect((a.first as Map)['id'], 2);
  });

  test('placing the cart creates an order that can be advanced', () async {
    final api = FakeApi();
    for (final e in {1: 2, 2: 3, 3: 2}.entries) {
      await api.send('PUT', '/cart/items/${e.key}', body: {'qty': e.value});
    }
    expect((await api.getMap('/cart'))['total'], '590.00');
    final o = await api.send('POST', '/orders/from-cart', body: {}) as Map;
    expect(o['amounts']['total'], '590.00');
    await api.send('POST', '/_sim/orders/${o['publicId']}/status', body: {'status': 'delivered'});
    expect((await api.getMap('/orders/${o['publicId']}'))['status'], 'delivered');
  });

  test('medications and the wallet switch feed Home and checkout', () async {
    final api = FakeApi();
    final meds = await api.getList('/family-members/2/medications');
    expect(meds.any((m) => (m as Map)['stockRemaining'] == 3), isTrue);

    // not using the wallet leaves the balance alone
    await api.send('PUT', '/cart/items/1', body: {'qty': 1});
    final before = await api.getMap('/wallet');
    await api.send('POST', '/orders/from-cart', body: {'paymentMethod': 'upi', 'useWallet': false});
    final after = await api.getMap('/wallet');
    expect(after['balance'], before['balance']);
  });
}
