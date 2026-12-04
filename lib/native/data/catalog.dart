import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

/// A medicine as the search and detail screens show it (`MedicineSummary`
/// in the contract).
class Med {
  const Med(this.name, this.brand, this.maker, this.pack, this.price, {this.id = 0, this.rx = true, this.mrp, this.salt = ''});
  final int id;
  final String name;
  final String brand;
  final String maker;
  final String pack;
  final int price;
  final bool rx;
  final int? mrp;
  final String salt;

  factory Med.fromJson(Map<String, dynamic> j) {
    int rupees(Object? v) => double.tryParse('${v ?? 0}')?.round() ?? 0;
    final price = rupees(j['price']);
    final mrp = rupees(j['mrp']);
    return Med(
      '${j['name'] ?? ''}',
      '${j['brand'] ?? ''}',
      '${j['manufacturer'] ?? ''}',
      '${j['packSize'] ?? ''}',
      price,
      id: (j['id'] as num?)?.toInt() ?? 0,
      rx: j['rxRequired'] == true,
      mrp: mrp > price ? mrp : null,
      salt: '${j['saltComposition'] ?? ''}',
    );
  }
}

/// `GET /medicines?q=` for the search screen. Empty text means no search.
final medSearchProvider = FutureProvider.autoDispose.family<List<Med>, String>((ref, q) async {
  final text = q.trim();
  if (text.isEmpty) return const [];
  final rows = await ref.watch(apiClientProvider).getItems('/medicines', query: {'q': text, 'pageSize': 30});
  return [for (final r in rows) Med.fromJson(r)];
});

/// The medicine the detail screen shows; search sets it before opening.
final selectedMedProvider = StateProvider<int?>((_) => null);

/// A medicine's detail page (`MedicineDetail`): the summary plus its notes.
class MedDetail {
  const MedDetail(this.med, {this.inStock = true, this.uses = const [], this.howToUse, this.sideEffects = const [], this.warnings = const []});
  final Med med;
  final bool inStock;
  final List<String> uses;
  final String? howToUse;
  final List<String> sideEffects;
  final List<String> warnings;

  factory MedDetail.fromJson(Map<String, dynamic> j) {
    List<String> list(Object? v) => v is List ? [for (final e in v) '$e'] : (v is String && v.isNotEmpty ? [v] : const []);
    return MedDetail(
      Med.fromJson(j),
      inStock: j['inStock'] != false,
      uses: list(j['uses']),
      howToUse: j['howToUse'] as String?,
      sideEffects: list(j['sideEffects']),
      warnings: list(j['warnings']),
    );
  }
}

/// `GET /medicines/{id}` for the detail screen; null when none was picked.
final medDetailProvider = FutureProvider.autoDispose<MedDetail?>((ref) async {
  final id = ref.watch(selectedMedProvider);
  if (id == null || id == 0) return null;
  return MedDetail.fromJson(await ref.watch(apiClientProvider).getMap('/medicines/$id'));
});
