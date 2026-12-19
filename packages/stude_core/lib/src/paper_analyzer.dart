import 'syllabus_matcher.dart';

/// One question found in the text of a question paper.
class PaperQuestion {
  PaperQuestion({
    required this.number,
    required this.text,
    required this.maxMarks,
    this.chapterId,
    double? gotMarks,
  }) : gotMarks = gotMarks ?? maxMarks.toDouble();

  final String number;
  final String text;
  int maxMarks;
  String? chapterId;

  /// What the student scored. The student sets this: a phone cannot judge
  /// whether a handwritten answer is right.
  double gotMarks;

  double get lost => (maxMarks - gotMarks).clamp(0, maxMarks).toDouble();
}

class WeakChapter {
  const WeakChapter(this.chapterId, this.lost, this.total);

  final String chapterId;
  final double lost;
  final double total;

  /// Share of this chapter's marks that were lost, 0..1.
  double get lostShare => total <= 0 ? 0 : lost / total;
}

/// Splits OCR text into questions, links each to a chapter, and ranks which
/// chapters cost the most marks.
class PaperAnalyzer {
  const PaperAnalyzer(this.matcher);

  final SyllabusMatcher matcher;

  static final _start = RegExp(r'^\s*(?:q(?:uestion)?\.?\s*)?(\d{1,2})\s*[\.\):]\s+', caseSensitive: false);
  static final _marks = [
    RegExp(r'\[\s*(\d{1,2})\s*\]'),
    RegExp(r'\(\s*(\d{1,2})\s*(?:marks?|m)\s*\)', caseSensitive: false),
    RegExp(r'(\d{1,2})\s*marks?\b', caseSensitive: false),
  ];

  List<PaperQuestion> split(String text, {String? subjectId}) {
    final qs = <PaperQuestion>[];
    String? qn;
    final buf = StringBuffer();
    void flush() {
      if (qn == null) return;
      final body = buf.toString().trim();
      buf.clear();
      if (body.length < 8) return;
      var marks = 1;
      for (final r in _marks) {
        final m = r.firstMatch(body);
        if (m != null) {
          marks = int.parse(m.group(1)!);
          break;
        }
      }
      final hit = matcher.match(body, limit: 1, subjectId: subjectId);
      qs.add(PaperQuestion(
        number: qn,
        text: body,
        maxMarks: marks.clamp(1, 40),
        chapterId: hit.isEmpty ? null : hit.first.chapterId,
      ));
    }

    for (final line in text.split('\n')) {
      final m = _start.firstMatch(line);
      if (m != null) {
        flush();
        qn = m.group(1);
        buf.write(line.substring(m.end));
      } else {
        buf
          ..write(' ')
          ..write(line);
      }
    }
    flush();
    return qs;
  }

  /// Chapters ranked by marks lost, worst first. Chapters with no lost marks
  /// or no linked questions are left out.
  static List<WeakChapter> weakChapters(Iterable<PaperQuestion> qs) {
    final lost = <String, double>{};
    final total = <String, double>{};
    for (final q in qs) {
      final c = q.chapterId;
      if (c == null) continue;
      lost[c] = (lost[c] ?? 0) + q.lost;
      total[c] = (total[c] ?? 0) + q.maxMarks;
    }
    final out = [
      for (final e in lost.entries)
        if (e.value > 0) WeakChapter(e.key, e.value, total[e.key]!)
    ]..sort((a, b) {
        final c = b.lost.compareTo(a.lost);
        return c != 0 ? c : b.lostShare.compareTo(a.lostShare);
      });
    return out;
  }
}
