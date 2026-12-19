import 'package:flutter/material.dart';
import 'package:stude_core/stude_core.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Builds a study plan only when asked, from the minutes per day the student
/// picks and the exam date. Nothing is computed in the background.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  double _minutes = 120;
  StudyPlan? _plan;
  ExamScope? _scope;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final plan = _plan;
    final names = {for (final x in s.roadmap.subjects) x.id: x.name};
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(s.t('plan'), style: ts(20, w: FontWeight.w600)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          StudeCard(
            child: Column(
              children: [
                Row(children: [
                  Expanded(
                      child: Text(s.t('plan_per_day'),
                          style: ts(15, w: FontWeight.w600))),
                  Text('${_minutes.round()}', style: ts(16, w: FontWeight.w700)),
                ]),
                Slider(
                  value: _minutes,
                  min: 30,
                  max: 360,
                  divisions: 22,
                  activeColor: C.yellow,
                  inactiveColor: C.sand,
                  onChanged: (v) => setState(() => _minutes = v),
                ),
                if (s.scopes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Wrap(spacing: 8, children: [
                      ChoiceChip(
                        label: Text(s.t('plan_all')),
                        selected: _scope == null,
                        onSelected: (_) => setState(() => _scope = null),
                      ),
                      for (final x in s.scopes)
                        ChoiceChip(
                          label: Text(x.name),
                          selected: _scope?.id == x.id,
                          onSelected: (_) => setState(() => _scope = x),
                        ),
                    ]),
                  ),
                PillButton(
                  label: s.t('plan_make'),
                  onTap: () => setState(() {
                    _plan = const StudyPlanner().plan(
                      roadmap: s.roadmapFor(_scope),
                      examDates: {
                        for (final x in s.roadmap.subjects)
                          x.id: s.examDate ?? s.clock.now().add(const Duration(days: 60))
                      },
                      today: s.clock.now(),
                      minutesPerDay: _minutes.round(),
                    );
                  }),
                ),
              ],
            ),
          ),
          if (s.examDate == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(s.t('plan_no_exam'), style: ts(12, c: C.mute)),
            ),
          const SizedBox(height: 14),
          if (plan == null)
            Text(s.t('plan_empty'), style: ts(13, c: C.mute))
          else ...[
            if (plan.overloaded)
              Container(
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: C.pink,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(s.t('plan_overload'),
                    style: ts(13, w: FontWeight.w600, c: C.pinkText)),
              ),
            for (final day in plan.days.take(14))
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${day.date.day}/${day.date.month}  ·  ${day.minutes} ${s.t('min')}',
                      style: ts(14, w: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    for (final sl in day.slices)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          '${sl.minutes} ${s.t('min')}  ·  ${names[sl.subjectId] ?? ''}'
                          '${sl.isRevision ? '  ·  ${s.t('plan_revision')}' : ''}',
                          style: ts(13, c: C.stone),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
