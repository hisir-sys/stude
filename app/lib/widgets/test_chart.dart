import 'package:flutter/material.dart';
import 'package:stude_core/stude_core.dart';

import '../state/app_state.dart';
import '../theme.dart';

/// Bar chart of the papers the student checked: one bar per test, labelled
/// with the test's name and score. Tap a bar to rename or delete the test.
class TestChart extends StatelessWidget {
  const TestChart({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final tests = s.tests;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(color: C.night2, borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.t('tests_title'), style: ts(17, w: FontWeight.w700, c: Colors.white)),
          const SizedBox(height: 12),
          if (tests.isEmpty)
            Text(s.t('tests_empty'), style: ts(13, c: Colors.white54))
          else
            SizedBox(
              height: 190,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                reverse: true, // the newest test is at the right and in view
                itemCount: tests.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, i) {
                  final t = tests[tests.length - 1 - i];
                  return _Bar(test: t, color: _colour(t.percent));
                },
              ),
            ),
        ],
      ),
    );
  }

  static Color _colour(double p) => p >= 75 ? C.lime : (p >= 50 ? C.yellow : C.coral);
}

class _Bar extends StatelessWidget {
  const _Bar({required this.test, required this.color});

  final TestResult test;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final h = 120 * (test.percent / 100).clamp(0.04, 1.0);
    return GestureDetector(
      onTap: () => _open(context),
      child: SizedBox(
        width: 64,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text('${test.percent.round()}%', style: ts(12, w: FontWeight.w800, c: Colors.white)),
            const SizedBox(height: 4),
            Container(
              height: h,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
            ),
            const SizedBox(height: 6),
            Text(test.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: ts(11, c: Colors.white70)),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context) {
    final s = AppScope.read(context);
    final c = TextEditingController(text: test.name);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.bg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: c,
              decoration: InputDecoration(labelText: s.t('test_name')),
            ),
            const SizedBox(height: 10),
            Text(
              '${test.got.toStringAsFixed(test.got % 1 == 0 ? 0 : 1)} / ${test.total.toStringAsFixed(0)}  ·  '
              '${test.wrongCount}/${test.questionCount} ${s.t('paper_wrong').toLowerCase()}',
              style: ts(14, w: FontWeight.w600),
            ),
            if (test.weakChapters.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('${s.t('paper_focus')}: ${test.weakChapters.join(', ')}', style: ts(13, c: C.mute)),
            ],
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: C.yellow, foregroundColor: C.ink),
                  onPressed: () {
                    s.renameTest(test.id, c.text);
                    Navigator.pop(ctx);
                  },
                  child: Text(s.t('rename')),
                ),
              ),
              const SizedBox(width: 10),
              TextButton(
                onPressed: () {
                  s.deleteTest(test.id);
                  Navigator.pop(ctx);
                },
                child: Text(s.t('delete'), style: ts(14, c: C.pinkText)),
              ),
            ]),
          ],
        ),
      ),
    ).whenComplete(c.dispose);
  }
}
