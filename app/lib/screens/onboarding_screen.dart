import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dumpy.dart';
import 'package:stude_core/stude_core.dart';

/// First run: class and stream only. Nothing else is asked or stored.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int? _class;
  String? _stream;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final needStream = (_class ?? 0) >= 11;
    final ready = _class != null && (!needStream || _stream != null);
    return Scaffold(
      backgroundColor: C.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 30),
          children: [
            Row(
              children: [
                const Dumpy(mood: DumpyMood.excited, size: 72),
                const Spacer(),
                for (final l in const [('en', 'EN'), ('hi', 'हिं')])
                  GestureDetector(
                    onTap: () => s.setLang(l.$1),
                    child: Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: s.lang == l.$1 ? C.yellow : C.card,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(l.$2, style: ts(13, w: FontWeight.w700)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text(s.t('welcome_title'), style: ts(30, w: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(s.t('welcome_sub'), style: ts(14, c: C.mute)),
            const SizedBox(height: 22),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in const [8, 9, 10, 11, 12])
                  _Chip(
                    label: '$c',
                    on: _class == c,
                    onTap: () => setState(() => _class = c),
                    wide: false,
                  ),
              ],
            ),
            if (needStream) ...[
              const SizedBox(height: 24),
              Text(s.t('stream_title'), style: ts(18, w: FontWeight.w600)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final k in const ['science', 'commerce', 'humanities'])
                    _Chip(
                      label: s.t('stream_$k'),
                      on: _stream == k,
                      onTap: () => setState(() => _stream = k),
                      wide: true,
                    ),
                ],
              ),
            ],
            const SizedBox(height: 32),
            Opacity(
              opacity: ready ? 1 : 0.4,
              child: PillButton(
                label: s.t('continue'),
                onTap: () {
                  if (!ready) return;
                  s.completeOnboarding(classLevel: _class!, stream: _stream);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.on,
    required this.onTap,
    required this.wide,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final bool wide;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: wide ? null : 64,
          height: 56,
          padding: EdgeInsets.symmetric(horizontal: wide ? 22 : 0),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? C.yellow : C.card,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Text(label, style: ts(18, w: FontWeight.w700)),
        ),
      );
}
