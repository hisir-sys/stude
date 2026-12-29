import 'package:flutter/material.dart';

import '../data/focus_bridge.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'app_picker_screen.dart';

/// Focus guard: block chosen apps during focus sessions, pause before opening
/// them, and lock them in study hours before the exam.
class GuardScreen extends StatefulWidget {
  const GuardScreen({super.key});

  @override
  State<GuardScreen> createState() => _GuardScreenState();
}

class _GuardScreenState extends State<GuardScreen> with WidgetsBindingObserver {
  ({bool usage, bool overlay}) _p = (usage: false, overlay: false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final p = await FocusBridge.guardPerms();
    if (!mounted) return;
    final newlyOk = p.usage && p.overlay && !(_p.usage && _p.overlay);
    setState(() => _p = p);
    // permissions just granted: let the guard start
    if (newlyOk) AppScope.read(context).setGuard();
  }

  Widget _perm(AppState s, String title, String sub, bool ok, VoidCallback onAllow) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded, color: ok ? C.olive : C.pinkText),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: ts(15, w: FontWeight.w600)),
              Text(sub, style: ts(12, c: C.mute)),
            ]),
          ),
          if (ok)
            Text(s.t('gs_on'), style: ts(13, c: C.mute))
          else
            TextButton(onPressed: onAllow, child: Text(s.t('gs_allow'), style: ts(14, w: FontWeight.w700))),
        ]),
      );

  Widget _hours(AppState s, String label, int value, ValueChanged<int> on) => Expanded(
        child: DropdownButtonFormField<int>(
          value: value,
          decoration: InputDecoration(labelText: label),
          items: [
            for (var h = 0; h < 24; h++) DropdownMenuItem(value: h, child: Text('${h.toString().padLeft(2, '0')}:00')),
          ],
          onChanged: (v) {
            if (v != null) on(v);
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final noExam = s.examDate == null;
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(s.t('gs_title'), style: ts(20, w: FontWeight.w600)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Text(s.t('gs_intro'), style: ts(13, c: C.mute)),
          const SizedBox(height: 14),
          if (!(_p.usage && _p.overlay)) ...[
            StudeCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('gs_perm_title'), style: ts(15, w: FontWeight.w700)),
                const SizedBox(height: 6),
                _perm(s, s.t('gs_usage'), s.t('gs_usage_sub'), _p.usage, FocusBridge.openUsageSettings),
                _perm(s, s.t('gs_overlay'), s.t('gs_overlay_sub'), _p.overlay, FocusBridge.openOverlaySettings),
              ]),
            ),
            const SizedBox(height: 14),
          ],
          StudeCard(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AppPickerScreen())),
              child: Row(children: [
                Expanded(child: Text(s.t('gs_apps'), style: ts(15, w: FontWeight.w600))),
                Text(s.guardApps.isEmpty ? s.t('gs_off') : '${s.guardApps.length} ${s.t('gs_apps_n')}', style: ts(15, c: C.mute)),
                const Icon(Icons.chevron_right_rounded, color: C.mute),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          StudeCard(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: s.guardSession,
              activeColor: C.yellow,
              onChanged: (v) => s.setGuard(session: v),
              title: Text(s.t('gs_session'), style: ts(15, w: FontWeight.w600)),
              subtitle: Text(s.t('gs_session_info'), style: ts(12, c: C.mute)),
            ),
          ),
          const SizedBox(height: 14),
          StudeCard(
            child: Column(children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: s.guardPause,
                activeColor: C.yellow,
                onChanged: (v) => s.setGuard(pause: v),
                title: Text(s.t('gs_pause'), style: ts(15, w: FontWeight.w600)),
                subtitle: Text(s.t('gs_pause_info'), style: ts(12, c: C.mute)),
              ),
              if (s.guardPause)
                Row(children: [
                  Expanded(child: Text(s.t('gs_pause_len'), style: ts(13, c: C.mute))),
                  for (final n in const [5, 10, 20])
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: ChoiceChip(
                        label: Text('$n'),
                        selected: s.guardPauseSecs == n,
                        selectedColor: C.yellow,
                        onSelected: (_) => s.setGuard(pauseSecs: n),
                      ),
                    ),
                ]),
            ]),
          ),
          const SizedBox(height: 14),
          StudeCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: s.examLock && !noExam,
                activeColor: C.yellow,
                onChanged: noExam ? null : (v) => s.setGuard(exam: v),
                title: Text(s.t('gs_exam'), style: ts(15, w: FontWeight.w600)),
                subtitle: Text(noExam ? s.t('gs_exam_need') : s.t('gs_exam_info'), style: ts(12, c: C.mute)),
              ),
              if (s.examLock && !noExam) ...[
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(child: Text(s.t('gs_exam_days'), style: ts(13, c: C.mute))),
                  Text('${s.examLockDays}', style: ts(15, w: FontWeight.w700)),
                ]),
                Slider(
                  value: s.examLockDays.toDouble(),
                  min: 7,
                  max: 90,
                  divisions: 83,
                  activeColor: C.yellow,
                  inactiveColor: C.sand,
                  onChanged: (v) => s.setGuard(days: v.round()),
                ),
                Text(s.t('gs_hours'), style: ts(13, c: C.mute)),
                const SizedBox(height: 4),
                Row(children: [
                  _hours(s, s.t('gs_from'), s.lockFrom, (v) => s.setGuard(from: v)),
                  const SizedBox(width: 12),
                  _hours(s, s.t('gs_to'), s.lockTo, (v) => s.setGuard(to: v)),
                ]),
              ],
            ]),
          ),
          const SizedBox(height: 14),
          Text(s.t('gs_note'), style: ts(12, c: C.mute)),
        ],
      ),
    );
  }
}
