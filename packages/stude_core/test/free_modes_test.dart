import 'package:stude_core/stude_core.dart';
import 'package:test/test.dart';

void main() {
  late FakeClock clock;
  late FocusEngine e;

  setUp(() {
    clock = FakeClock(DateTime(2026, 12, 20, 9));
    e = FocusEngine(clock: clock);
  });

  test('stopwatch counts up, never ends by itself, and logs on stop', () {
    e.start(stopwatch: true);
    expect(e.isStopwatch, isTrue);
    clock.advance(const Duration(hours: 3));
    e.tick();
    expect(e.status, FocusStatus.running);
    expect(e.phaseElapsed, const Duration(hours: 3));
    e.stop();
    final s = e.takeCompletedSessions();
    expect(s, hasLength(1));
    expect(s.first.seconds, 3 * 3600);
    expect(e.status, FocusStatus.idle);
    expect(e.isStopwatch, isFalse);
  });

  test('a 30 minute countdown ends by itself with no break', () {
    e.start(target: const Duration(minutes: 30));
    expect(e.phaseRemaining, const Duration(minutes: 30));
    clock.advance(const Duration(minutes: 29));
    e.tick();
    expect(e.status, FocusStatus.running);
    clock.advance(const Duration(minutes: 2));
    e.tick();
    final s = e.takeCompletedSessions();
    expect(s, hasLength(1));
    expect(s.first.seconds, 30 * 60);
    expect(s.first.completed, isTrue);
    expect(e.status, FocusStatus.idle);
  });

  test('stopping a countdown early logs what was studied', () {
    e.start(target: const Duration(minutes: 60));
    clock.advance(const Duration(minutes: 12));
    e.stop();
    final s = e.takeCompletedSessions();
    expect(s.single.seconds, 12 * 60);
    expect(s.single.completed, isFalse);
  });

  test('free modes survive save and restore', () {
    e.start(target: const Duration(minutes: 45));
    clock.advance(const Duration(minutes: 5));
    final json = e.toJson();
    final e2 = FocusEngine(clock: clock)..restore(json);
    expect(e2.target, const Duration(minutes: 45));
    expect(e2.isStopwatch, isFalse);
    final e3 = FocusEngine(clock: clock);
    e.stop();
    e3.start(stopwatch: true);
    final e4 = FocusEngine(clock: clock)..restore(e3.toJson());
    expect(e4.isStopwatch, isTrue);
  });
}
