import 'package:stude_core/stude_core.dart';
import 'package:test/test.dart';

void main() {
  late FakeClock clock;
  late FocusEngine e;

  setUp(() {
    clock = FakeClock(DateTime(2026, 12, 16, 9));
    e = FocusEngine(clock: clock);
  });

  test('a full focus block becomes a session and starts the break', () {
    e.start(topicId: 't1');
    expect(e.isLocked, isTrue);
    clock.advance(const Duration(minutes: 25));
    e.tick();

    final sessions = e.takeCompletedSessions();
    expect(sessions, hasLength(1));
    expect(sessions.first.seconds, 25 * 60);
    expect(sessions.first.completed, isTrue);
    expect(sessions.first.topicId, 't1');
    expect(e.phase, FocusPhase.shortBreak);
    expect(e.status, FocusStatus.running);
    expect(e.isLocked, isFalse);
    expect(e.takeCompletedSessions(), isEmpty);
  });

  test('the break ends by itself and returns to idle', () {
    e.start();
    clock.advance(const Duration(minutes: 25));
    e.tick();
    clock.advance(const Duration(minutes: 10));
    e.tick();
    expect(e.status, FocusStatus.idle);
    expect(e.phase, FocusPhase.focus);
  });

  test('a long break follows the fourth focus block', () {
    for (var i = 0; i < 4; i++) {
      e.start(topicId: 't1');
      clock.advance(const Duration(minutes: 25));
      e.tick();
      if (i < 3) {
        expect(e.phase, FocusPhase.shortBreak);
        e.skipBreak();
      }
    }
    expect(e.phase, FocusPhase.longBreak);
    expect(e.cycleCount, 0);
    expect(e.takeCompletedSessions(), hasLength(4));
  });

  test('paused time is not credited', () {
    e.start();
    clock.advance(const Duration(minutes: 5));
    e.pause();
    clock.advance(const Duration(minutes: 10));
    e.resume();
    clock.advance(const Duration(minutes: 5));
    expect(e.phaseElapsed, const Duration(minutes: 10));
    expect(e.phaseRemaining, const Duration(minutes: 15));
  });

  test('leaving the app beyond the grace period freezes the clock', () {
    e.start();
    clock.advance(const Duration(minutes: 10));
    e.appBackgrounded();
    clock.advance(const Duration(minutes: 5));
    e.appForegrounded();

    expect(e.phaseElapsed, const Duration(minutes: 10, seconds: 20));
    expect(e.distractions, 1);
  });

  test('a quick glance away is not a distraction', () {
    e.start();
    clock.advance(const Duration(minutes: 3));
    e.appBackgrounded();
    clock.advance(const Duration(seconds: 10));
    e.appForegrounded();

    expect(e.distractions, 0);
    expect(e.phaseElapsed, const Duration(minutes: 3, seconds: 10));
  });

  test('stopping early logs the credited part as not completed', () {
    e.start(topicId: 't1');
    clock.advance(const Duration(minutes: 10));
    e.stop();

    final sessions = e.takeCompletedSessions();
    expect(sessions, hasLength(1));
    expect(sessions.first.completed, isFalse);
    expect(sessions.first.seconds, 600);
    expect(e.status, FocusStatus.idle);
  });

  test('stopping almost immediately logs nothing', () {
    e.start();
    clock.advance(const Duration(seconds: 30));
    e.stop();
    expect(e.takeCompletedSessions(), isEmpty);
  });

  test('state survives the process being killed', () {
    e.start(topicId: 't1');
    clock.advance(const Duration(minutes: 5));
    final saved = e.toJson();

    clock.advance(const Duration(hours: 1));
    final e2 = FocusEngine(clock: clock)..restore(saved);
    e2.appForegrounded();

    expect(e2.status, FocusStatus.running);
    expect(e2.topicId, 't1');
    expect(e2.phaseElapsed, const Duration(minutes: 5, seconds: 20));
    expect(e2.distractions, 1);
  });

  test('finished sessions are not lost across a restore', () {
    e.start(topicId: 't1');
    clock.advance(const Duration(minutes: 25));
    e.tick();
    final saved = e.toJson();

    final e2 = FocusEngine(clock: clock)..restore(saved);
    expect(e2.takeCompletedSessions(), hasLength(1));
  });
}
