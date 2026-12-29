/// How the student is doing against the daily and weekly study goals.
class GoalProgress {
  const GoalProgress({
    required this.today,
    required this.week,
    required this.dayGoal,
    required this.weekGoal,
  });

  /// Minutes studied today and so far this week (Monday to today).
  final int today;
  final int week;
  final int dayGoal;
  final int weekGoal;

  double get dayShare => dayGoal <= 0 ? 0 : (today / dayGoal).clamp(0.0, 1.0);
  double get weekShare => weekGoal <= 0 ? 0 : (week / weekGoal).clamp(0.0, 1.0);
  bool get dayDone => dayGoal > 0 && today >= dayGoal;
  bool get weekDone => weekGoal > 0 && week >= weekGoal;

  /// Minutes still to study today, 0 once the goal is reached.
  int get dayLeft => dayGoal > today ? dayGoal - today : 0;

  /// 0 nothing yet, 1 started, 2 past half, 3 daily goal reached,
  /// 4 daily and weekly goals both reached.
  int get level {
    if (dayDone && weekDone) return 4;
    if (dayDone) return 3;
    if (dayShare >= 0.5) return 2;
    if (today > 0) return 1;
    return 0;
  }
}
