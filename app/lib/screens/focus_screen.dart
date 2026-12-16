import 'dart:ui' show FontFeature;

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

/// The big "+" button: resume the running session, or pick a topic and start.
Future<void> startFlow(BuildContext context) async {
  final s = AppScope.read(context);
  if (s.engine.status != FocusStatus.idle) {
    openFocus(context);
    return;
  }
  final result = await showModalBottomSheet<_Pick>(
    context: context,
    isScrollControlled: true,
    backgroundColor: C.bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    builder: (_) => const _TopicPicker(),
  );
  if (result == null || !context.mounted) return;
  s.startFocus(topicId: result.topicId);
  openFocus(context);
}

/// Start a session on a specific topic (from the roadmap).
void startOnTopic(BuildContext context, String topicId) {
  final s = AppScope.read(context);
  if (s.engine.status == FocusStatus.idle) {
    s.startFocus(topicId: topicId);
  }
  openFocus(context);
}

class _Pick {
  const _Pick(this.topicId);
  final String? topicId;
}

class _TopicPicker extends StatelessWidget {
  const _TopicPicker();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final sg = s.suggested;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: C.mute.withOpacity(0.4),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(s.t('pick_topic'), style: ts(24, w: FontWeight.w700)),
          const SizedBox(height: 16),
          if (sg != null)
            _PickTile(
              color: C.yellowSoft,
              title: sg.topic.title,
              sub: '${sg.subject.name} · ${sg.chapter.name}',
              badge: s.t('suggested'),
              onTap: () => Navigator.pop(context, _Pick(sg.topic.id)),
            ),
          const SizedBox(height: 10),
          _PickTile(
            color: const Color(0xFFE3DCCB),
            title: s.t('free_study'),
            sub: '',
            onTap: () => Navigator.pop(context, const _Pick(null)),
          ),
          for (final sub in s.roadmap.subjects)
            for (final c in sub.chapters)
              if (c.topics.any((t) => t.status.progress < 1)) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 18, bottom: 8),
                  child: Text(
                    '${sub.name} · ${c.name}',
                    style: ts(13, c: C.mute),
                  ),
                ),
                for (final t in c.topics)
                  if (t.status.progress < 1)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _PickTile(
                        color: C.card,
                        title: t.title,
                        sub: '',
                        onTap: () => Navigator.pop(context, _Pick(t.id)),
                      ),
                    ),
              ],
        ],
      ),
    );
  }
}

class _PickTile extends StatelessWidget {
  const _PickTile({
    required this.color,
    required this.title,
    required this.sub,
    required this.onTap,
    this.badge,
  });

  final Color color;
  final String title;
  final String sub;
  final String? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (badge != null)
                      Text(badge!, style: ts(11.5, w: FontWeight.w500, c: C.ink.withOpacity(0.55))),
                    Text(title, style: ts(16, w: FontWeight.w700)),
                    if (sub.isNotEmpty)
                      Text(sub, style: ts(12.5, w: FontWeight.w500, c: C.ink.withOpacity(0.6))),
                  ],
                ),
              ),
              const Icon(Icons.play_circle_fill_rounded, size: 30, color: C.ink),
            ],
          ),
        ),
      );
}

/// The locked study screen, modelled on the pomodoro reference: big timer,
/// session dots, round controls. Dumpy replaces the mascot, and the roadmap
/// of the current chapter stays visible underneath.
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

    final rem = e.phaseRemaining;
    final timer = '${_two(rem.inMinutes)}:${_two(rem.inSeconds.remainder(60))}';
    final running = e.status == FocusStatus.running;
    final dumpy = s.dumpy;
    final ref = e.topicId == null ? null : s.roadmap.findTopic(e.topicId!);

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
                  style: const TextStyle(
                    fontSize: 88,
                    fontWeight: FontWeight.w800,
                    color: C.ink,
                    fontFeatures: [FontFeature.tabularFigures()],
                    letterSpacing: -2,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < e.settings.sessionsBeforeLongBreak; i++)
                    _SessionDot(
                      state: i < e.cycleCount
                          ? 2
                          : (i == e.cycleCount && !onBreak ? 1 : 0),
                    ),
                ],
              ),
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
              _RoadmapStrip(ref: ref),
              const SizedBox(height: 12),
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

class _SessionDot extends StatelessWidget {
  const _SessionDot({required this.state});

  /// 0 = pending, 1 = in progress, 2 = done
  final int state;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: state == 2 ? C.heat[3] : Colors.transparent,
            border: Border.all(color: C.heat[3], width: 2),
          ),
          child: state == 1
              ? Align(
                  alignment: Alignment.centerLeft,
                  child: ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: 0.5,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: const BoxDecoration(
                          color: C.heat[3],
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                )
              : null,
        ),
      );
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
class _RoadmapStrip extends StatelessWidget {
  const _RoadmapStrip({required this.ref});

  final TopicRef? ref;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final r = ref;
    return StudeCard(
      color: Colors.white.withOpacity(0.7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.t('your_roadmap'), style: ts(12.5, w: FontWeight.w500, c: C.mute)),
          const SizedBox(height: 4),
          if (r == null)
            Text(s.t('free_study'), style: ts(16, w: FontWeight.w700))
          else ...[
            Text(
              '${s.t('studying')}: ${r.topic.title}',
              style: ts(16, w: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              '${r.subject.name} · ${r.chapter.name}',
              style: ts(12.5, w: FontWeight.w500, c: C.mute),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in r.chapter.topics)
                  GestureDetector(
                    onTap: () => s.setTopicStatus(
                      t.id,
                      t.status.progress >= 1
                          ? TopicStatus.inProgress
                          : TopicStatus.done,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: t.id == r.topic.id
                            ? C.yellow
                            : (t.status.progress >= 1
                                ? const Color(0xFFCFE6C8)
                                : const Color(0xFFEDEAE4)),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (t.status.progress >= 1) ...[
                            const Icon(Icons.check_rounded, size: 14),
                            const SizedBox(width: 4),
                          ],
                          Text(t.title, style: ts(12, w: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
