import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

/// Reads the text in a photo on the phone itself (Google ML Kit, offline).
/// The photo never leaves the device and the temporary copy is deleted.
/// Latin script only; handwriting is hit and miss, so callers let the
/// student fix the text before using it.
Future<String?> photoToText(ImageSource source) async {
  final f = await ImagePicker().pickImage(source: source, maxWidth: 2600, imageQuality: 90);
  if (f == null) return null;
  return _read(f.path);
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
    return r.text;
  } finally {
    await rec.close();
    try {
      await File(path).delete();
    } catch (_) {}
  }
}
