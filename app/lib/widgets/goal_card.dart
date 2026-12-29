import 'package:flutter/material.dart';
import 'package:stude_core/stude_core.dart';

import '../screens/settings_screen.dart';
import '../state/app_state.dart';
import '../theme.dart';
import 'dumpy.dart';

/// Today and this week against the goals, with Dumpy reacting to progress.
/// Goals are changed in Settings; tapping the card opens it.
class GoalCard extends StatelessWidget {
  const GoalCard({super.key});

  static const _moods = [
    DumpyMood.sleepy,
    DumpyMood.focused,
    DumpyMood.excited,
    DumpyMood.happy,
    DumpyMood.proud,
  ];

  Widget _bar(String label, int value, int goal, double share, Color color) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(label, style: ts(12.5, c: Colors.white70))),
            Text('$value / $goal', style: ts(12.5, c: Colors.white, w: FontWeight.w600)),
          ]),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: share,
              minHeight: 8,
              backgroundColor: Colors.white12,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final g = s.goalProgress;
    final streak = s.log.currentStreak(s.clock.now());
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: C.night2, borderRadius: BorderRadius.circular(26)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Dumpy(mood: _moods[g.level], size: 64, animate: false),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.t('goal_title'), style: ts(12, c: Colors.white54)),
                  const SizedBox(height: 2),
                  Text(s.t('goal_msg_${g.level}'), style: ts(16, c: Colors.white, w: FontWeight.w600)),
                  if (!g.dayDone) Text('${g.dayLeft} ${s.t('goal_left')}', style: ts(12.5, c: Colors.white54)),
                ]),
              ),
              Column(children: [
                const Icon(Icons.local_fire_department_rounded, color: C.coral),
                Text('$streak', style: ts(16, c: Colors.white, w: FontWeight.w700)),
              ]),
            ]),
            const SizedBox(height: 16),
            _bar(s.t('goal_today'), g.today, g.dayGoal, g.dayShare, C.lime),
            const SizedBox(height: 10),
            _bar(s.t('goal_week'), g.week, g.weekGoal, g.weekShare, C.teal),
          ],
        ),
      ),
    );
  }
}
