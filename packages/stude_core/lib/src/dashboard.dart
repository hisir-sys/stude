import 'roadmap.dart';

/// Where a chapter sits on the effort-vs-marks chart.
enum Quadrant {
  /// High marks, low effort: study these first.
  doFirst,

  /// High marks, high effort: the big rocks, plan time for them.
  bigRocks,

  /// Low marks, low effort: cheap extras.
  quickWins,

  /// Low marks, high effort: leave for last.
  later,
}

class EffortMarksPoint {
  const EffortMarksPoint({
    required this.subjectId,
    required this.chapterId,
    required this.name,
    required this.effort,
    required this.marks,
    required this.progress,
    required this.quadrant,
  });

  final String subjectId;
  final String chapterId;
  final String name;
  final int effort;
  final double marks;
  final double progress;
  final Quadrant quadrant;
}

double _median(List<double> v) {
  if (v.isEmpty) return 0;
  final s = [...v]..sort();
  final mid = s.length ~/ 2;
  return s.length.isOdd ? s[mid] : (s[mid - 1] + s[mid]) / 2;
}

/// Data for the dashboard's effort-vs-marks chart. Medians split the quadrants,
/// so the chart works for any subject without hand-tuned thresholds.
List<EffortMarksPoint> effortVsMarks(Roadmap roadmap, {String? subjectId}) {
  final chapters = <({String sid, Chapter chapter})>[];
  for (final s in roadmap.subjects) {
    if (subjectId != null && s.id != subjectId) continue;
    for (final c in s.chapters) {
      chapters.add((sid: s.id, chapter: c));
    }
  }
  if (chapters.isEmpty) return const [];

  final medMarks = _median([for (final e in chapters) e.chapter.avgMarks]);
  final medEffort =
      _median([for (final e in chapters) e.chapter.effort.toDouble()]);

  return [
    for (final e in chapters)
      EffortMarksPoint(
        subjectId: e.sid,
        chapterId: e.chapter.id,
        name: e.chapter.name,
        effort: e.chapter.effort,
        marks: e.chapter.avgMarks,
        progress: e.chapter.progress,
        quadrant: _quadrant(
          e.chapter.avgMarks >= medMarks,
          e.chapter.effort <= medEffort,
        ),
      ),
  ];
}

Quadrant _quadrant(bool highMarks, bool lowEffort) {
  if (highMarks) return lowEffort ? Quadrant.doFirst : Quadrant.bigRocks;
  return lowEffort ? Quadrant.quickWins : Quadrant.later;
}
