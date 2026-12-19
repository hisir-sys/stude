import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Public, read-only Supabase project. The publishable key can only SELECT
/// (row level security), so it is safe to ship inside the app.
const supabaseUrl = 'https://pumcmxnkcoojpcfxmtfh.supabase.co';
const supabaseKey = 'sb_publishable_j_Pa7_Q-AzIClvIc5Dv5GQ_umOTlSiL';

class Notice {
  const Notice({
    required this.id,
    required this.title,
    required this.sourceUrl,
    required this.classes,
    this.pdfPath,
    this.publishedAt,
  });

  final int id;
  final String title;
  final String sourceUrl;
  final String? pdfPath;
  final List<int> classes;
  final String? publishedAt;

  /// Direct PDF link in the public bucket, or the official page if not mirrored.
  String get pdfUrl => pdfPath == null
      ? sourceUrl
      : '$supabaseUrl/storage/v1/object/public/official-docs/$pdfPath';

  factory Notice.fromJson(Map<String, dynamic> j) => Notice(
        id: (j['id'] as num).toInt(),
        title: j['title'] as String,
        sourceUrl: j['source_url'] as String,
        pdfPath: j['pdf_path'] as String?,
        classes: [for (final c in (j['classes'] as List? ?? [])) (c as num).toInt()],
        publishedAt: j['published_at'] as String?,
      );
}

class Doc {
  const Doc({
    required this.id,
    required this.kind,
    required this.classLevel,
    required this.title,
    required this.language,
    required this.sourceUrl,
    this.filePath,
    this.chapterId,
    this.subjectId,
  });

  final int id;
  final String kind;
  final int classLevel;
  final String title;
  final String language;
  final String sourceUrl;
  final String? filePath;
  final String? chapterId;
  final String? subjectId;

  String get url => filePath == null
      ? sourceUrl
      : '$supabaseUrl/storage/v1/object/public/official-docs/$filePath';

  factory Doc.fromJson(Map<String, dynamic> j) => Doc(
        id: (j['id'] as num).toInt(),
        kind: j['kind'] as String,
        classLevel: (j['class'] as num).toInt(),
        title: j['title'] as String,
        language: (j['language'] as String?) ?? 'en',
        sourceUrl: j['source_url'] as String,
        filePath: j['file_path'] as String?,
        chapterId: j['chapter_id'] as String?,
        subjectId: j['subject_id'] as String?,
      );
}

/// Reads notices and documents. Last good answer is cached on the phone, so
/// the app still works offline or if the server is empty or down.
class ContentRepo {
  ContentRepo(this._prefs);

  final SharedPreferences _prefs;
  List<Notice> notices = [];
  List<Doc> docs = [];
  bool loading = false;
  bool offline = false;

  void loadCache() {
    notices = _decode('c_notices', Notice.fromJson);
    docs = _decode('c_docs', Doc.fromJson);
  }

  List<T> _decode<T>(String key, T Function(Map<String, dynamic>) f) {
    try {
      final raw = _prefs.getString(key);
      if (raw == null) return [];
      return [
        for (final e in jsonDecode(raw) as List)
          f(Map<String, dynamic>.from(e as Map))
      ];
    } catch (_) {
      return [];
    }
  }

  Future<List<dynamic>?> _get(String path) async {
    try {
      final r = await http.get(
        Uri.parse('$supabaseUrl/rest/v1/$path'),
        headers: {'apikey': supabaseKey, 'Authorization': 'Bearer $supabaseKey'},
      ).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return null;
      return jsonDecode(r.body) as List;
    } catch (_) {
      return null;
    }
  }

  /// Returns true if anything was fetched. Never throws.
  Future<bool> refresh() async {
    final n = await _get('notices?select=*&order=published_at.desc.nullslast,id.desc&limit=200');
    final d = await _get('documents?select=*&order=class,kind,title&limit=3000');
    offline = n == null && d == null;
    if (n != null) {
      notices = [for (final e in n) Notice.fromJson(Map<String, dynamic>.from(e as Map))];
      await _prefs.setString('c_notices', jsonEncode(n));
    }
    if (d != null) {
      docs = [for (final e in d) Doc.fromJson(Map<String, dynamic>.from(e as Map))];
      await _prefs.setString('c_docs', jsonEncode(d));
    }
    return !offline;
  }

  /// Curriculum (subjects > chapters > subtopics) for one class, from cache.
  List<Map<String, dynamic>> curriculum(int cls) {
    try {
      final raw = _prefs.getString('c_cur_$cls');
      if (raw == null) return [];
      return [for (final e in jsonDecode(raw) as List) Map<String, dynamic>.from(e as Map)];
    } catch (_) {
      return [];
    }
  }

  Future<bool> refreshCurriculum(int cls) async {
    final r = await _get(
        'subjects?select=*,chapters(*,subtopics(*))&class=eq.$cls&order=id');
    if (r == null || r.isEmpty) return false;
    await _prefs.setString('c_cur_$cls', jsonEncode(r));
    return true;
  }

  /// Notices for one class; general ones (empty list) show for everyone.
  List<Notice> noticesFor(int cls) =>
      [for (final n in notices) if (n.classes.isEmpty || n.classes.contains(cls)) n];
}
