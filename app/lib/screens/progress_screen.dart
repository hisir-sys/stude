import 'package:flutter/material.dart';
import 'package:stude_core/stude_core.dart';

import '../state/app_state.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

/// Progress tab: big minutes number, subject pill bars, activity map and
/// weekly usage, following the tracking references.
class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key, required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final now = s.clock.now();
    final log = s.log;
    final total = s.sessions.fold<int>(0, (a, e) => a + e.seconds) ~/ 60;
    final colors = [C.yellow, C.olive, C.cocoa, C.stone, C.pinkText];
    final items = <PillBarItem>[
      for (var i = 0; i < s.roadmap.subjects.length; i++)
        PillBarItem(
          s.roadmap.subjects[i].name,
          s.roadmap.subjects[i].progress,
          colors[i % colors.length],
        ),
    ];

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
        children: [
          Text(s.t('progress'), style: ts(30, w: FontWeight.w600)),
          const SizedBox(height: 14),
          StudeCard(
            color: C.yellow,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$total', style: ts(64, w: FontWeight.w700, h: 1)),
                Text(s.t('minutes_studied'), style: ts(14, c: C.cocoa)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _Stat(s.t('streak'), '${log.currentStreak(now)}'),
                    _Stat(s.t('longest'), '${log.longestStreak}'),
                    _Stat(s.t('best_day'), '${log.bestDayMinutes}'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(s.t('subjects')),
          const SizedBox(height: 10),
          if (items.isNotEmpty)
            StudeCard(child: PillBars(items: items, height: 210)),
          const SizedBox(height: 18),
          SectionHeader(s.t('activity_map')),
          const SizedBox(height: 10),
          StudeCard(
            child: Column(
              children: [
                Heatmap(weeks: log.heatmap(today: now)),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(s.t('less'), style: ts(11, c: C.mute)),
                    const SizedBox(width: 6),
                    for (final c in C.heat)
                      Container(
                        width: 12,
                        height: 12,
                        margin: const EdgeInsets.only(right: 3),
                        decoration: BoxDecoration(
                          color: c,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    const SizedBox(width: 3),
                    Text(s.t('more'), style: ts(11, c: C.mute)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(s.t('weekly_usage')),
          const SizedBox(height: 10),
          StudeCard(
            child: WeeklyBars(
              values: log.weeklyMinutes(now),
              labels: weekdayNames[s.lang] ?? weekdayNames["en"]!,
              unit: s.t('min'),
            ),
          ),
          const SizedBox(height: 22),
          PillButton(label: s.t('start_focus'), onTap: onStart),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: ts(22, w: FontWeight.w700)),
            Text(label, style: ts(12, c: C.cocoa)),
          ],
        ),
      );
}
