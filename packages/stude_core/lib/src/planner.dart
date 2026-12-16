import 'dart:math' as math;

import 'models.dart';
import 'roadmap.dart';

/// How much a chapter deserves, in relative "weight units":
/// marks it carries x effort x how weak the student says they are.
double chapterWeight(Chapter c) {
  final marks = c.avgMarks < 1 ? 1.0 : c.avgMarks;
  final factor = switch (c.rating) {
    ChapterRating.weak => 1.5,
    ChapterRating.ok => 1.0,
    ChapterRating.good => 0.6,
  };
  return marks * math.max(1, c.effort) * factor;
}

/// What is still left of a topic, in weight units. Done topics weigh nothing.
double topicWeight(Chapter c, Topic t) => c.topics.isEmpty
    ? 0
    : chapterWeight(c) / c.topics.length * (1 - t.status.progress);

class PlanSlice {
  const PlanSlice({
    required this.subjectId,
    required this.chapterId,
    required this.minutes,
    this.topicId,
    this.isRevision = false,
  });

  final String subjectId;
  final String chapterId;

  /// Null for revision slices, which cover a whole chapter.
  final String? topicId;
  final int minutes;
  final bool isRevision;
}

class PlanDay {
  const PlanDay(this.date, this.slices);

  final DateTime date;
  final List<PlanSlice> slices;

  int get minutes => slices.fold(0, (a, s) => a + s.minutes);
}

class StudyPlan {
  const StudyPlan({
    required this.days,
    required this.coverageBySubject,
    required this.overloadedSubjects,
  });

  static const empty = StudyPlan(
    days: [],
    coverageBySubject: {},
    overloadedSubjects: [],
  );

  final List<PlanDay> days;

  /// Study minutes available / minutes the syllabus ideally needs, per subject.
  /// 1.0 means enough time to do it properly; below 1.0 the student is squeezed.
  final Map<String, double> coverageBySubject;

  /// Subjects where there is clearly not enough time. Tell the student early.
  final List<String> overloadedSubjects;

  bool get overloaded => overloadedSubjects.isNotEmpty;
}

class _Need {
  _Need(this.chapterId, this.topicId, this.weight);
  final String chapterId;
  final String topicId;
  final double weight;
}

class _Rev {
  _Rev(this.chapterId, this.weight);
  final String chapterId;
  final double weight;
}

class _DayAlloc {
  _DayAlloc(this.day, this.minutes);
  final DateTime day;
  final int minutes;
}

class _SubjectState {
  _SubjectState(this.subject, this.exam, this.buffer, this.needs, this.revs)
      : wRemaining = needs.fold(0.0, (a, n) => a + n.weight),
        wTotal = revs.fold(0.0, (a, r) => a + r.weight);

  final Subject subject;
  final DateTime exam;
  final int buffer;
  final List<_Need> needs;
  final List<_Rev> revs;
  final double wRemaining;
  final double wTotal;
  final List<_DayAlloc> study = [];
  final List<_DayAlloc> revision = [];

  /// First revision day (exclusive end of the study window).
  DateTime get studyEnd => addDays(exam, -buffer);
}

class _Entry {
  _Entry(this.state, this.score, this.revision);
  final _SubjectState state;
  final double score;
  final bool revision;
}

/// Builds a day-by-day study plan. Pure maths, no AI, works offline.
/// Run it only when the student asks for a plan.
///
/// How it works:
/// 1. Each day's minutes are shared between subjects whose exam is still ahead,
///    in proportion to urgency (work left / days left).
/// 2. The last [revisionBufferDays] before each exam are revision days that
///    revisit every chapter, weaker ones more.
/// 3. A subject's study minutes are split across its unfinished topics by weight
///    and laid out in roadmap order, so each day names exact topics and minutes.
class StudyPlanner {
  const StudyPlanner({
    this.revisionBufferDays = 3,
    this.revisionShare = 0.35,
    this.idealMinutesPerWeight = 12.0,
    this.overloadThreshold = 0.6,
  });

  final int revisionBufferDays;

  /// Fraction of a subject's total weight revisited during its revision days.
  final double revisionShare;

  /// Tunable: how many minutes one weight unit ideally deserves.
  final double idealMinutesPerWeight;

  /// Coverage below this marks a subject as overloaded.
  final double overloadThreshold;

