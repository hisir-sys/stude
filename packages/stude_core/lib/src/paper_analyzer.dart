import 'syllabus_matcher.dart';

/// What kind of question it is. Worked out from the wording and the marks.
enum QType { mcq, assertion, caseBased, diagram, numerical, shortAnswer, mediumAnswer, longAnswer }

/// One question found in the text of a question paper.
class PaperQuestion {
  PaperQuestion({
    required this.number,
    required this.text,
    required this.maxMarks,
    this.chapterId,
    this.topic,
    this.type = QType.shortAnswer,
    double? gotMarks,
  }) : gotMarks = gotMarks ?? maxMarks.toDouble();

  final String number;
  final String text;
  int maxMarks;
  String? chapterId;

  /// The sub-topic of the chapter this question is about, if one stood out.
  String? topic;
  QType type;

  /// What the student scored. The student sets this: a phone cannot judge
  /// whether a handwritten answer is right.
  double gotMarks;

  double get lost => (maxMarks - gotMarks).clamp(0, maxMarks).toDouble();

  /// Marked wrong by the student (any marks lost).
  bool get wrong => lost > 0;
  set wrong(bool v) => gotMarks = v ? 0 : maxMarks.toDouble();

  /// Changes the marks while keeping the right/wrong mark as it was.
  void setMax(int m) {
    final w = wrong;
    maxMarks = m;
    wrong = w;
  }
}

class WeakChapter {
  const WeakChapter(this.chapterId, this.lost, this.total);

  final String chapterId;
  final double lost;
  final double total;

  /// Share of this chapter's marks that were lost, 0..1.
  double get lostShare => total <= 0 ? 0 : lost / total;
}

/// A sub-topic where marks were lost.
class TopicLoss {
  const TopicLoss(this.chapterId, this.topic, this.wrong, this.lost, this.total);

  final String chapterId;
  final String topic;
  final int wrong;
  final double lost;
  final double total;
}

/// How the student did on one type of question.
class TypeStat {
  const TypeStat(this.type, this.count, this.wrong, this.lost, this.total);

  final QType type;
  final int count;
  final int wrong;
  final double lost;
  final double total;

  double get wrongShare => count == 0 ? 0 : wrong / count;
}

/// Splits OCR text into numbered questions, links each to a chapter and
/// sub-topic, works out the question type, and ranks where marks were lost.
class PaperAnalyzer {
  const PaperAnalyzer(this.matcher);

  final SyllabusMatcher matcher;

  // "1." "Q1." "Q.1" "(1)" "1)" "1:" "1-" ; a decimal such as "2.5 kg" is not a number.
  static final _punct =
      RegExp(r'^\s*\(?\s*(?:q(?:uestion)?\s*\.?\s*)?(\d{1,2})\s*(?:\.(?!\d)|[\):\-])\s*(.*)$', caseSensitive: false);
  // "1 What is..." (no punctuation, common in OCR output)
  static final _bare = RegExp(r'^\s*(?:q(?:uestion)?\s*\.?\s*)?(\d{1,2})\s+(\S.*)$', caseSensitive: false);
  static final _section = RegExp(r'^\s*(?:section|part)\s+[a-e]\b', caseSensitive: false);
  static final _eachMarks = RegExp(r'(\d{1,2})\s*marks?\s*each|carry(?:ing)?\s*(\d{1,2})\s*marks?', caseSensitive: false);
  static final _marks = [
    RegExp(r'\[\s*(\d{1,2})\s*\]'),
    RegExp(r'\(\s*(\d{1,2})\s*(?:marks?|m)\s*\)', caseSensitive: false),
    RegExp(r'(\d{1,2})\s*marks?\b', caseSensitive: false),
  ];

  static int? _explicitMarks(String body) {
    for (final r in _marks) {
      final all = r.allMatches(body).toList();
      if (all.isNotEmpty) return int.parse(all.last.group(1)!); // marks sit at the end
    }
    return null;
  }

