import 'dart:convert';

import 'package:http/http.dart' as http;

/// 'github' (APK installed from a GitHub release) or 'play' (Google Play build,
/// made with --dart-define=UPDATE_CHANNEL=play). Play builds update through Play.
const updateChannel = String.fromEnvironment('UPDATE_CHANNEL', defaultValue: 'github');
const playUrl = 'https://play.google.com/store/apps/details?id=com.hisir.stude';

const _api = 'https://api.github.com/repos/hisir-sys/stude/releases/latest';

class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.build,
    required this.notes,
    required this.apkUrl,
    required this.pageUrl,
  });

  final String version;
  final int build;
  final String notes;
  final String? apkUrl;
  final String pageUrl;
}

/// The newest published release, or null when none is published yet.
/// Releases are tagged like v1.0.0-b12 (version 1.0.0, build 12).
/// Sends nothing about the user or the phone.
Future<UpdateInfo?> fetchLatestRelease() async {
  final r = await http
      .get(Uri.parse(_api), headers: {'Accept': 'application/vnd.github+json'})
      .timeout(const Duration(seconds: 15));
  if (r.statusCode == 404) return null;
  if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
  final j = jsonDecode(r.body) as Map<String, dynamic>;
  final m = RegExp(r'(\d+\.\d+\.\d+)-b(\d+)').firstMatch((j['tag_name'] as String?) ?? '');
  if (m == null) return null;
  String? apk;
  for (final a in ((j['assets'] as List?) ?? const [])) {
    final name = (a as Map)['name'] as String? ?? '';
    if (name.endsWith('.apk')) apk = a['browser_download_url'] as String?;
  }
  return UpdateInfo(
    version: m.group(1)!,
    build: int.parse(m.group(2)!),
    notes: ((j['body'] as String?) ?? '').trim(),
    apkUrl: apk,
    pageUrl: (j['html_url'] as String?) ?? '',
  );
}
