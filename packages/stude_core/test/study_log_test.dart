import 'package:stude_core/stude_core.dart';
import 'package:test/test.dart';

StudySession _s(DateTime start, int minutes) => StudySession(
      startedAt: start,
      endedAt: start.add(Duration(minutes: minutes)),
      seconds: minutes * 60,
      completed: true,
    );

void main() {
  // Wednesday 16 December 2026.
  final today = DateTime(2026, 12, 16, 12);

  test('sessions on the same day add up', () {
    final log = StudyLog([
      _s(DateTime(2026, 12, 16, 8), 25),
      _s(DateTime(2026, 12, 16, 20), 35),
    ]);
    expect(log.minutesOn(today), 60);
    expect(log.totalMinutes, 60);
    expect(log.bestDayMinutes, 60);
  });

  test('heat levels', () {
    expect(StudyLog.levelFor(0), 0);
    expect(StudyLog.levelFor(10), 1);
    expect(StudyLog.levelFor(45), 2);
    expect(StudyLog.levelFor(90), 3);
    expect(StudyLog.levelFor(180), 4);
  });

  test('the streak stays alive until today is over', () {
    final log = StudyLog([
      _s(DateTime(2026, 12, 14, 9), 20),
      _s(DateTime(2026, 12, 15, 9), 20),
    ]);
    expect(log.currentStreak(today), 2);

    final withToday = StudyLog([
      _s(DateTime(2026, 12, 14, 9), 20),
      _s(DateTime(2026, 12, 15, 9), 20),
      _s(DateTime(2026, 12, 16, 9), 15),
    ]);
    expect(withToday.currentStreak(today), 3);
  });

  test('a missed day breaks the streak', () {
    final log = StudyLog([
      _s(DateTime(2026, 12, 12, 9), 30),
      _s(DateTime(2026, 12, 14, 9), 30),
      _s(DateTime(2026, 12, 15, 9), 30),
    ]);
    expect(log.currentStreak(today), 2);
    expect(log.longestStreak, 2);
  });

  test('days under the minimum do not count toward the streak', () {
    final log = StudyLog([_s(DateTime(2026, 12, 15, 9), 5)]);
    expect(log.currentStreak(today), 0);
  });

  test('longest streak looks at the whole history', () {
    final log = StudyLog([
      for (var d = 1; d <= 5; d++) _s(DateTime(2026, 12, d, 9), 20),
      _s(DateTime(2026, 12, 10, 9), 20),
      _s(DateTime(2026, 12, 11, 9), 20),
    ]);
    expect(log.longestStreak, 5);
  });

  test('heatmap is weeks by seven days and ends on this week', () {
    final log = StudyLog([_s(DateTime(2026, 12, 16, 9), 45)]);
    final map = log.heatmap(today: today, weeks: 4);

    expect(map, hasLength(4));
    expect(map.every((w) => w.length == 7), isTrue);

    final thisWeek = map.last;
    expect(thisWeek[0].date, DateTime(2026, 12, 14)); // Monday
    expect(thisWeek[2].date, DateTime(2026, 12, 16)); // today, Wednesday
    expect(thisWeek[2].minutes, 45);
    expect(thisWeek[2].level, 2);
    expect(thisWeek[2].isFuture, isFalse);
    expect(thisWeek[3].isFuture, isTrue);
  });

  test('weekly minutes run Monday to Sunday', () {
    final log = StudyLog([
      _s(DateTime(2026, 12, 14, 9), 20),
      _s(DateTime(2026, 12, 15, 9), 20),
      _s(DateTime(2026, 12, 16, 9), 15),
    ]);
    expect(log.weeklyMinutes(today), [20, 20, 15, 0, 0, 0, 0]);
  });

  test('days since last study', () {
    expect(StudyLog(const []).daysSinceLastStudy(today), isNull);
    final log = StudyLog([_s(DateTime(2026, 12, 15, 9), 20)]);
    expect(log.daysSinceLastStudy(today), 1);
  });
}
