import 'models.dart';

/// One square of the GitHub-style activity map.
class HeatCell {
  const HeatCell({
    required this.date,
    required this.minutes,
    required this.level,
    required this.isFuture,
  });

  final DateTime date;
  final int minutes;

  /// 0 = nothing, 4 = a big day. Maps to the five colours of the heat map.
  final int level;
  final bool isFuture;
}

/// Read-only statistics over the student's study sessions.
/// A session counts on the day it started.
class StudyLog {
  StudyLog(Iterable<StudySession> sessions, {this.streakMinMinutes = 10})
      : sessions = List.unmodifiable(sessions);

  final List<StudySession> sessions;

  /// A day only extends the streak if at least this many minutes were studied.
  final int streakMinMinutes;

  late final Map<DateTime, int> _secondsByDay = _build();

  Map<DateTime, int> _build() {
    final m = <DateTime, int>{};
    for (final s in sessions) {
      final k = dateOnly(s.startedAt);
      m[k] = (m[k] ?? 0) + s.seconds;
    }
    return m;
  }

  int minutesOn(DateTime day) => (_secondsByDay[dateOnly(day)] ?? 0) ~/ 60;

  int get totalMinutes =>
      _secondsByDay.values.fold(0, (a, b) => a + b) ~/ 60;

  int get bestDayMinutes => _secondsByDay.values.isEmpty
      ? 0
      : _secondsByDay.values.reduce((a, b) => a > b ? a : b) ~/ 60;

  static int levelFor(int minutes) {
    if (minutes <= 0) return 0;
    if (minutes < 30) return 1;
    if (minutes < 60) return 2;
    if (minutes < 120) return 3;
    return 4;
  }

  /// Weeks as columns, Monday to Sunday as rows. The last column holds [today].
  List<List<HeatCell>> heatmap({required DateTime today, int weeks = 17}) {
    final t = dateOnly(today);
    final monday = addDays(t, -(t.weekday - 1));
    final first = addDays(monday, -7 * (weeks - 1));
    return [
      for (var w = 0; w < weeks; w++)
        [
          for (var d = 0; d < 7; d++) _cell(addDays(first, w * 7 + d), t),
        ],
    ];
  }

  HeatCell _cell(DateTime date, DateTime today) {
    final future = date.isAfter(today);
    final m = future ? 0 : minutesOn(date);
    return HeatCell(
      date: date,
      minutes: m,
      level: levelFor(m),
      isFuture: future,
    );
  }

  /// Minutes for Monday..Sunday of the week containing [today] (for the bar chart).
  List<int> weeklyMinutes(DateTime today) {
    final t = dateOnly(today);
    final monday = addDays(t, -(t.weekday - 1));
    return [for (var i = 0; i < 7; i++) minutesOn(addDays(monday, i))];
  }

  bool _counts(DateTime d) => minutesOn(d) >= streakMinMinutes;

  /// Consecutive qualifying days ending today. If today has not qualified yet
  /// the streak is still alive (it counts back from yesterday).
  int currentStreak(DateTime today) {
    var day = dateOnly(today);
    if (!_counts(day)) day = addDays(day, -1);
    var n = 0;
    while (_counts(day)) {
      n++;
      day = addDays(day, -1);
    }
    return n;
  }

  int get longestStreak {
    final days = [
      for (final e in _secondsByDay.entries)
        if (e.value ~/ 60 >= streakMinMinutes) e.key,
    ]..sort();
    var best = 0;
    var run = 0;
    DateTime? prev;
    for (final d in days) {
      run = (prev != null && daysBetween(prev, d) == 1) ? run + 1 : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }

  /// Days since the student last studied at all. Null if they never have.
  int? daysSinceLastStudy(DateTime today) {
    final t = dateOnly(today);
    DateTime? last;
    for (final e in _secondsByDay.entries) {
      if (e.value > 0 && !e.key.isAfter(t) && (last == null || e.key.isAfter(last))) {
        last = e.key;
      }
    }
    return last == null ? null : daysBetween(last, t);
  }
}
