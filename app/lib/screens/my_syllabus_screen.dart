import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:stude_core/stude_core.dart';

import '../data/ocr.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// The student's own exam syllabus (a school test, half-yearly...). Take a
/// photo of the syllabus slip or type it; Stude finds the matching chapters in
/// the official syllabus, and the student can tick or untick any chapter.
class MySyllabusScreen extends StatefulWidget {
  const MySyllabusScreen({super.key});

  @override
  State<MySyllabusScreen> createState() => _MySyllabusScreenState();
}

class _MySyllabusScreenState extends State<MySyllabusScreen> {
  final _name = TextEditingController();
  final _text = TextEditingController();
  final _picked = <String>{};
  final _maybe = <String>{};
  String? _editing;
  bool _busy = false;
  String? _note;

  @override
  void dispose() {
    _name.dispose();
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
      _find(s);
    });
  }

  Future<void> _photo(ImageSource src) async {
    final s = AppScope.of(context);
    setState(() => _busy = true);
    try {
      final got = await scanPages(src);
      final t = got.where((x) => x.trim().isNotEmpty).join('\n');
      if (t.isNotEmpty) {
        _text.text = '${_text.text}\n$t'.trim();
        _find(s);
      } else if (got.isNotEmpty) {
        _note = s.t('ocr_empty');
      }
    } catch (e) {
      final m = e.toString();
      _note = '${s.t('ocr_failed')}\n${m.length > 160 ? m.substring(0, 160) : m}';
    }
    if (mounted) setState(() => _busy = false);
  }

  void _find(AppState s) {
    final m = SyllabusMatcher(s.matchChapters);
    final hits = m.scan(_text.text);
    setState(() {
      for (final h in hits) {
        if (h.score >= SyllabusMatcher.sure) {
          _picked.add(h.chapterId);
          _maybe.remove(h.chapterId);
        } else if (!_picked.contains(h.chapterId)) {
          _maybe.add(h.chapterId);
        }
      }
      _note = hits.isEmpty ? s.t('syl_none') : '${hits.length} ${s.t('syl_found')}';
    });
  }

  void _edit(ExamScope x) => setState(() {
        _editing = x.id;
        _name.text = x.name;
        _picked
          ..clear()
          ..addAll(x.chapterIds);
        _maybe.clear();
      });

  void _clear() => setState(() {
        _editing = null;
        _name.clear();
        _text.clear();
        _picked.clear();
        _maybe.clear();
        _note = null;
      });

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(s.t('my_syllabus'), style: ts(20, w: FontWeight.w600)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          if (s.scopes.isNotEmpty) ...[
            Text(s.t('syl_saved'), style: ts(13, w: FontWeight.w700, c: C.mute)),
            const SizedBox(height: 8),
            for (final x in s.scopes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: StudeCard(
                child: Row(children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _edit(x),
                      child: Text('${x.name} · ${x.chapterIds.length} ${s.t('chapters')}',
                          style: ts(14, w: FontWeight.w600)),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () => s.deleteScope(x.id),
                  ),
                ]),
              ),
              ),
            const SizedBox(height: 14),
          ],
          StudeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _name,
                  decoration: InputDecoration(
                    labelText: s.t('syl_name'),
                    hintText: s.t('syl_name_hint'),
                  ),
                ),
                const SizedBox(height: 12),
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
                  minLines: 4,
                  maxLines: 10,
                  decoration: InputDecoration(
                    labelText: s.t('syl_text'),
                    hintText: s.t('syl_text_hint'),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 10),
                PillButton(
                  label: _busy ? s.t('reading') : s.t('syl_find'),
                  onTap: _busy ? null : () => _find(s),
                ),
                if (_note != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_note!, style: ts(12, c: C.mute)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(s.t('syl_pick'), style: ts(13, w: FontWeight.w700, c: C.mute)),
          const SizedBox(height: 6),
          for (final sub in s.roadmap.subjects)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                initiallyExpanded: sub.chapters.any((c) => _picked.contains(c.id) || _maybe.contains(c.id)),
                tilePadding: EdgeInsets.zero,
                title: Text(
                  '${sub.name} (${sub.chapters.where((c) => _picked.contains(c.id)).length}/${sub.chapters.length})',
                  style: ts(15, w: FontWeight.w600),
                ),
                children: [
                  for (final c in sub.chapters)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeColor: C.ink,
                      value: _picked.contains(c.id),
                      title: Text(c.name, style: ts(14)),
                      subtitle: _maybe.contains(c.id) && !_picked.contains(c.id)
                          ? Text(s.t('syl_maybe'), style: ts(11, c: C.pinkText))
                          : null,
                      onChanged: (v) => setState(() {
                        v == true ? _picked.add(c.id) : _picked.remove(c.id);
                      }),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          PillButton(
            label: s.t('syl_save'),
            onTap: _picked.isEmpty
                ? null
                : () {
                    final n = _name.text.trim().isEmpty ? s.t('syl_default_name') : _name.text.trim();
                    s.saveScope(_editing, n, {..._picked});
                    _clear();
                  },
          ),
        ],
      ),
    );
  }
}
