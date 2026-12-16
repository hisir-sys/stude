import 'package:stude_core/stude_core.dart';
import 'package:test/test.dart';

void main() {
  final noon = DateTime(2026, 12, 16, 12);

  DumpyState decide({
    DateTime? now,
    FocusStatus status = FocusStatus.idle,
    FocusPhase phase = FocusPhase.focus,
    int sessionSeconds = 0,
    int distractions = 0,
    int todayMinutes = 0,
    int? daysSince = 0,
    int? daysToExam,
    double? progress,
    double? expected,
    bool finished = false,
    bool record = false,
  }) =>
      decideDumpy(DumpyContext(
        now: now ?? noon,
        status: status,
        phase: phase,
        sessionSeconds: sessionSeconds,
        sessionDistractions: distractions,
        todayMinutes: todayMinutes,
        daysSinceLastStudy: daysSince,
        daysToNextExam: daysToExam,
        progress: progress,
        expectedProgress: expected,
        justFinishedSession: finished,
        justSetRecord: record,
      ));

  test('focusing calmly', () {
    final s = decide(status: FocusStatus.running, sessionSeconds: 300);
    expect(s.mood, DumpyMood.focused);
    expect(s.messageKey, 'focus_start');
  });

  test('deep into a block', () {
    final s = decide(status: FocusStatus.running, sessionSeconds: 21 * 60);
    expect(s.messageKey, 'deep_focus');
  });

  test('one distraction worries him, two make him grumpy', () {
    expect(
      decide(status: FocusStatus.running, distractions: 1).mood,
      DumpyMood.worried,
    );
    expect(
      decide(status: FocusStatus.running, distractions: 2).mood,
      DumpyMood.grumpy,
    );
  });

  test('breaks make him happy, pauses make him tired', () {
    expect(
      decide(status: FocusStatus.running, phase: FocusPhase.shortBreak).mood,
      DumpyMood.happy,
    );
    expect(decide(status: FocusStatus.paused).mood, DumpyMood.tired);
  });

  test('first time in the app', () {
    final s = decide(daysSince: null);
    expect(s.mood, DumpyMood.excited);
    expect(s.messageKey, 'hello_first');
  });

  test('he misses you after a few days away', () {
    expect(decide(daysSince: 4).mood, DumpyMood.sad);
    expect(decide(daysSince: 2).mood, DumpyMood.worried);
  });

  test('stressed when the exam is close and the student is behind', () {
    final s = decide(daysToExam: 7, progress: 0.2, expected: 0.6);
    expect(s.mood, DumpyMood.stressed);
  });

  test('not stressed when on track', () {
    final s = decide(daysToExam: 7, progress: 0.55, expected: 0.6);
    expect(s.mood, isNot(DumpyMood.stressed));
  });

  test('sleepy late at night', () {
    final s = decide(now: DateTime(2026, 12, 16, 23, 30), todayMinutes: 60);
    expect(s.mood, DumpyMood.sleepy);
  });

  test('a new record beats everything else when idle', () {
    final s = decide(record: true, finished: true, daysSince: 5);
    expect(s.mood, DumpyMood.surprised);
  });

  test('goal reached', () {
    final s = decide(todayMinutes: 130);
    expect(s.mood, DumpyMood.proud);
    expect(s.messageKey, 'goal_met');
  });

  test('some study today', () {
    expect(decide(todayMinutes: 30).mood, DumpyMood.happy);
  });

  test('expected progress runs evenly from start to exam', () {
    final p = expectedProgress(
      from: DateTime(2026, 12, 1),
      today: DateTime(2026, 12, 16),
      exam: DateTime(2026, 12, 31),
    );
    expect(p, closeTo(0.5, 1e-9));
  });
}
