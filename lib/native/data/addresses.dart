import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

/// A delivery address, as the API sends it.
class Address {
  const Address({
    this.id,
    required this.label,
    required this.name,
    required this.mobile,
    required this.line,
    this.area = '',
    required this.city,
    required this.pincode,
    this.state = '',
    this.isDefault = false,
  });

  final int? id;
  final String label; // home | work | other
  final String name;
  final String mobile;
  final String line;
  final String area;
  final String city;
  final String state;
  final String pincode;
  final bool isDefault;

  factory Address.fromJson(Map<String, dynamic> j) => Address(
        id: j['id'] as int?,
        label: '${j['label'] ?? 'other'}',
        name: '${j['name'] ?? ''}',
        mobile: '${j['mobile'] ?? ''}'.replaceAll(RegExp(r'^\+91'), ''),
        line: '${j['addressLine'] ?? ''}',
        area: '${j['area'] ?? ''}',
        city: '${j['city'] ?? ''}',
        state: '${j['state'] ?? ''}',
        pincode: '${j['pincode'] ?? ''}',
        isDefault: j['isDefault'] == true,
      );

  Map<String, Object?> toJson() => {
        'label': label,
        'name': name,
        'mobile': mobile,
        'addressLine': line,
        'area': area,
        'city': city,
        if (state.isNotEmpty) 'state': state,
        'pincode': pincode,
      };

  String get firstName => name.split(' ').first;

  /// "Home", "Work", or "Rajesh’s place".
  String get title => switch (label) {
        'home' => 'Home',
        'work' => 'Work',
        _ => name.isEmpty ? 'Other' : '$firstName’s place',
      };

  String get icon => switch (label) { 'home' => 'k229ee2', 'work' => 'k5bef67', _ => 'kc407cb' };

  String get cityLine => [city, pincode].where((e) => e.isNotEmpty).join(' ');

  String get contact {
    final m = mobile.length == 10 ? '${mobile.substring(0, 5)} ${mobile.substring(5)}' : mobile;
    return [firstName, m].where((e) => e.isNotEmpty).join(' · ');
  }
}

final addressesProvider = FutureProvider.autoDispose<List<Address>>((ref) async {
  ref.watch(signedInProvider);
  final rows = await ref.watch(apiClientProvider).getItems('/addresses');
  return [for (final r in rows) Address.fromJson(r)];
});

/// Saves (creates or updates) an address and refreshes the list.
Future<void> saveAddress(WidgetRef ref, Address a) async {
  final api = ref.read(apiClientProvider);
  if (a.id == null) {
    await api.send('POST', '/addresses', body: a.toJson());
  } else {
    await api.send('PATCH', '/addresses/${a.id}', body: a.toJson());
  }
  ref.invalidate(addressesProvider);
}

Future<void> deleteAddress(WidgetRef ref, Address a) async {
  await ref.read(apiClientProvider).send('DELETE', '/addresses/${a.id}');
  ref.invalidate(addressesProvider);
}

Future<void> makeDefaultAddress(WidgetRef ref, Address a) async {
  await ref.read(apiClientProvider).send('POST', '/addresses/${a.id}/default');
  ref.invalidate(addressesProvider);
}
