import 'dart:math' as math;

/// One chapter the matcher can recognise: its name and its sub-topics.
class MatchChapter {
  const MatchChapter({
    required this.id,
    required this.subjectId,
    required this.name,
    this.topics = const [],
  });

  final String id;
  final String subjectId;
  final String name;
  final List<String> topics;
}

class ChapterHit {
  const ChapterHit(this.chapterId, this.score, {this.lines = const []});

  final String chapterId;

  /// 0..1, how sure we are. Above [SyllabusMatcher.sure] is a confident hit.
  final double score;

  /// The lines of the input that pointed at this chapter.
  final List<String> lines;
}

const _stop = {
  'the', 'of', 'and', 'in', 'to', 'a', 'an', 'for', 'on', 'with', 'by', 'is',
  'are', 'from', 'as', 'at', 'or', 'its', 'their', 'what', 'which', 'how',
  'why', 'write', 'find', 'state', 'give', 'explain', 'chapter', 'unit', 'q',
  'marks', 'mark', 'question', 'answer', 'class', 'cbse', 'topic', 'topics',
  'syllabus', 'exam', 'test', 'paper', 'section', 'ch', 'part', 'solve', 'prove',
  'show', 'that', 'if', 'then', 'be', 'can', 'any', 'all', 'each', 'one',
};

String _stem(String w) {
  if (w.length > 5 && w.endsWith('ies')) return '${w.substring(0, w.length - 3)}y';
  if (w.length > 5 && w.endsWith('ing')) return w.substring(0, w.length - 3);
  if (w.length > 4 && w.endsWith('es')) return w.substring(0, w.length - 2);
  if (w.length > 3 && w.endsWith('s') && !w.endsWith('ss')) {
    return w.substring(0, w.length - 1);
  }
  return w;
}

/// Lowercase word stems without filler words. Digits are dropped.
List<String> tokenize(String text) {
  final out = <String>[];
  for (final m in RegExp(r'[a-zA-Z]{2,}').allMatches(text.toLowerCase())) {
    final w = m.group(0)!;
    if (_stop.contains(w)) continue;
    out.add(_stem(w));
  }
  return out;
}

/// Matches free text (a photo of a syllabus, a typed list, a question) to the
/// chapters of the official syllabus. Plain word overlap weighted by how rare
/// a word is across all chapters, so "equations" counts for less than
/// "photosynthesis". No model, runs instantly, works offline.
class SyllabusMatcher {
  SyllabusMatcher(this.chapters) {
    final df = <String, int>{};
    for (final c in chapters) {
      final name = tokenize(c.name).toSet();
      final topic = <String>{for (final t in c.topics) ...tokenize(t)};
      _name[c.id] = name;
      _topicList[c.id] = c.topics;
      _topic[c.id] = topic;
      for (final w in {...name, ...topic}) {
        df[w] = (df[w] ?? 0) + 1;
      }
    }
    final n = math.max(1, chapters.length);
    for (final e in df.entries) {
      _idf[e.key] = math.log(1 + n / e.value);
    }
  }

  /// Score from which a hit counts as confident.
  static const sure = 0.45;

  final List<MatchChapter> chapters;
  final _name = <String, Set<String>>{};
  final _topic = <String, Set<String>>{};
  final _idf = <String, double>{};
  final _topicList = <String, List<String>>{};

  double _w(String t) => _idf[t] ?? 0;

  /// Best chapters for one piece of text, strongest first.
  List<ChapterHit> match(String text,
      {int limit = 3, double minScore = 0.2, String? subjectId}) {
    final q = tokenize(text).toSet();
    final known = q.where(_idf.containsKey).toSet();
    if (known.isEmpty) return const [];
    final qWeight = known.fold(0.0, (a, t) => a + _w(t));
    final hits = <ChapterHit>[];
    for (final c in chapters) {
      if (subjectId != null && c.subjectId != subjectId) continue;
      final name = _name[c.id]!;
      final topic = _topic[c.id]!;
      var got = 0.0;
      for (final t in known) {
        if (name.contains(t)) {
          got += _w(t) * 1.6; // a chapter-name word is a stronger signal
        } else if (topic.contains(t)) {
          got += _w(t);
        }
      }
      final nameFull = name.isNotEmpty && name.every(known.contains);
      var score = got / (qWeight * 1.6);
      if (nameFull) score = math.max(score, 0.9);
      if (score >= minScore) hits.add(ChapterHit(c.id, math.min(1.0, score)));
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.take(limit).toList();
  }

  /// The sub-topic of [chapterId] that [text] is most about, or null when none
  /// of them clearly is.
  String? bestTopic(String chapterId, String text) {
    final topics = _topicList[chapterId];
    if (topics == null || topics.isEmpty) return null;
    final q = tokenize(text).toSet();
    String? best;
    var bestScore = 0.0;
    for (final t in topics) {
      final tt = tokenize(t).toSet();
      if (tt.isEmpty) continue;
      var got = 0.0, tot = 0.0;
      for (final w in tt) {
        final wt = _w(w) > 0 ? _w(w) : 1.0;
        tot += wt;
        if (q.contains(w)) got += wt;
      }
      final sc = got / tot;
      if (sc > bestScore) {
        bestScore = sc;
        best = t;
      }
    }
    return bestScore >= 0.34 ? best : null;
  }

  /// A whole syllabus (photo text or typed): every line is matched, and the
  /// chapters that several lines point at come first.
  List<ChapterHit> scan(String text, {String? subjectId}) {
    final score = <String, double>{};
    final lines = <String, List<String>>{};
    final raw = text.split(RegExp(r'[\n;•·●▪]+'));
    for (final line in raw) {
      final l = line.trim();
      if (l.length < 3) continue;
      // a line may list several topics: "Light, Electricity, Magnetism"
      final parts = [l, ...l.split(RegExp(r'[,–—]')).map((e) => e.trim()).where((e) => e.length > 3)];
      for (final p in parts.length > 1 ? parts : [l]) {
        final best = match(p, limit: 1, minScore: 0.35, subjectId: subjectId);
        if (best.isEmpty) continue;
        final h = best.first;
        if (h.score > (score[h.chapterId] ?? 0)) score[h.chapterId] = h.score;
        (lines[h.chapterId] ??= []).add(p);
      }
    }
    final out = [
      for (final e in score.entries)
        ChapterHit(e.key, e.value, lines: lines[e.key]!.toSet().toList())
    ]..sort((a, b) => b.score.compareTo(a.score));
    return out;
  }
}
