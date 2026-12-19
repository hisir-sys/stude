import 'clock.dart';
import 'models.dart';

enum FocusPhase { focus, shortBreak, longBreak }

enum FocusStatus { idle, running, paused }

class FocusSettings {
  const FocusSettings({
    this.focus = const Duration(minutes: 25),
    this.shortBreak = const Duration(minutes: 10),
    this.longBreak = const Duration(minutes: 30),
    this.sessionsBeforeLongBreak = 4,
    this.awayGrace = const Duration(seconds: 20),
    this.minLogged = const Duration(minutes: 1),
  });

  final Duration focus;
  final Duration shortBreak;
  final Duration longBreak;
  final int sessionsBeforeLongBreak;

  /// Leaving the app for less than this is not counted as a distraction.
  final Duration awayGrace;

  /// A session stopped early is only logged if at least this much was credited.
  final Duration minLogged;

  Duration durationOf(FocusPhase p) => switch (p) {
        FocusPhase.focus => focus,
        FocusPhase.shortBreak => shortBreak,
        FocusPhase.longBreak => longBreak,
      };
}

/// The study timer.
///
/// Everything is derived from wall-clock timestamps, never from a counter, so
/// the timer stays right if the app is backgrounded, the phone sleeps, or the
/// process is killed. The UI should call [tick] about once a second, call
/// [appBackgrounded] / [appForegrounded] from lifecycle events, and persist
/// [toJson] whenever the state changes.
///
/// Rules:
/// * Time paused, or away from the app beyond [FocusSettings.awayGrace], is not
///   credited. The timer simply freezes, so "25:00 of focus" means 25 real minutes.
/// * Each away trip longer than the grace period counts as one distraction.
/// * A finished focus block becomes a [StudySession]; the break starts by itself.
/// * Stopping a focus block early logs the credited part (if >= minLogged).
class FocusEngine {
  FocusEngine({required this.clock, this.settings = const FocusSettings()});

  final Clock clock;
  FocusSettings settings;

  FocusPhase _phase = FocusPhase.focus;
  FocusStatus _status = FocusStatus.idle;
  String? _topicId;
  // Free modes: a stopwatch (no end) or a countdown of [_target]. Neither has
  // breaks. With neither set the classic pomodoro cycle runs.
  bool _stopwatch = false;
  Duration? _target;
  DateTime? _phaseStartedAt;
  DateTime? _sessionStartedAt;
  Duration _frozen = Duration.zero;
  DateTime? _pausedAt;
  DateTime? _awayAt;
  int _distractions = 0;
  int _cycleCount = 0;
  final List<StudySession> _pending = [];

  FocusPhase get phase => _phase;
  FocusStatus get status => _status;
  String? get topicId => _topicId;

  /// True while a stopwatch session (count up, no end) is running.
  bool get isStopwatch => _stopwatch;

  /// Length of the running countdown, or null (stopwatch / pomodoro).
  Duration? get target => _target;

  Duration get _focusLength => _target ?? settings.focus;

  /// Distractions in the focus block currently running.
  int get distractions => _distractions;

  /// Focus blocks finished in the current cycle (resets after a long break).
  int get cycleCount => _cycleCount;

  /// While true the UI should hold the student on the focus screen
  /// (block back navigation, request screen pinning, keep the screen awake).
  bool get isLocked => _status != FocusStatus.idle && _phase == FocusPhase.focus;

  /// Credited time in the current phase as of now.
  Duration get phaseElapsed => _elapsedAt(clock.now());

  Duration get phaseRemaining {
    if (_status == FocusStatus.idle) return _focusLength;
    final left = (_phase == FocusPhase.focus ? _focusLength : settings.durationOf(_phase)) - phaseElapsed;
    return left.isNegative ? Duration.zero : left;
  }

  /// Choose what the next focus block is for. Only while idle.
  void selectTopic(String? topicId) {
    if (_status == FocusStatus.idle) _topicId = topicId;
  }

  /// Starts a focus session. With [stopwatch] it counts up until stopped; with
  /// [target] it counts down that long and ends by itself; with neither it is
  /// the classic focus block followed by breaks.
  void start({String? topicId, Duration? target, bool stopwatch = false}) {
    if (_status != FocusStatus.idle) return;
    if (topicId != null) _topicId = topicId;
    _stopwatch = stopwatch;
    _target = stopwatch ? null : target;
    final now = clock.now();
    _awayAt = null;
    _distractions = 0;
    _sessionStartedAt = now;
    _beginPhase(now, FocusPhase.focus);
  }

  void pause() {
    if (_status != FocusStatus.running) return;
    tick();
    if (_status != FocusStatus.running) return;
    _pausedAt = clock.now();
    _status = FocusStatus.paused;
  }

  void resume() {
    if (_status != FocusStatus.paused) return;
    final now = clock.now();
    _frozen += now.difference(_pausedAt!);
    _pausedAt = null;
    _status = FocusStatus.running;
  }

  /// Ends the current phase early. A focus block is logged (as not completed)
  /// if enough was credited. Breaks are just skipped.
  void stop() {
    if (_status == FocusStatus.idle) return;
    tick();
    if (_status == FocusStatus.idle) return;
    final now = clock.now();
    if (_phase == FocusPhase.focus) {
      final credited = _elapsedAt(now);
      if (credited >= settings.minLogged) {
        _pending.add(_makeSession(now, completed: _stopwatch, credited: credited));
      }
    }
    _reset();
  }

  void skipBreak() {
    if (_status != FocusStatus.idle && _phase != FocusPhase.focus) _reset();
  }

