import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

const _ch = MethodChannel('stude/lock');

/// Downloads the release APK inside the app (with progress) and hands it to
/// Android's installer, which installs it over the current app, so progress
/// and data are kept. No browser, no uninstall.
class ApkInstaller {
  static Future<bool> canInstall() async {
    try {
      return (await _ch.invokeMethod<bool>('canInstall')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openInstallSettings() async {
    try {
      await _ch.invokeMethod('installSettings');
    } catch (_) {}
  }

  /// Returns the downloaded file. [onProgress] gets 0..1 (or -1 if unknown).
  static Future<File> download(String url, void Function(double) onProgress) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/stude-update.apk');
    if (await file.exists()) await file.delete();
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(url));
      final res = await client.send(req).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final total = res.contentLength ?? -1;
      var got = 0;
      final sink = file.openWrite();
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
        onProgress(total > 0 ? got / total : -1);
      }
      await sink.close();
      if (total > 0 && got != total) throw Exception('download incomplete');
      return file;
    } finally {
      client.close();
    }
  }

  static Future<void> install(File f) => _ch.invokeMethod('install', {'path': f.path});
}