  StudyPlan plan({
    required Roadmap roadmap,
    required Map<String, DateTime> examDates,
    required DateTime today,
    required int minutesPerDay,
  }) {
    final start = dateOnly(today);
    if (minutesPerDay <= 0) return StudyPlan.empty;

    final states = <_SubjectState>[];
    for (final s in roadmap.subjects) {
      final examRaw = examDates[s.id];
      if (examRaw == null) continue;
      final exam = dateOnly(examRaw);
      final daysToExam = daysBetween(start, exam);
      if (daysToExam <= 0) continue;
      final buffer = math.min(revisionBufferDays, daysToExam ~/ 3);
      final needs = <_Need>[];
      final revs = <_Rev>[];
      for (final c in s.chapters) {
        revs.add(_Rev(c.id, chapterWeight(c)));
        for (final t in c.topics) {
          final w = topicWeight(c, t);
          if (w > 0) needs.add(_Need(c.id, t.id, w));
        }
      }
      states.add(_SubjectState(s, exam, buffer, needs, revs));
    }
    if (states.isEmpty) return StudyPlan.empty;

    // Pass 1: split every day's minutes between subjects.
    final lastExam = states
        .map((s) => s.exam)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    for (var day = start; day.isBefore(lastExam); day = addDays(day, 1)) {
      final entries = <_Entry>[];
      for (final s in states) {
        if (!day.isBefore(s.exam)) continue;
        final inRevision = s.buffer > 0 && !day.isBefore(s.studyEnd);
        final double score;
        if (inRevision) {
          score = revisionShare * s.wTotal / s.buffer;
        } else {
          final daysLeft = math.max(1, daysBetween(day, s.studyEnd));
          score = s.wRemaining / daysLeft;
        }
        if (score > 0) entries.add(_Entry(s, score, inRevision));
      }
      if (entries.isEmpty) continue;

      final total = entries.fold(0.0, (a, e) => a + e.score);
      final minutes = [
        for (final e in entries) (minutesPerDay * e.score / total).floor(),
      ];
      var top = 0;
      for (var i = 1; i < entries.length; i++) {
        if (entries[i].score > entries[top].score) top = i;
      }
      minutes[top] += minutesPerDay - minutes.fold(0, (a, b) => a + b);
      for (var i = 0; i < entries.length; i++) {
        if (minutes[i] <= 0) continue;
        final alloc = _DayAlloc(day, minutes[i]);
        (entries[i].revision
                ? entries[i].state.revision
                : entries[i].state.study)
            .add(alloc);
      }
    }

    // Pass 2: turn each subject's minutes into named topics and chapters.
    final byDay = <DateTime, List<PlanSlice>>{};
    void put(DateTime d, PlanSlice s) => (byDay[d] ??= []).add(s);
    final coverage = <String, double>{};
    final overloaded = <String>[];

    for (final s in states) {
      _layOutStudy(s, put);
      _layOutRevision(s, put);

      final studyMinutes = s.study.fold(0, (a, d) => a + d.minutes);
      final ideal = s.wRemaining * idealMinutesPerWeight;
      final cov = ideal <= 0 ? 1.0 : studyMinutes / ideal;
      coverage[s.subject.id] = cov;
      if (cov < overloadThreshold) overloaded.add(s.subject.id);
    }

    final dates = byDay.keys.toList()..sort();
    return StudyPlan(
      days: [for (final d in dates) PlanDay(d, byDay[d]!)],
      coverageBySubject: coverage,
      overloadedSubjects: overloaded,
    );
  }

  void _layOutStudy(
    _SubjectState s,
    void Function(DateTime, PlanSlice) put,
  ) {
    final total = s.study.fold(0, (a, d) => a + d.minutes);
    if (total == 0 || s.needs.isEmpty) return;
    final wSum = s.wRemaining;

    final allot = <int>[];
    var used = 0;
    for (var i = 0; i < s.needs.length; i++) {
      final a = i == s.needs.length - 1
          ? total - used
          : (total * s.needs[i].weight / wSum).floor();
      allot.add(a);
      used += a;
    }

    var di = 0;
    var dayLeft = s.study[0].minutes;
    for (var i = 0; i < s.needs.length; i++) {
      var rem = allot[i];
      while (rem > 0 && di < s.study.length) {
        if (dayLeft == 0) {
          di++;
          if (di < s.study.length) dayLeft = s.study[di].minutes;
          continue;
        }
        final take = math.min(rem, dayLeft);
        put(
          s.study[di].day,
          PlanSlice(
            subjectId: s.subject.id,
            chapterId: s.needs[i].chapterId,
            topicId: s.needs[i].topicId,
            minutes: take,
          ),
        );
        rem -= take;
        dayLeft -= take;
      }
    }
  }

  void _layOutRevision(
    _SubjectState s,
    void Function(DateTime, PlanSlice) put,
  ) {
    if (s.revs.isEmpty) return;
    for (final d in s.revision) {
      final shares = [
        for (final r in s.revs) (d.minutes * r.weight / s.wTotal).floor(),
      ];
      var top = 0;
      for (var i = 1; i < s.revs.length; i++) {
        if (s.revs[i].weight > s.revs[top].weight) top = i;
      }
      shares[top] += d.minutes - shares.fold(0, (a, b) => a + b);
      for (var i = 0; i < s.revs.length; i++) {
        if (shares[i] <= 0) continue;
        put(
          d.day,
          PlanSlice(
            subjectId: s.subject.id,
            chapterId: s.revs[i].chapterId,
            minutes: shares[i],
            isRevision: true,
          ),
        );
      }
    }
  }
}