  static QType typeOf(String body, int marks) {
    final l = body.toLowerCase();
    if (l.contains('assertion') && l.contains('reason')) return QType.assertion;
    if (RegExp(r'case[\s-]*(study|based)|read the (following|passage|given)|source[\s-]*based').hasMatch(l)) {
      return QType.caseBased;
    }
    final opts = {for (final m in RegExp(r'(?:^|\s)\(?\s*([a-d])\s*[\)\.]\s').allMatches(l)) m.group(1)};
    if (opts.length >= 3) return QType.mcq;
    if (RegExp(r'\b(draw|diagram|sketch|label|construct|plot|graph)\b').hasMatch(l)) return QType.diagram;
    if (RegExp(r'\b(calculate|compute|evaluate|solve|simplify|prove|show that|factori[sz]e|determine|find the (value|sum|area|volume|number|angle|length|ratio|mean|median|mode|zeroes|roots?))\b')
        .hasMatch(l)) {
      return QType.numerical;
    }
    if (marks <= 2) return QType.shortAnswer;
    if (marks == 3) return QType.mediumAnswer;
    return QType.longAnswer;
  }

  List<PaperQuestion> split(String text, {String? subjectId}) {
    final qs = <PaperQuestion>[];
    String? qn;
    var last = 0;
    int? sectionMarks;
    final buf = StringBuffer();

    void flush() {
      if (qn == null) return;
      final body = buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
      buf.clear();
      final number = qn!;
      qn = null;
      if (body.length < 6) return;
      final marks = (_explicitMarks(body) ?? sectionMarks ?? 1).clamp(1, 40);
      final hit = matcher.match(body, limit: 1, subjectId: subjectId);
      final cid = hit.isEmpty ? null : hit.first.chapterId;
      qs.add(PaperQuestion(
        number: number,
        text: body,
        maxMarks: marks,
        chapterId: cid,
        topic: cid == null ? null : matcher.bestTopic(cid, body),
        type: typeOf(body, marks),
      ));
    }

    for (final line in text.split('\n')) {
      if (_section.hasMatch(line)) {
        flush();
        final m = _eachMarks.firstMatch(line);
        sectionMarks = m == null ? null : int.parse(m.group(1) ?? m.group(2)!);
        continue;
      }
      var started = false;
      final p = _punct.firstMatch(line);
      if (p != null) {
        final n = int.parse(p.group(1)!);
        if ((last == 0 && n <= 40) || (n > last && n <= last + 2)) {
          flush();
          qn = '$n';
          last = n;
          buf.write(p.group(2));
          started = true;
        }
      }
      if (!started) {
        final b = _bare.firstMatch(line);
        if (b != null && int.parse(b.group(1)!) == last + 1) {
          flush();
          last = int.parse(b.group(1)!);
          qn = '$last';
          buf.write(b.group(2));
          started = true;
        }
      }
      if (!started) {
        buf
          ..write(' ')
          ..write(line);
      }
    }
    flush();
    return qs;
  }

  /// Moves a question to another chapter and re-finds its sub-topic.
  void relink(PaperQuestion q, String chapterId) {
    q.chapterId = chapterId;
    q.topic = matcher.bestTopic(chapterId, q.text);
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

  /// Sub-topics where questions were got wrong, worst first.
  static List<TopicLoss> weakTopics(Iterable<PaperQuestion> qs) {
    final m = <String, List<PaperQuestion>>{};
    for (final q in qs) {
      if (q.chapterId == null || q.topic == null) continue;
      (m['${q.chapterId}\u0000${q.topic}'] ??= []).add(q);
    }
    final out = <TopicLoss>[];
    for (final l in m.values) {
      final lost = l.fold(0.0, (a, q) => a + q.lost);
      if (lost <= 0) continue;
      out.add(TopicLoss(l.first.chapterId!, l.first.topic!, l.where((q) => q.wrong).length, lost,
          l.fold(0.0, (a, q) => a + q.maxMarks)));
    }
    out.sort((a, b) => b.lost.compareTo(a.lost));
    return out;
  }

  /// Per question type: how many there were and how many went wrong.
  static List<TypeStat> byType(Iterable<PaperQuestion> qs) {
    final m = <QType, List<PaperQuestion>>{};
    for (final q in qs) {
      (m[q.type] ??= []).add(q);
    }
    final out = [
      for (final e in m.entries)
        TypeStat(e.key, e.value.length, e.value.where((q) => q.wrong).length,
            e.value.fold(0.0, (a, q) => a + q.lost), e.value.fold(0.0, (a, q) => a + q.maxMarks))
    ]..sort((a, b) {
        final c = b.wrongShare.compareTo(a.wrongShare);
        return c != 0 ? c : b.lost.compareTo(a.lost);
      });
    return out;
  }
}
