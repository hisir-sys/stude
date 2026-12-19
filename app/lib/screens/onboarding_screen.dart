import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dumpy.dart';
import '../widgets/subject_picker.dart';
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
  bool _second = false;
  bool _busy = false;
  final _subjects = <String>{};
  DateTime? _exam;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final needStream = (_class ?? 0) >= 11;
    final ready = _class != null && (!needStream || _stream != null);
    if (_second) return _secondStep(context, s);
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
                label: _busy ? s.t('reading') : s.t('continue'),
                onTap: _busy
                    ? null
                    : () async {
                        if (!ready) return;
                        setState(() => _busy = true);
                        // Get the subject list for this class (cached, or fetched).
                        await s.content.refreshCurriculum(_class!);
                        if (!mounted) return;
                        final list = s.availableSubjects(_class!, _stream);
                        if (list.isEmpty) {
                          s.completeOnboarding(classLevel: _class!, stream: _stream);
                        } else {
                          setState(() {
                            _second = true;
                            _busy = false;
                          });
                        }
                      },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _secondStep(BuildContext context, AppState s) {
    final list = s.availableSubjects(_class!, _stream);
    return Scaffold(
      backgroundColor: C.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 30),
          children: [
            Text(s.t('subjects_title'), style: ts(28, w: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(s.t('subjects_sub'), style: ts(14, c: C.mute)),
            const SizedBox(height: 18),
            SubjectPicker(
              subjects: list,
              selected: _subjects,
              onChanged: (v) => setState(() {
                _subjects
                  ..clear()
                  ..addAll(v);
              }),
            ),
            const SizedBox(height: 28),
            Text(s.t('exam_optional'), style: ts(18, w: FontWeight.w600)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: GestureDetector(
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _exam ?? DateTime.now().add(const Duration(days: 90)),
                      firstDate: DateTime.now(),
                      lastDate: DateTime(2030, 12, 31),
                    );
                    if (d != null) setState(() => _exam = d);
                  },
                  child: Container(
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(28)),
                    child: Text(
                      _exam == null
                          ? s.t('exam_not_set')
                          : '${_exam!.day}/${_exam!.month}/${_exam!.year}',
                      style: ts(16, w: FontWeight.w600),
                    ),
                  ),
                ),
              ),
              if (_exam != null)
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(() => _exam = null),
                ),
            ]),
            const SizedBox(height: 32),
            PillButton(
              label: s.t('start'),
              onTap: () {
                s.setExamDate(_exam);
                s.completeOnboarding(
                  classLevel: _class!,
                  stream: _stream,
                  subjects: _subjects.isEmpty ? null : {..._subjects},
                );
              },
            ),
            TextButton(
              onPressed: () => setState(() => _second = false),
              child: Text(s.t('back')),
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
