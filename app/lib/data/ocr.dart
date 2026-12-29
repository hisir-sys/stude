import 'dart:io';
import 'dart:math' as math;

import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

/// Reads the text in photos on the phone itself (Google ML Kit, offline).
/// Photos never leave the device and temporary copies are deleted.
///
/// Camera: Google's document scanner (the one in Google Drive) finds the
/// page edges, straightens it, cleans the lighting and lets you scan many
/// pages in one go. Gallery: pick several photos at once.
/// Latin script only; handwriting is hit and miss, so callers let the
/// student fix the text before using it.
///
/// Returns the text of each page (an empty string for a page with no
/// text). An empty list means the student cancelled.
Future<List<String>> scanPages(ImageSource source, {int limit = 12}) async {
  if (source == ImageSource.gallery) {
    final fs = await ImagePicker().pickMultiImage(maxWidth: 3200, imageQuality: 95, limit: limit);
    return [for (final f in fs) await _read(f.path)];
  }
  // Camera: the document scanner first, the plain camera if it is not
  // available (for example a phone without Google Play services).
  final scanner = DocumentScanner(
    options: DocumentScannerOptions(
      documentFormats: {DocumentFormat.jpeg},
      mode: ScannerMode.full,
      pageLimit: limit,
      isGalleryImport: true,
    ),
  );
  try {
    final r = await scanner.scanDocument();
    final dynamic imgs = r.images;
    return [
      if (imgs is List)
        for (final p in imgs.whereType<String>()) await _read(p),
    ];
  } catch (e) {
    final m = e.toString().toLowerCase();
    if (m.contains('cancel')) return [];
    // fall through to the plain camera
  } finally {
    try {
      await scanner.close();
    } catch (_) {}
  }
  final f = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 3200, imageQuality: 95);
  if (f == null) return [];
  return [await _read(f.path)];
}

/// On phones that are short of memory Android can close the app while the
/// camera is open. This picks up the photo that was taken meanwhile.
Future<String?> lostPhotoToText() async {
  try {
    final r = await ImagePicker().retrieveLostData();
    final f = r.file;
    if (r.isEmpty || f == null) return null;
    return await _read(f.path);
  } catch (_) {
    return null;
  }
}

Future<String> _read(String path) async {
  final rec = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final r = await rec.processImage(InputImage.fromFilePath(path));
    return _inReadingOrder(r);
  } finally {
    await rec.close();
    try {
      await File(path).delete();
    } catch (_) {}
  }
}

/// ML Kit hands back separate blocks, so a question number such as "1." or
/// a marks figure such as "[2]" often comes out on a line of its own, away
/// from its question. This puts every piece of text that sits on the same
/// row of the page back together, top to bottom, left to right.
String _inReadingOrder(RecognizedText r) {
  final lines = <TextLine>[
    for (final b in r.blocks) ...b.lines,
  ];
  if (lines.length < 2) return r.text;

  lines.sort((a, b) => a.boundingBox.center.dy.compareTo(b.boundingBox.center.dy));

  final rows = <List<TextLine>>[];
  var top = 0.0, bottom = 0.0;
  for (final l in lines) {
    final bb = l.boundingBox;
    if (rows.isNotEmpty) {
      final overlap = math.min(bottom, bb.bottom) - math.max(top, bb.top);
      final h = math.min(bottom - top, bb.height);
      if (h > 0 && overlap > 0.5 * h) {
        rows.last.add(l);
        top = math.min(top, bb.top);
        bottom = math.max(bottom, bb.bottom);
        continue;
      }
    }
    rows.add([l]);
    top = bb.top;
    bottom = bb.bottom;
  }

  final out = StringBuffer();
  for (final row in rows) {
    row.sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left));
    out.writeln(row.map((l) => l.text.trim()).where((t) => t.isNotEmpty).join(' '));
  }
  return out.toString().trim();
}
