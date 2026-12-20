import 'package:flutter/material.dart';
import 'package:stude_core/stude_core.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'dashboard_screen.dart';
import 'focus_screen.dart';
import 'home_screen.dart';
import 'leaderboard_screen.dart';
import 'progress_screen.dart';
import 'roadmap_screen.dart';

/// Holds the four tabs and the floating pill navigation.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  late final AppState _app;

  void _onFocusRequest() {
    if (!mounted || FocusScreen.isOpen) return;
    if (_app.engine.status != FocusStatus.idle) openFocus(context);
  }

  @override
  void dispose() {
    _app.focusRequest.removeListener(_onFocusRequest);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _app = AppScope.read(context);
    _app.focusRequest.addListener(_onFocusRequest);
    // If a focus block was running when the app was closed, go straight back.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final s = AppScope.read(context);
      if (s.engine.status != FocusStatus.idle) {
        openFocus(context);
      } else {
        _offerSignIn(s);
      }
    });
  }

  /// One-time, skippable invitation to the leaderboard. Skipping changes
  /// nothing: the study log lives on the phone either way.
  Future<void> _offerSignIn(AppState s) async {
    if (s.leaderboardPrompted || s.leaderboard.signedIn || !s.leaderboard.configured) return;
    s.markLeaderboardPrompted();
    final join = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: C.bg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.t('lb_join_title'), style: ts(21, w: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(s.t('lb_join_body'), style: ts(14, c: C.mute)),
            const SizedBox(height: 18),
            PillButton(label: s.t('lb_signin'), onTap: () => Navigator.pop(ctx, true)),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(s.t('lb_skip')),
              ),
            ),
          ],
        ),
      ),
    );
    if (join == true && mounted) {
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => const LeaderboardScreen(autoSignIn: true)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (app.endedAway) {
      app.endedAway = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(app.t('away_ended'))));
        }
      });
    }
    final s = AppScope.of(context);
    final dark = _index == 3;
    final active = s.engine.status != FocusStatus.idle;
    return Scaffold(
      extendBody: true,
      backgroundColor: dark ? C.night : C.bg,
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(
            onTab: (i) => setState(() => _index = i),
            onStart: () => startFlow(context),
          ),
          const RoadmapScreen(),
          ProgressScreen(onStart: () => startFlow(context)),
          const DashboardScreen(),
        ],
      ),
      bottomNavigationBar: PillNav(
        index: _index,
        dark: dark,
        centerIcon: active ? Icons.timer_rounded : Icons.add_rounded,
        labels: [
          s.t('nav_home'),
          s.t('nav_roadmap'),
          s.t('nav_progress'),
          s.t('nav_stats'),
        ],
        onTap: (i) => setState(() => _index = i),
        onCenter: () => startFlow(context),
      ),
    );
  }
}
