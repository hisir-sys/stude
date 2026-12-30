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
  static final _section = RegExp(r'^\s*(?:section|part)\s*[-–—:.]?\s*[a-e]\b', caseSensitive: false);
  // lines of the paper's heading, never a question
  static final _header = RegExp(
      r'max(?:imum)?\.?\s*marks?\s*[:\-]?\s*\d|time\s*(?:allowed|:)|roll\s*no|candidates must write|class\s*[-:]?\s*(?:x|ix|xi|xii|viii|\d)\b.*(?:marks|time)',
      caseSensitive: false);
  static final _qEach = RegExp(r'questions?\s+of\s+(\d{1,2})\s*marks?\s*each|(\d{1,2})\s*marks?\s*each', caseSensitive: false);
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

  static final _inline = RegExp(r'\s(\d{1,2})\s*[\.\)]\s+(?=[A-Z\(])');
  static final _loneNumber = RegExp(r'^\s*(?:q(?:uestion)?\s*\.?\s*)?(\d{1,2})\s*[\.\)]?\s*$', caseSensitive: false);
  static final _instrHead = RegExp(r'general instructions?|read the following instructions?|instructions? to (the )?(candidates|examinees)', caseSensitive: false);
  static final _instrBody = RegExp(
      r'this question paper (contains|has|consists)|all questions are compulsory|internal choice|is divided into|questions? (are|is) compulsory|use of calculators?|draw neat diagrams|rough work|answer sheet|section [a-e] (has|contains|consists|comprises)|choice has been provided|there (is|are) no overall choice|read the instructions',
      caseSensitive: false);
  static final _loose = RegExp(
      r'^\s*(?:\(?[ivx]{1,4}\)\s*)?(state|define|explain|write|find|calculate|why|what|how|prove|draw|name|differentiate|distinguish|give|list|describe|solve|show|identify|mention|compare|justify|derive|state|name|complete|balance|find|evaluate|simplify|factori[sz]e|verify|determine|assertion|read|case|which|who|when|where|state)\b',
      caseSensitive: false);

  /// Cleans up what OCR makes of a printed paper: table borders read as "|" or
  /// "=", the "1" of a question number read as l or I, and the marks column of
  /// a boxed question table ending each question's first line.
  static String _tidy(String text) {
    var lines = [
      for (final l in text.replaceAll('\r', '').split('\n'))
        l
            .replaceFirst(RegExp(r'^[\s|\u00A6=~_]+'), '')
            .replaceFirst(RegExp(r'[\s|\u00A6]+$'), '')
            .replaceFirst(RegExp(r'^[\u2022\u25CF*#]+\s*'), '')
            .replaceFirstMapped(RegExp(r'^((?:q(?:uestion)?\s*\.?\s*)?)[lI|](?=\s*[\.\)]\s)', caseSensitive: false),
                (m) => '${m.group(1)}1'),
    ];

    // "l When a person..." as the very first question, when no 1 exists at all
    final hasOne = lines.any((l) => RegExp(r'^\s*(?:q(?:uestion)?\s*\.?\s*)?1(?:\s|[\.\)]|$)', caseSensitive: false).hasMatch(l));
    if (!hasOne) {
      final i = lines.indexWhere((l) => RegExp(r'^[lI]\s+[A-Z][a-z]').hasMatch(l));
      if (i >= 0) lines[i] = lines[i].replaceFirst(RegExp(r'^[lI]\s+'), '1 ');
    }

    // Marks column: most question lines end with a lone 1-6.
    final start = RegExp(r'^\s*\d{1,2}[\.\)]?\s+\S');
    final end = RegExp(r'([A-Za-z,;:\?\)])\s([1-6])$');
    var starts = 0, ends = 0;
    for (final l in lines) {
      if (!start.hasMatch(l)) continue;
      starts++;
      if (end.hasMatch(l)) ends++;
    }
    if (starts >= 3 && ends * 2 >= starts) {
      lines = [
        for (final l in lines)
          start.hasMatch(l) && end.hasMatch(l) ? l.replaceFirstMapped(end, (m) => '${m.group(1)} [${m.group(2)}]') : l,
      ];
    }
    return lines.join('\n');
  }

  List<PaperQuestion> split(String raw, {String? subjectId}) {
    final text = _tidy(raw);
    var best = <PaperQuestion>[];
    // First read it the careful way (skipping the "General Instructions"
    // block). If that finds hardly anything, the instruction block may have
    // been mistaken for the whole paper, so read it again without skipping.
    for (final skip in [true, false]) {
      final numbered = _splitNumbered(text, subjectId, skip);
      if (numbered.length >= 3) return numbered;
      // The numbers were not readable (or there are hardly any): split on the
      // wording of the questions instead.
      final loose = _splitLoose(text, subjectId, skip);
      final got = loose.length > numbered.length ? loose : numbered;
      if (got.length > best.length) best = got;
      if (best.length >= 3) return best;
      // last resort: every line that starts with a number, in any order
      final any = _splitAny(text, subjectId, skip);
      if (any.length > best.length) best = any;
      if (best.length >= 3) return best;
    }
    return best;
  }

  PaperQuestion? _make(String number, String raw, int? sectionMarks, String? subjectId) {
    final body = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (body.length < 6) return null;
    if (_instrBody.hasMatch(body)) return null;
    if (body.length < 260 && _header.hasMatch(body)) return null;
    final marks = (_explicitMarks(body) ?? sectionMarks ?? 1).clamp(1, 40);
    final hit = matcher.match(body, limit: 1, subjectId: subjectId);
    final cid = hit.isEmpty ? null : hit.first.chapterId;
    return PaperQuestion(
      number: number,
      text: body,
      maxMarks: marks,
      chapterId: cid,
      topic: cid == null ? null : matcher.bestTopic(cid, body),
      type: typeOf(body, marks),
    );
  }

  List<PaperQuestion> _splitNumbered(String text, String? subjectId, bool skipInstr) {
    final qs = <PaperQuestion>[];
    String? qn;
    var last = 0;
    var inInstr = false;
    int? sectionMarks;
    final buf = StringBuffer();

    void flush() {
      if (qn == null) {
        buf.clear(); // heading and instruction text before the first question
        return;
      }
      final raw = buf.toString();
      buf.clear();
      final number = qn!;
      qn = null;
      if (inInstr) return;
      final q = _make(number, raw, sectionMarks, subjectId);
      if (q != null) qs.add(q);
    }

    void begin(int n, String rest) {
      flush();
      qn = '$n';
      last = n;
      // several questions may sit on one OCR line: "1. ... 2. ... 3. ..."
      var tail = rest;
      while (true) {
        Match? hit;
        for (final m in _inline.allMatches(tail)) {
          if (int.parse(m.group(1)!) == last + 1) {
            hit = m;
            break;
          }
        }
        if (hit == null) break;
        buf.write(tail.substring(0, hit.start));
        flush();
        last = int.parse(hit.group(1)!);
        qn = '$last';
        tail = tail.substring(hit.end);
      }
      buf.write(tail);
    }

    for (final line in text.split('\n')) {
      if (_section.hasMatch(line)) {
        flush();
        inInstr = false;
        final m = _eachMarks.firstMatch(line);
        sectionMarks = m == null ? null : int.parse(m.group(1) ?? m.group(2)!);
        continue;
      }
      if (_instrHead.hasMatch(line)) {
        flush();
        inInstr = skipInstr;
        continue;
      }
      final e = _qEach.firstMatch(line);
      if (e != null && !_punct.hasMatch(line)) sectionMarks = int.parse(e.group(1) ?? e.group(2)!);
      final p = _punct.firstMatch(line);
      if (p != null) {
        final n = int.parse(p.group(1)!);
        final restart = n == 1 && last >= 2;
        if (restart || (last == 0 && n <= 60) || (n > last && n <= last + 5)) {
          if (restart) {
            flush();
            inInstr = false;
          }
          begin(n, p.group(2) ?? '');
          continue;
        }
      }
      final b = _bare.firstMatch(line);
      if (b != null && int.parse(b.group(1)!) == last + 1) {
        begin(last + 1, b.group(2)!);
        continue;
      }
      // a number on a line of its own: the text follows on the next lines
      final lone = _loneNumber.firstMatch(line);
      if (lone != null && int.parse(lone.group(1)!) == last + 1) {
        begin(last + 1, '');
        continue;
      }
      buf
        ..write(' ')
        ..write(line);
    }
    flush();
    return qs;
  }

  static final _anyStart = RegExp(r'^\s*(?:q(?:uestion)?\s*\.?\s*)?\(?(\d{1,3})\s*[\.\):\-]?\s+(?=[A-Za-z\(])(.*)$', caseSensitive: false);
  static final _unitWord = RegExp(r'^(?:cm|mm|km|m|kg|g|mg|l|ml|v|a|w|j|n|k|hz|ohm|marks?|m\b|min|s\b|hours?|hrs?|years?|days?|%|per|times|x\b)', caseSensitive: false);

  /// Last resort: a new question starts at every line that begins with a
  /// number followed by a word, whatever the order of the numbers.
  List<PaperQuestion> _splitAny(String text, String? subjectId, bool skipInstr) {
    final qs = <PaperQuestion>[];
    String? qn;
    final buf = StringBuffer();
    int? sectionMarks;
    var inInstr = false;

    void flush() {
      if (qn == null) {
        buf.clear(); // heading and instruction text before the first question
        return;
      }
      final raw = buf.toString();
      buf.clear();
      final number = qn!;
      qn = null;
      if (inInstr) return;
      final q = _make(number, raw, sectionMarks, subjectId);
      if (q != null) qs.add(q);
    }

    for (final line in text.split('\n')) {
      if (_section.hasMatch(line)) {
        flush();
        inInstr = false;
        final m = _eachMarks.firstMatch(line);
        sectionMarks = m == null ? null : int.parse(m.group(1) ?? m.group(2)!);
        continue;
      }
      if (_instrHead.hasMatch(line)) {
        flush();
        inInstr = skipInstr;
        continue;
      }
      final e = _qEach.firstMatch(line);
      if (e != null) sectionMarks = int.parse(e.group(1) ?? e.group(2)!);
      final m = _anyStart.firstMatch(line);
      if (m != null && !_unitWord.hasMatch(m.group(2)!.trim()) && int.parse(m.group(1)!) <= 99) {
        flush();
        qn = m.group(1)!;
        buf.write(m.group(2));
        continue;
      }
      if (qn != null) {
        buf
          ..write(' ')
          ..write(line);
      }
    }
    flush();
    return qs;
  }

  /// Fallback when question numbers cannot be found: a new question starts
  /// after a line that ends a question (a "?" or its marks) and begins with a
  /// question word such as "State", "Why" or "Calculate".
  List<PaperQuestion> _splitLoose(String text, String? subjectId, bool skipInstr) {
    final qs = <PaperQuestion>[];
    final buf = StringBuffer();
    int? sectionMarks;
    var inInstr = false;
    var n = 0;

    bool ended(String t) {
      final x = t.trimRight();
      return x.endsWith('?') ||
          x.endsWith('.') ||
          x.endsWith(']') ||
          x.endsWith(')') ||
          x.endsWith(':') ||
          RegExp(r'\d$').hasMatch(x);
    }

    void flush() {
      final raw = buf.toString();
      buf.clear();
      if (inInstr) return;
      final q = _make('${n + 1}', raw, sectionMarks, subjectId);
      if (q != null) {
        n++;
        qs.add(q);
      }
    }

    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (_section.hasMatch(line)) {
        flush();
        inInstr = false;
        final m = _eachMarks.firstMatch(line);
        sectionMarks = m == null ? null : int.parse(m.group(1) ?? m.group(2)!);
        continue;
      }
      if (_instrHead.hasMatch(line)) {
        flush();
        inInstr = skipInstr;
        continue;
      }
      final e = _qEach.firstMatch(line);
      if (e != null) sectionMarks = int.parse(e.group(1) ?? e.group(2)!);
      final stripped = line.replaceFirst(RegExp(r'^\s*(?:q(?:uestion)?\s*\.?\s*)?\d{1,2}\s*[\.\):\-]?\s+', caseSensitive: false), '');
      final startsQuestion = _loose.hasMatch(stripped) || stripped != line;
      if (buf.isNotEmpty && startsQuestion && ended(buf.toString())) {
        flush();
      }
      buf
        ..write(' ')
        ..write(stripped);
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
