import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../data/update_repo.dart';
import '../widgets/subject_picker.dart';
import 'guard_screen.dart';
import 'leaderboard_screen.dart';
import 'notices_screen.dart' show openUrl;

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final e = s.engine.settings;
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(s.t('settings'), style: ts(20, w: FontWeight.w600)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          StudeCard(
            child: Column(
              children: [
                _Slider(
                  label: s.t('focus'),
                  value: e.focus.inMinutes,
                  min: 5,
                  max: 90,
                  onEnd: (v) => s.setTimes(focus: v),
                ),
                _Slider(
                  label: s.t('short_break'),
                  value: e.shortBreak.inMinutes,
                  min: 1,
                  max: 30,
                  onEnd: (v) => s.setTimes(shortBreak: v),
                ),
                _Slider(
                  label: s.t('long_break'),
                  value: e.longBreak.inMinutes,
                  min: 5,
                  max: 60,
                  onEnd: (v) => s.setTimes(longBreak: v),
                ),
                _Slider(
                  label: s.t('sessions'),
                  value: e.sessionsBeforeLongBreak,
                  min: 2,
                  max: 8,
                  onEnd: (v) => s.setTimes(cycle: v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          StudeCard(
            child: _Slider(
              label: s.t('daily_goal'),
              value: s.dailyGoalMinutes,
              min: 30,
              max: 360,
              step: 15,
              onEnd: s.setGoal,
            ),
          ),
          const SizedBox(height: 14),
          StudeCard(
            child: _Slider(
              label: s.t('weekly_goal'),
              value: s.weeklyGoalMinutes,
              min: 60,
              max: 2400,
              step: 30,
              onEnd: s.setWeeklyGoal,
            ),
          ),
          const SizedBox(height: 14),
          StudeCard(
            child: Row(
              children: [
                Expanded(
                    child: Text(s.t('language'),
                        style: ts(15, w: FontWeight.w600))),
                for (final l in const [('en', 'EN'), ('hi', 'हिं')])
                  GestureDetector(
                    onTap: () => s.setLang(l.$1),
                    child: Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(
                        color: s.lang == l.$1 ? C.yellow : C.bg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(l.$2, style: ts(14, w: FontWeight.w700)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          StudeCard(
            child: Row(
              children: [
                Expanded(
                    child: Text(s.t('class_label'),
                        style: ts(15, w: FontWeight.w600))),
                DropdownButton<int>(
                  value: s.classLevel,
                  underline: const SizedBox(),
                  items: [
                    for (final c in const [8, 9, 10, 11, 12])
                      DropdownMenuItem(value: c, child: Text('$c')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      s.completeOnboarding(classLevel: v, stream: s.stream ?? 'science');
                    }
                  },
                ),
              ],
            ),
          ),
          if (s.classLevel >= 11) ...[
            const SizedBox(height: 14),
            StudeCard(
              child: Row(
                children: [
                  Expanded(
                      child: Text(s.t('stream_title'),
                          style: ts(15, w: FontWeight.w600))),
                  DropdownButton<String>(
                    value: s.stream ?? 'science',
                    underline: const SizedBox(),
                    items: [
                      for (final k in const ['science', 'commerce', 'humanities'])
                        DropdownMenuItem(value: k, child: Text(s.t('stream_$k'))),
                    ],
                    onChanged: (v) {
                      if (v != null) s.completeOnboarding(classLevel: s.classLevel, stream: v);
                    },
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          StudeCard(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const LeaderboardScreen())),
              child: Row(
                children: [
                  Expanded(
                      child: Text(s.t('lb_title'), style: ts(15, w: FontWeight.w600))),
                  Text(
                    s.leaderboard.signedIn
                        ? (s.leaderboard.nickname ?? s.t('lb_pick_short'))
                        : s.t('lb_not_joined'),
                    style: ts(15, c: C.mute),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: C.mute),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          StudeCard(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GuardScreen())),
              child: Row(
                children: [
                  Expanded(child: Text(s.t('gs_title'), style: ts(15, w: FontWeight.w600))),
                  Text(
                    s.guardApps.isEmpty ? s.t('gs_off') : '${s.guardApps.length} ${s.t('gs_apps_n')}',
                    style: ts(15, c: C.mute),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: C.mute),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          StudeCard(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: s.pinLock,
              activeColor: C.yellow,
              onChanged: s.setPinLock,
              title: Text(s.t('pin_lock'), style: ts(15, w: FontWeight.w600)),
              subtitle: Text(s.t('pin_lock_sub'), style: ts(12, c: C.mute)),
            ),
          ),
          const SizedBox(height: 14),
          StudeCard(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _pickSubjects(context, s),
              child: Row(
                children: [
                  Expanded(
                      child: Text(s.t('my_subjects'),
                          style: ts(15, w: FontWeight.w600))),
                  Text(
                    s.subjectIds == null ? s.t('all_subjects') : '${s.subjectIds!.length}',
                    style: ts(15, c: C.mute),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: C.mute),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          StudeCard(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: s.examDate ?? DateTime.now().add(const Duration(days: 90)),
                  firstDate: DateTime(2026, 1, 1),
                  lastDate: DateTime(2030, 12, 31),
                );
                if (d != null) s.setExamDate(d);
              },
              child: Row(
                children: [
                  Expanded(
                      child: Text(s.t('exam_date'),
                          style: ts(15, w: FontWeight.w600))),
                  Text(
                    s.examDate == null
                        ? s.t('exam_not_set')
                        : '${s.examDate!.day}/${s.examDate!.month}/${s.examDate!.year}',
                    style: ts(15, c: C.mute),
                  ),
                  if (s.examDate != null)
                    GestureDetector(
                      onTap: () => s.setExamDate(null),
                      child: const Padding(
                        padding: EdgeInsets.only(left: 6),
                        child: Icon(Icons.close_rounded, color: C.mute, size: 20),
                      ),
                    )
                  else
                    const Icon(Icons.chevron_right_rounded, color: C.mute),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          StudeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('upd_title'), style: ts(15, w: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('${s.t('upd_version')} ${s.appVersion} (${s.appBuild})',
                    style: ts(13, c: C.mute)),
                const SizedBox(height: 10),
                if (updateChannel == 'play') ...[
                  Text(s.t('upd_play'), style: ts(13)),
                  const SizedBox(height: 10),
                  PillButton(label: s.t('upd_open_play'), onTap: () => openUrl(playUrl)),
                ] else ...[
                  if (s.updateAvailable) ...[
                    Text('${s.t('upd_available')}: ${s.latest!.version}',
                        style: ts(14, w: FontWeight.w700)),
                    if (s.latest!.notes.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(s.latest!.notes, style: ts(12, c: C.mute)),
                      ),
                    const SizedBox(height: 10),
                    if (s.updateProgress != null) ...[
                      LinearProgressIndicator(
                        value: s.updateProgress! >= 0 ? s.updateProgress : null,
                        color: C.yellow,
                        backgroundColor: C.card,
                      ),
                      const SizedBox(height: 6),
                      Text(s.t('upd_downloading'), style: ts(12, c: C.mute)),
                    ] else
                      PillButton(
                        label: s.t('upd_install'),
                        onTap: s.latest!.apkUrl == null
                            ? () => openUrl(s.latest!.pageUrl)
                            : s.installUpdate,
                      ),
                    if (s.needsInstallPermission)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(s.t('upd_allow'), style: ts(12, c: C.pinkText)),
                      ),
                    if (s.installError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('${s.t('upd_failed')} ${s.installError}',
                            style: ts(12, c: C.pinkText)),
                      ),
                    const SizedBox(height: 8),
                  ] else if (s.updateError != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(s.t('upd_failed'), style: ts(13, c: C.pinkText)),
                    )
                  else if (s.updateChecked)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(s.t('upd_latest'), style: ts(13)),
                    ),
                  PillButton(
                    label: s.checkingUpdate ? s.t('upd_checking') : s.t('upd_check'),
                    onTap: s.checkingUpdate ? null : () => s.checkUpdate(manual: true),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickSubjects(BuildContext context, AppState s) async {
    final list = s.availableSubjects(s.classLevel, s.stream);
    if (list.isEmpty) return;
    final sel = <String>{...?s.subjectIds};
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.bg,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.t('my_subjects'), style: ts(20, w: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(s.t('subjects_sub'), style: ts(13, c: C.mute)),
              const SizedBox(height: 14),
              SubjectPicker(
                subjects: list,
                selected: sel,
                onChanged: (v) => set(() {
                  sel
                    ..clear()
                    ..addAll(v);
                }),
              ),
              const SizedBox(height: 20),
              PillButton(
                label: s.t('save'),
                onTap: () {
                  s.setSubjects(sel.isEmpty ? null : sel);
                  Navigator.of(ctx).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

}

class _Slider extends StatefulWidget {
  const _Slider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onEnd,
    this.step = 1,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final int step;
  final ValueChanged<int> onEnd;

  @override
  State<_Slider> createState() => _SliderState();
}

class _SliderState extends State<_Slider> {
  late double _v = widget.value.toDouble();

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Row(
            children: [
              Expanded(
                  child: Text(widget.label, style: ts(15, w: FontWeight.w600))),
              Text('${_v.round()}', style: ts(15, w: FontWeight.w700)),
            ],
          ),
          Slider(
            value: _v.clamp(widget.min.toDouble(), widget.max.toDouble()),
            min: widget.min.toDouble(),
            max: widget.max.toDouble(),
            divisions: (widget.max - widget.min) ~/ widget.step,
            activeColor: C.yellow,
            inactiveColor: C.sand,
            onChanged: (v) => setState(() => _v = v),
            onChangeEnd: (v) => widget.onEnd(v.round()),
          ),
        ],
      );
}
