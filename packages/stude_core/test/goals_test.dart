import 'package:stude_core/stude_core.dart';
import 'package:test/test.dart';

void main() {
  GoalProgress g(int today, int week) =>
      GoalProgress(today: today, week: week, dayGoal: 120, weekGoal: 600);

  test('levels follow the goals', () {
    expect(g(0, 0).level, 0);
    expect(g(10, 10).level, 1);
    expect(g(60, 60).level, 2);
    expect(g(120, 300).level, 3);
    expect(g(130, 600).level, 4);
  });

  test('shares are capped and the minutes left never go below zero', () {
    expect(g(240, 1200).dayShare, 1.0);
    expect(g(240, 1200).dayLeft, 0);
    expect(g(30, 0).dayLeft, 90);
    expect(const GoalProgress(today: 5, week: 5, dayGoal: 0, weekGoal: 0).dayShare, 0);
  });
}
