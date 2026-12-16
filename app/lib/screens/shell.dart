import 'package:flutter/material.dart';
import 'package:stude_core/stude_core.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'dashboard_screen.dart';
import 'focus_screen.dart';
import 'home_screen.dart';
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

  @override
  void initState() {
    super.initState();
    // If a focus block was running when the app was closed, go straight back.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final s = AppScope.read(context);
      if (s.engine.status != FocusStatus.idle) openFocus(context);
    });
  }

  @override
  Widget build(BuildContext context) {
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
          RoadmapScreen(onStart: (id) => startOnTopic(context, id)),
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
