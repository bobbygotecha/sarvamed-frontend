import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

class WalletTx {
  const WalletTx(this.title, this.sub, this.amount, this.credit, this.reason, this.at);
  final String title;
  final String sub;
  final double amount;
  final bool credit;
  final String reason; // cashback | order | referral | refund | adjustment | topup
  final DateTime at;
}

class WalletView {
  const WalletView({required this.balance, required this.cash, required this.rewards, required this.txs});
  final double balance;
  final double cash;
  final double rewards;
  final List<WalletTx> txs;

  static const empty = WalletView(balance: 0, cash: 0, rewards: 0, txs: []);

  static final sample = WalletView(balance: 420, cash: 252, rewards: 168, txs: [
    WalletTx('Cashback on order', 'SM-48213', 48, true, 'cashback', DateTime(2026, 11, 22, 12)),
    WalletTx('Paid for order', 'SM-48213', 120, false, 'order', DateTime(2026, 11, 22, 11)),
    WalletTx('Referral reward', 'Rahul Mehta’s first order', 100, true, 'referral', DateTime(2026, 11, 18)),
    WalletTx('Refund', 'Pantocid 40 out of stock', 120, true, 'refund', DateTime(2026, 11, 14)),
    WalletTx('Referral reward', 'Sneha Iyer’s first order', 100, true, 'referral', DateTime(2026, 10, 20)),
    WalletTx('Paid for order', 'SM-47120', 128, false, 'order', DateTime(2026, 10, 9)),
    WalletTx('Added money', 'GPay · ananya@okhdfc', 200, true, 'adjustment', DateTime(2026, 10, 3)),
    WalletTx('Welcome bonus', 'For joining SarvaMed', 100, true, 'cashback', DateTime(2026, 10, 1)),
  ]);
}

double _d(Object? v) => double.tryParse('$v') ?? 0;

final walletProvider = FutureProvider.autoDispose<WalletView>((ref) async {
  try {
    final api = ref.read(apiClientProvider);
    final w = await api.getMap('/wallet');
    final data = await api.getMap('/wallet/transactions');
    final txs = List<Map<String, dynamic>>.from((data['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
    final list = [
      for (final t in txs)
        WalletTx(
          '${t['description']}',
          '${t['referenceId'] ?? ''}',
          _d(t['amount']),
          t['type'] == 'credit',
          '${t['reason']}',
          DateTime.tryParse('${t['createdAt']}')?.toLocal() ?? DateTime.now(),
        ),
    ]..sort((a, b) => b.at.compareTo(a.at));
    return WalletView(balance: _d(w['balance']), cash: _d(w['cash']), rewards: _d(w['rewards']), txs: list);
  } catch (_) {
    if (ref.read(sampleModeProvider)) return WalletView.sample;
    rethrow;
  }
});

/// `GET /referrals`: the invite code and what each side gets.
class ReferralView {
  const ReferralView({required this.code, required this.shareText, required this.forYou, required this.forThem, required this.earned, required this.referred, required this.pending});
  final String code;
  final String shareText;
  final int forYou;
  final int forThem;
  final int earned;
  final int referred;
  final int pending;

  static const sample = ReferralView(
    code: 'ANANYA100',
    shareText: 'I order my family’s medicines on SarvaMed. Use my code ANANYA100 and get ₹100 off your first order: https://sarvamed.app/i/ANANYA100',
    forYou: 100,
    forThem: 100,
    earned: 200,
    referred: 2,
    pending: 1,
  );

  factory ReferralView.fromJson(Map<String, dynamic> j) {
    final per = _d(j['rewardPerReferral']).round();
    final text = '${j['shareText'] ?? ''}';
    final url = '${j['shareUrl'] ?? ''}';
    return ReferralView(
      code: '${j['code'] ?? ''}',
      shareText: url.isEmpty || text.contains(url) ? text : '$text $url',
      forYou: j['rewardForYou'] == null ? per : _d(j['rewardForYou']).round(),
      forThem: j['rewardForThem'] == null ? per : _d(j['rewardForThem']).round(),
      earned: _d(j['earned']).round(),
      referred: (j['referredCount'] as num?)?.toInt() ?? 0,
      pending: (j['pendingCount'] as num?)?.toInt() ?? 0,
    );
  }
}

final referralProvider = FutureProvider.autoDispose<ReferralView>((ref) async {
  try {
    return ReferralView.fromJson(await ref.read(apiClientProvider).getMap('/referrals'));
  } catch (_) {
    if (ref.read(sampleModeProvider)) return ReferralView.sample;
    rethrow;
  }
});
