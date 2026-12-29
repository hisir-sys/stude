import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dumpy.dart';
import '../widgets/goal_card.dart';
import '../widgets/test_chart.dart';

/// Dark stats tab, modelled on the folders reference: four coloured folder
/// cards, a yearly curve and stacked folders for the highest-mark chapters.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final now = s.clock.now();
    final pct = s.topicsTotal == 0 ? 0 : (s.topicsDone * 100 / s.topicsTotal).round();

    return Container(
      color: C.night,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.t('stats_hello'),
                          style: ts(30, w: FontWeight.w600, c: Colors.white)),
                      Text(s.t('welcome_back'),
                          style: ts(13, c: Colors.white54)),
                    ],
                  ),
                ),
                Dumpy(mood: s.dumpy.mood, size: 52, animate: false),
              ],
            ),
            const SizedBox(height: 20),
            const GoalCard(),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.05,
              children: [
                FolderCard(
                  color: C.lime,
                  icon: Icons.menu_book_rounded,
                  value: '$pct%',
                  label: s.t('syllabus'),
                ),
                FolderCard(
                  color: C.mint,
                  icon: Icons.local_fire_department_rounded,
                  value: '${s.log.currentStreak(now)}',
                  label: s.t('day_streak'),
                ),
                FolderCard(
                  color: C.coral,
                  icon: Icons.timer_rounded,
                  value: '${s.todayMinutes}',
                  label: s.t('today_min'),
                ),
                FolderCard(
                  color: C.teal,
                  icon: Icons.event_rounded,
                  value: s.daysToExam == null ? '–' : '${s.daysToExam! < 0 ? 0 : s.daysToExam}',
                  label: s.t('days_to_exam'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const TestChart(),
          ],
        ),
      ),
    );
  }
}
