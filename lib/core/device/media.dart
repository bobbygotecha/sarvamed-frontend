import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

import 'scanner.dart';

/// One picked page of a prescription (a photo or a PDF) on this phone.
class PickedPage {
  const PickedPage({required this.path, required this.mime, required this.size});
  final String path;
  final String mime;
  final int size;

  bool get isPdf => mime == 'application/pdf';
}

enum PageSource { camera, gallery, pdf }

/// Opens the system camera, photo library or Files to pick prescription
/// pages. Photos are scaled to at most 2400px and JPEG 85%, which keeps
/// handwriting readable and uploads under the API's 10 MB limit.
Future<List<PickedPage>> pickPages(PageSource source, {int max = 3}) async {
  if (max <= 0) return const [];
  final picker = ImagePicker();
  switch (source) {
    case PageSource.camera:
      // iOS: Apple's document scanner flattens and cleans the page.
      final scanned = await scanDocuments(max: max);
      if (scanned != null) return scanned;
      final x = await picker.pickImage(source: ImageSource.camera, maxWidth: 2400, maxHeight: 2400, imageQuality: 85);
      return x == null ? const [] : [await _page(x)];
    case PageSource.gallery:
      final xs = await picker.pickMultiImage(maxWidth: 2400, maxHeight: 2400, imageQuality: 85, limit: max > 1 ? max : null);
      return [for (final x in xs.take(max)) await _page(x)];
    case PageSource.pdf:
      final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['pdf'], allowMultiple: max > 1);
      return [
        for (final f in (r?.files ?? const <PlatformFile>[]).take(max))
          if (f.path != null) PickedPage(path: f.path!, mime: 'application/pdf', size: f.size),
      ];
  }
}

Future<PickedPage> _page(XFile x) async {
  final lower = x.path.toLowerCase();
  final mime = lower.endsWith('.png') ? 'image/png' : (lower.endsWith('.webp') ? 'image/webp' : 'image/jpeg');
  return PickedPage(path: x.path, mime: mime, size: await x.length());
}
