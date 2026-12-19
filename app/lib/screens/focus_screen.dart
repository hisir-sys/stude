
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stude_core/stude_core.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dumpy.dart';

/// Android screen pinning. The native side is described in docs/ANDROID_LOCK.md.
/// If it is not wired up the call is ignored and the rest of the lock still works.
class ScreenLock {
  static const _channel = MethodChannel('stude/lock');

  static Future<void> set(bool locked) async {
    try {
      await _channel.invokeMethod<void>(locked ? 'lock' : 'unlock');
    } catch (_) {}
    try {
      if (locked) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {}
  }
}

/// Opens the focus screen for a running session.
void openFocus(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const FocusScreen(),
    ),
  );
}

/// The big "+" button: resume the running session, or choose how to study.
Future<void> startFlow(BuildContext context) async {
  final s = AppScope.read(context);
  if (s.engine.status != FocusStatus.idle) {
    openFocus(context);
    return;
  }
  final result = await showModalBottomSheet<_Mode>(
    context: context,
    isScrollControlled: true,
    backgroundColor: C.bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    builder: (_) => const _ModePicker(),
  );
  if (result == null || !context.mounted) return;
  s.startFocus(
    stopwatch: result.target == null,
    target: result.target,
  );
  openFocus(context);
}

/// null target = stopwatch.
class _Mode {
  const _Mode(this.target);
  final Duration? target;
}

class _ModePicker extends StatefulWidget {
  const _ModePicker();

  @override
  State<_ModePicker> createState() => _ModePickerState();
}

class _ModePickerState extends State<_ModePicker> {
  int _minutes = 30;
  final _custom = TextEditingController();

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 28 + inset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(color: C.sand, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 18),
          Text(s.t('study_how'), style: ts(26, w: FontWeight.w700)),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () => Navigator.of(context).pop(const _Mode(null)),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: C.yellow, borderRadius: BorderRadius.circular(28)),
              child: Row(children: [
                const Icon(Icons.timer_outlined, size: 30),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.t('stopwatch'), style: ts(18, w: FontWeight.w700)),
                    Text(s.t('stopwatch_sub'), style: ts(13, c: C.ink.withOpacity(0.65))),
                  ]),
                ),
                const Icon(Icons.play_circle_fill_rounded, size: 34),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(28)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.t('timer'), style: ts(18, w: FontWeight.w700)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in const [30, 60])
                  ChoiceChip(
                    label: Text('$m ${s.t('min')}', style: ts(14, w: FontWeight.w600)),
                    selected: _minutes == m && _custom.text.isEmpty,
                    selectedColor: C.yellow,
                    onSelected: (_) => setState(() {
                      _minutes = m;
                      _custom.clear();
                    }),
                  ),
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _custom,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: s.t('custom_min'),
                      suffixText: s.t('min'),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              PillButton(
                label: s.t('start_timer'),
                onTap: () {
                  final c = int.tryParse(_custom.text);
                  final m = (c != null && c > 0) ? c : _minutes;
                  Navigator.of(context).pop(_Mode(Duration(minutes: m.clamp(1, 600))));
                },
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

class FocusScreen extends StatefulWidget {
  const FocusScreen({super.key});

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  bool _closing = false;
  bool _lockApplied = false;

  void _syncLock(bool locked) {
    if (locked == _lockApplied) return;
    _lockApplied = locked;
    ScreenLock.set(locked);
  }

  @override
  void dispose() {
    if (_lockApplied) ScreenLock.set(false);
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  Future<void> _finishEarly(AppState s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        title: Text(s.t('finish_title'), style: ts(20, w: FontWeight.w700)),
        content: Text(s.t('finish_body'), style: ts(14, w: FontWeight.w500)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.t('keep_going'), style: ts(14, w: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.t('finish'), style: ts(14, c: C.coral)),
          ),
        ],
      ),
    );
    if (ok == true) s.stopFocus();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final e = s.engine;
    final locked = e.isLocked;
    final onBreak = e.phase != FocusPhase.focus;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncLock(locked);
      if (e.status == FocusStatus.idle && !_closing) {
        _closing = true;
        if (Navigator.of(context).canPop()) Navigator.of(context).pop();
      }
    });

    final shown = e.isStopwatch ? e.phaseElapsed : e.phaseRemaining;
    final h = shown.inHours;
    final timer = h > 0
        ? '$h:${_two(shown.inMinutes.remainder(60))}:${_two(shown.inSeconds.remainder(60))}'
        : '${_two(shown.inMinutes)}:${_two(shown.inSeconds.remainder(60))}';
    final running = e.status == FocusStatus.running;
    final dumpy = s.dumpy;

    return PopScope(
      canPop: !locked,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && locked) {
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(SnackBar(content: Text(s.t('cant_leave'))));
        }
      },
      child: Scaffold(
        backgroundColor: onBreak ? C.peach : C.warmWhite,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 30),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (locked)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: C.ink,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lock_rounded,
                              color: Colors.white, size: 14),
                          const SizedBox(width: 6),
                          Text(
                            s.t('focus_lock'),
                            style: ts(12, c: Colors.white),
                          ),
                        ],
                      ),
                    )
                  else
                    const SizedBox(),
                  if (!onBreak)
                    Text(
                      '${s.t('distractions')}: ${e.distractions}',
                      style: ts(12.5, w: FontWeight.w500, c: C.mute),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Center(child: Dumpy(mood: dumpy.mood, size: 210)),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    s.dumpyLine,
                    textAlign: TextAlign.center,
                    style: ts(14, w: FontWeight.w500, c: C.ink.withOpacity(0.7)),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  timer,
                  style: TextStyle(
                    fontSize: h > 0 ? 64 : 88,
                    fontWeight: FontWeight.w800,
                    color: C.ink,
                    fontFeatures: [FontFeature.tabularFigures()],
                    letterSpacing: -2,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const SizedBox(height: 26),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _RoundBtn(
                    icon: onBreak ? Icons.skip_next_rounded : Icons.flag_outlined,
                    size: 60,
                    onTap: onBreak ? s.skipBreak : () => _finishEarly(s),
                  ),
                  const SizedBox(width: 26),
                  _RoundBtn(
                    icon: running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 88,
                    filled: true,
                    onTap: running ? s.pause : s.resume,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  onBreak
                      ? s.t('skip_break')
                      : (running ? s.t('pause') : s.t('resume')),
                  style: ts(12.5, w: FontWeight.w500, c: C.mute),
                ),
              ),
              const SizedBox(height: 22),
              StudeCard(
                color: Colors.white.withOpacity(0.7),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(s.t('today_total'), style: ts(14, c: C.mute)),
                    Text(
                      '${s.todayMinutes} ${s.t('min')}',
                      style: ts(18, w: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn({
    required this.icon,
    required this.size,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final double size;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? C.ink : Colors.transparent,
            border: filled ? null : Border.all(color: C.ink.withOpacity(0.25), width: 2),
          ),
          child: Icon(icon, color: filled ? Colors.white : C.ink, size: size * 0.5),
        ),
      );
}

/// Shows the current chapter's topics so the student sees where they are.
