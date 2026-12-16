import 'package:flutter/material.dart';
import 'package:stude_core/stude_core.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/dumpy.dart';

/// All of Dumpy's moods, like the emotions reference.
class DumpyGalleryScreen extends StatelessWidget {
  const DumpyGalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(s.t('meet_dumpy'), style: ts(20, w: FontWeight.w600)),
      ),
      body: GridView.count(
        crossAxisCount: 3,
        padding: const EdgeInsets.all(20),
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        children: [
          for (final m in DumpyMood.values)
            Container(
              decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Dumpy(mood: m, size: 70, animate: false),
                  const SizedBox(height: 6),
                  Text(m.name, style: ts(12, c: C.mute)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
