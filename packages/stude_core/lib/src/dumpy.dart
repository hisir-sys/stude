import 'focus_engine.dart';

/// Dumpy's faces. The UI maps each mood to a colour and a face drawing.
enum DumpyMood {
  normal,
  excited,
  focused,
  happy,
  proud,
  surprised,
  tired,
  sleepy,
  worried,
  grumpy,
  sad,
  stressed,
}

/// A mood plus a message key. The app looks the key up in its English and
/// Hindi strings, so no user-facing text lives in the core.
class DumpyState {
  const DumpyState(this.mood, this.messageKey);

  final DumpyMood mood;
  final String messageKey;

  @override
  String toString() => 'DumpyState($mood, $messageKey)';
}

/// Everything Dumpy looks at to decide how he feels.
class DumpyContext {
  const DumpyContext({
    required this.now,
    this.status = FocusStatus.idle,
    this.phase = FocusPhase.focus,
    this.sessionSeconds = 0,
    this.sessionDistractions = 0,
    this.todayMinutes = 0,
    this.dailyGoalMinutes = 120,
    this.daysSinceLastStudy,
    this.daysToNextExam,
    this.progress,
    this.expectedProgress,
    this.justFinishedSession = false,
    this.justSetRecord = false,
  });

  final DateTime now;
  final FocusStatus status;
  final FocusPhase phase;
  final int sessionSeconds;
  final int sessionDistractions;
  final int todayMinutes;
  final int dailyGoalMinutes;

  /// Null means the student has never studied in the app.
  final int? daysSinceLastStudy;
  final int? daysToNextExam;

  /// Syllabus done so far, 0..1.
  final double? progress;

  /// Where the student should be by now, 0..1. See [expectedProgress].
  final double? expectedProgress;
  final bool justFinishedSession;
  final bool justSetRecord;
}

/// Where a student should be if they covered the syllabus evenly.
double expectedProgress({
  required DateTime from,
  required DateTime today,
  required DateTime exam,
}) {
  final total = exam.difference(from).inDays;
  if (total <= 0) return 1;
  final done = today.difference(from).inDays;
  final v = done / total;
  return v < 0 ? 0 : (v > 1 ? 1 : v);
}

/// Picks Dumpy's mood. Pure and deterministic; rules run top to bottom.
DumpyState decideDumpy(DumpyContext c) {
  final hour = c.now.hour;
  final lateNight = hour >= 23 || hour < 5;

  if (c.status != FocusStatus.idle) {
    if (c.phase != FocusPhase.focus) {
      return const DumpyState(DumpyMood.happy, 'on_break');
    }
    if (c.status == FocusStatus.paused) {
      return const DumpyState(DumpyMood.tired, 'paused');
    }
    if (c.sessionDistractions >= 2) {
      return const DumpyState(DumpyMood.grumpy, 'distracted_many');
    }
    if (c.sessionDistractions == 1) {
      return const DumpyState(DumpyMood.worried, 'distracted_once');
    }
    if (lateNight) {
      return const DumpyState(DumpyMood.focused, 'focus_late');
    }
    if (c.sessionSeconds >= 20 * 60) {
      return const DumpyState(DumpyMood.focused, 'deep_focus');
    }
    return const DumpyState(DumpyMood.focused, 'focus_start');
  }

  if (c.justSetRecord) {
    return const DumpyState(DumpyMood.surprised, 'new_record');
  }
  if (c.justFinishedSession) {
    return const DumpyState(DumpyMood.proud, 'session_done');
  }
  if (c.daysSinceLastStudy == null) {
    return const DumpyState(DumpyMood.excited, 'hello_first');
  }
  if (lateNight) {
    return const DumpyState(DumpyMood.sleepy, 'go_sleep');
  }

  final exam = c.daysToNextExam;
  final p = c.progress;
  final e = c.expectedProgress;
  if (exam != null && exam <= 14 && p != null && e != null && p < e - 0.15) {
    return const DumpyState(DumpyMood.stressed, 'exam_behind');
  }

  final gap = c.daysSinceLastStudy!;
  if (gap >= 3) return const DumpyState(DumpyMood.sad, 'miss_you');
  if (gap == 2) return const DumpyState(DumpyMood.worried, 'where_were_you');

  if (c.dailyGoalMinutes > 0 && c.todayMinutes >= c.dailyGoalMinutes) {
    return const DumpyState(DumpyMood.proud, 'goal_met');
  }
  if (c.todayMinutes > 0) {
    return const DumpyState(DumpyMood.happy, 'good_going');
  }
  if (hour >= 5 && hour < 10) {
    return const DumpyState(DumpyMood.excited, 'good_morning');
  }
  return const DumpyState(DumpyMood.normal, 'ready');
}
