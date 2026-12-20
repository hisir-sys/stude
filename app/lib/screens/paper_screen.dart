import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:stude_core/stude_core.dart';

import '../data/ocr.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'chapter_picker.dart';

/// Photograph a question paper, let Stude split it into questions and link each
/// to a chapter, enter the marks you got, and see which chapters cost you most.
/// The phone cannot tell whether a handwritten answer is right, so marks are
/// entered by the student (from the teacher's marking).
class PaperScreen extends StatefulWidget {
  const PaperScreen({super.key});

  @override
  State<PaperScreen> createState() => _PaperScreenState();
}

class _PaperScreenState extends State<PaperScreen> {
  final _text = TextEditingController();
  List<PaperQuestion> _qs = [];
  List<WeakChapter>? _weak;
  bool _busy = false;
  String? _note;
  String? _subject;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final t = await lostPhotoToText();
      if (t == null || t.trim().isEmpty || !mounted) return;
      final s = AppScope.read(context);
      _text.text = '${_text.text}\n$t'.trim();
      _read(s);
    });
  }

  Future<void> _photo(ImageSource src) async {
    final s = AppScope.of(context);
    setState(() => _busy = true);
    try {
      final t = await photoToText(src);
      if (t != null && t.trim().isNotEmpty) {
        _text.text = '${_text.text}\n$t'.trim();
        _read(s);
      } else if (t != null) {
        _note = s.t('ocr_empty');
      }
    } catch (e) {
      final m = e.toString();
      _note = '${s.t('ocr_failed')}\n${m.length > 160 ? m.substring(0, 160) : m}';
    }
    if (mounted) setState(() => _busy = false);
  }

  void _read(AppState s) {
    final a = PaperAnalyzer(SyllabusMatcher(s.matchChapters));
    final qs = a.split(_text.text, subjectId: _subject);
    setState(() {
      _qs = qs;
      _weak = null;
      _note = qs.isEmpty ? s.t('paper_none') : '${qs.length} ${s.t('paper_found')}';
    });
  }

  String _chapterName(AppState s, String? id) {
    if (id == null) return s.t('paper_no_chapter');
    for (final sub in s.roadmap.subjects) {
      for (final c in sub.chapters) {
        if (c.id == id) return c.name;
      }
    }
    return s.t('paper_no_chapter');
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final weak = _weak;
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(s.t('paper_check'), style: ts(20, w: FontWeight.w600)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          StudeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('paper_how'), style: ts(13, c: C.mute)),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  value: _subject,
                  decoration: InputDecoration(labelText: s.t('paper_subject')),
                  items: [
                    DropdownMenuItem(value: null, child: Text(s.t('paper_any'))),
                    for (final x in s.roadmap.subjects)
                      DropdownMenuItem(value: x.id, child: Text(x.name)),
                  ],
                  onChanged: (v) => setState(() => _subject = v),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: PillButton(
                      label: s.t('syl_camera'),
                      onTap: _busy ? null : () => _photo(ImageSource.camera),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PillButton(
                      label: s.t('syl_gallery'),
                      onTap: _busy ? null : () => _photo(ImageSource.gallery),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(s.t('ocr_private'), style: ts(11, c: C.mute)),
                const SizedBox(height: 10),
                TextField(
                  controller: _text,
                  minLines: 3,
                  maxLines: 8,
                  decoration: InputDecoration(
                    labelText: s.t('paper_text'),
                    hintText: s.t('paper_text_hint'),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 10),
                PillButton(
                  label: _busy ? s.t('reading') : s.t('paper_read'),
                  onTap: _busy ? null : () => _read(s),
                ),
                if (_note != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_note!, style: ts(12, c: C.mute)),
                  ),
              ],
            ),
          ),
          if (_qs.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(s.t('paper_marks_hint'), style: ts(12, c: C.mute)),
            const SizedBox(height: 8),
            for (final q in _qs)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: StudeCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Q${q.number}. ${q.text}',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: ts(13)),
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: () async {
                        final id = await pickChapter(context, current: q.chapterId);
                        if (id != null) setState(() => q.chapterId = id);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: q.chapterId == null ? C.pink : C.sand,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Flexible(
                            child: Text(_chapterName(s, q.chapterId),
                                overflow: TextOverflow.ellipsis,
                                style: ts(12, w: FontWeight.w600)),
                          ),
                          const Icon(Icons.expand_more_rounded, size: 16),
                        ]),
                      ),
                    ),
                    Row(children: [
                      Text('${q.gotMarks.toStringAsFixed(q.gotMarks % 1 == 0 ? 0 : 1)} / ${q.maxMarks}',
                          style: ts(13, w: FontWeight.w700)),
                      Expanded(
                        child: Slider(
                          value: q.gotMarks.clamp(0, q.maxMarks.toDouble()),
                          min: 0,
                          max: q.maxMarks.toDouble(),
                          divisions: q.maxMarks * 2,
                          activeColor: C.yellow,
                          inactiveColor: C.sand,
                          onChanged: (v) => setState(() {
                            q.gotMarks = v;
                            _weak = null;
                          }),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
                        onPressed: q.maxMarks > 1
                            ? () => setState(() {
                                  q.maxMarks--;
                                  if (q.gotMarks > q.maxMarks) q.gotMarks = q.maxMarks.toDouble();
                                })
                            : null,
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
                        onPressed: () => setState(() => q.maxMarks++),
                      ),
                    ]),
                  ],
                ),
              ),
              ),
            const SizedBox(height: 8),
            PillButton(
              label: s.t('paper_analyze'),
              onTap: () => setState(() => _weak = PaperAnalyzer.weakChapters(_qs)),
            ),
          ],
          if (weak != null) ...[
            const SizedBox(height: 16),
            if (weak.isEmpty)
              Text(s.t('paper_all_good'), style: ts(14, w: FontWeight.w600))
            else ...[
              Text(s.t('paper_weak_title'), style: ts(16, w: FontWeight.w700)),
              const SizedBox(height: 8),
              for (final w in weak)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: StudeCard(
                  child: Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_chapterName(s, w.chapterId), style: ts(14, w: FontWeight.w600)),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: w.lostShare.clamp(0, 1),
                              minHeight: 8,
                              color: C.pinkText,
                              backgroundColor: C.sand,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text('-${w.lost.toStringAsFixed(w.lost % 1 == 0 ? 0 : 1)}',
                        style: ts(16, w: FontWeight.w800, c: C.pinkText)),
                  ]),
                ),
                ),
              const SizedBox(height: 8),
              PillButton(
                label: s.t('paper_mark_weak'),
                onTap: () {
                  final n = s.applyPaperResult(weak);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('$n ${s.t('paper_marked')}')),
                  );
                },
              ),
            ],
          ],
        ],
      ),
    );
  }
}
