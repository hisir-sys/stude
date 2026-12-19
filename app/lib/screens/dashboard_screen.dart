import 'package:flutter/material.dart';
import 'package:stude_core/stude_core.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/dumpy.dart';

/// Dark stats tab, modelled on the folders reference: four coloured folder
/// cards, a yearly curve and stacked folders for the highest-mark chapters.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final now = s.clock.now();
    final pct = s.topicsTotal == 0 ? 0 : (s.topicsDone * 100 / s.topicsTotal).round();
    final points = effortVsMarks(s.roadmap)
      ..sort((a, b) => b.marks.compareTo(a.marks));
    final top = points.take(5).toList();
    const folderColors = [C.lime, C.mint, C.coral, C.teal, C.lilac];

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
                      Text('${s.t('stats_hello')} 👋',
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
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: C.night2,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.t('study_this_year'),
                      style: ts(16, w: FontWeight.w600, c: Colors.white)),
                  const SizedBox(height: 12),
                  CurveChart(
                    values: s.weeklyTotals(12),
                    dark: true,
                    unit: s.t('min'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: C.night2,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.t('effort_chart'),
                      style: ts(16, w: FontWeight.w600, c: Colors.white)),
                  const SizedBox(height: 4),
                  Text(s.t('chart_hint'), style: ts(11, c: Colors.white54)),
                  const SizedBox(height: 12),
                  EffortScatter(points: points),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text(s.t('where_marks'),
                style: ts(16, w: FontWeight.w600, c: Colors.white)),
            const SizedBox(height: 12),
            for (var i = 0; i < top.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  color: folderColors[i % folderColors.length],
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(top[i].name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ts(15, w: FontWeight.w700)),
                          Text(
                            '${top[i].marks.toStringAsFixed(0)} ${s.t('marks')}'
                            '  ·  ${s.t('effort')} ${top[i].effort}/5',
                            style: ts(12, c: C.ink.withOpacity(0.65)),
                          ),
                        ],
                      ),
                    ),
                    Text('${(top[i].progress * 100).round()}% ${s.t('done_pct')}',
                        style: ts(12, w: FontWeight.w700)),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            Text(s.t(s.realContent ? 'marks_note' : 'sample_note'),
                style: ts(11, c: Colors.white38)),
          ],
        ),
      ),
    );
  }
}
