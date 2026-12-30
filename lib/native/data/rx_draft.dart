import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/device/media.dart';
import '../../core/device/upload.dart';
import '../../core/providers.dart';
import '../../features/auth/auth_controller.dart';
import '../kit/kit.dart';
import 'rx_read.dart';
import 'session.dart';

/// The prescription being put together: the pages picked so far.
class RxDraft extends Notifier<List<PickedPage>> {
  static const maxPages = 3;

  @override
  List<PickedPage> build() => const [];

  void add(List<PickedPage> pages) => state = [...state, ...pages].take(maxPages).toList();
  void removeAt(int i) => state = [...state]..removeAt(i);
  void clear() => state = const [];
}

final rxDraftProvider = NotifierProvider<RxDraft, List<PickedPage>>(RxDraft.new);

/// Opens the camera, photo library or Files and adds what was picked.
/// Returns whether anything was added. Explains, rather than fails, when
/// the phone refuses (camera blocked, no permission).
Future<bool> addPages(BuildContext context, WidgetRef ref, PageSource source) async {
  final have = ref.read(rxDraftProvider).length;
  try {
    final picked = await pickPages(source, max: RxDraft.maxPages - have);
    if (picked.isEmpty) return false;
    ref.read(rxDraftProvider.notifier).add(picked);
    return true;
  } catch (_) {
    if (context.mounted) {
      toast(context, source == PageSource.camera ? 'Allow camera access in Settings to scan prescriptions' : 'Couldn’t open that file');
    }
    return false;
  }
}

/// Asks where the next page comes from.
Future<PageSource?> askPageSource(BuildContext context) async {
  final v = await pickOne(context, 'Add a page', const ['Take a photo', 'Choose from photos', 'Choose a PDF']);
  return switch (v) {
    'Take a photo' => PageSource.camera,
    'Choose from photos' => PageSource.gallery,
    'Choose a PDF' => PageSource.pdf,
    _ => null,
  };
}

/// Uploads the pages and starts an order from them; remembers the order id.
Future<String> sendPrescription(WidgetRef ref, {required int memberId, required int? addressId, String? note}) async {
  final pages = ref.read(rxDraftProvider);
  final sample = ref.read(appConfigProvider).useSampleData;
  if (pages.isEmpty && !sample) throw const ApiException('no_pages', message: 'Add a page first');
  if (!sample && ref.read(authStateProvider).needsMobile) throw const ApiException('mobile_required', status: 0);
  final api = ref.read(apiClientProvider);
  // The pages were uploaded when they were read; if not, upload them now.
  // With sample data and nothing picked (the demo path) a sample page stands in.
  final scan = ref.read(rxScanProvider);
  final keys = scan.keys ?? (pages.isEmpty ? const ['prescription/sample.jpg'] : await Uploader(api).upload(pages));
  final readId = scan.read?.readId;
  final r = Map<String, dynamic>.from(await api.send('POST', '/orders/from-prescription', body: {
    'fileKeys': keys,
    if (readId != null) 'readId': readId,
    'familyMemberId': memberId,
    if (addressId != null) 'addressId': addressId,
    if (note != null && note.isNotEmpty) 'note': note,
  }) as Map);
  lastOrderId = '${r['publicId']}';
  dataVersion.value++;
  ref.read(rxDraftProvider.notifier).clear();
  return lastOrderId!;
}