  void appBackgrounded() {
    if (_status == FocusStatus.running &&
        _phase == FocusPhase.focus &&
        _awayAt == null) {
      _awayAt = clock.now();
    }
  }

  void appForegrounded() {
    tick();
    final away = _awayAt;
    _awayAt = null;
    if (away == null || _status != FocusStatus.running) return;
    final beyond = clock.now().difference(away) - settings.awayGrace;
    if (beyond > Duration.zero) {
      _frozen += beyond;
      if (_phase == FocusPhase.focus) _distractions++;
    }
  }

  /// Advances the state machine. Safe to call as often as you like.
  void tick() {
    var guard = 0;
    while (_status == FocusStatus.running && guard++ < 16) {
      final now = clock.now();
      if (_stopwatch && _phase == FocusPhase.focus) return;
      final elapsed = _elapsedAt(now);
      final total = _phase == FocusPhase.focus ? _focusLength : settings.durationOf(_phase);
      if (elapsed < total) return;
      _completePhase(now.subtract(elapsed - total));
    }
  }

  /// Sessions finished since the last call. The caller stores them.
  List<StudySession> takeCompletedSessions() {
    final out = List<StudySession>.of(_pending);
    _pending.clear();
    return out;
  }

  Duration _elapsedAt(DateTime t) {
    final start = _phaseStartedAt;
    if (start == null) return Duration.zero;
    var e = (_pausedAt ?? t).difference(start) - _frozen;
    final away = _awayAt;
    if (away != null && _pausedAt == null) {
      final beyond = t.difference(away) - settings.awayGrace;
      if (beyond > Duration.zero) e -= beyond;
    }
    return e.isNegative ? Duration.zero : e;
  }

  void _beginPhase(DateTime at, FocusPhase p) {
    _phase = p;
    _status = FocusStatus.running;
    _phaseStartedAt = at;
    _frozen = Duration.zero;
    _pausedAt = null;
    final away = _awayAt;
    if (away != null && away.isBefore(at)) _awayAt = at;
  }

  void _completePhase(DateTime endedAt) {
    if (_phase == FocusPhase.focus) {
      _pending.add(
        _makeSession(endedAt, completed: true, credited: _focusLength),
      );
      if (_target != null) {
        // A custom countdown ends the session: no breaks.
        _reset();
        return;
      }
      _distractions = 0;
      _sessionStartedAt = null;
      _cycleCount++;
      final isLong = _cycleCount >= settings.sessionsBeforeLongBreak;
      if (isLong) _cycleCount = 0;
      _beginPhase(
        endedAt,
        isLong ? FocusPhase.longBreak : FocusPhase.shortBreak,
      );
    } else {
      _reset();
    }
  }

  StudySession _makeSession(
    DateTime endedAt, {
    required bool completed,
    required Duration credited,
  }) =>
      StudySession(
        topicId: _topicId,
        startedAt: _sessionStartedAt ?? endedAt.subtract(credited),
        endedAt: endedAt,
        seconds: credited.inSeconds,
        completed: completed,
        distractions: _distractions,
      );

  void _reset() {
    _phase = FocusPhase.focus;
    _status = FocusStatus.idle;
    _stopwatch = false;
    _target = null;
    _phaseStartedAt = null;
    _sessionStartedAt = null;
    _frozen = Duration.zero;
    _pausedAt = null;
    _awayAt = null;
    _distractions = 0;
  }

  Map<String, dynamic> toJson() => {
        'phase': _phase.name,
        'status': _status.name,
        'topicId': _topicId,
        'stopwatch': _stopwatch,
        'targetMs': _target?.inMilliseconds,
        'phaseStartedAt': _phaseStartedAt?.millisecondsSinceEpoch,
        'sessionStartedAt': _sessionStartedAt?.millisecondsSinceEpoch,
        'frozenMs': _frozen.inMilliseconds,
        'pausedAt': _pausedAt?.millisecondsSinceEpoch,
        'awayAt': _awayAt?.millisecondsSinceEpoch,
        'distractions': _distractions,
        'cycleCount': _cycleCount,
        'savedAt': clock.now().millisecondsSinceEpoch,
        'pending': [for (final s in _pending) s.toJson()],
      };

  /// Loads a saved state. If the app was killed mid-focus, the time since the
  /// save counts as time away; call [appForegrounded] right after restoring.
  void restore(Map<String, dynamic> j) {
    DateTime? dt(Object? v) =>
        v == null ? null : DateTime.fromMillisecondsSinceEpoch(v as int);
    _phase = FocusPhase.values.byName(j['phase'] as String);
    _status = FocusStatus.values.byName(j['status'] as String);
    _topicId = j['topicId'] as String?;
    _stopwatch = (j['stopwatch'] as bool?) ?? false;
    final tm = j['targetMs'] as int?;
    _target = tm == null ? null : Duration(milliseconds: tm);
    _phaseStartedAt = dt(j['phaseStartedAt']);
    _sessionStartedAt = dt(j['sessionStartedAt']);
    _frozen = Duration(milliseconds: (j['frozenMs'] as int?) ?? 0);
    _pausedAt = dt(j['pausedAt']);
    _awayAt = dt(j['awayAt']);
    _distractions = (j['distractions'] as int?) ?? 0;
    _cycleCount = (j['cycleCount'] as int?) ?? 0;
    _pending
      ..clear()
      ..addAll([
        for (final s in (j['pending'] as List? ?? const []))
          StudySession.fromJson(Map<String, dynamic>.from(s as Map)),
      ]);
    final saved = dt(j['savedAt']);
    if (_status == FocusStatus.running &&
        _phase == FocusPhase.focus &&
        _awayAt == null &&
        saved != null) {
      _awayAt = saved;
    }
  }
}
