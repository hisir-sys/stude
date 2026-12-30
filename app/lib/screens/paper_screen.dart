import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final _name = TextEditingController();
  final _pages = <String>[]; // text read from each photographed page
  String? _savedId;
  PaperAnalyzer? _analyzer;
  List<PaperQuestion> _qs = [];
  bool _analysed = false;
  bool _busy = false;
  String? _note;
  String? _subject;
  final _open = <PaperQuestion>{};

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final t = await lostPhotoToText();
      if (t == null || t.trim().isEmpty || !mounted) return;
      setState(() => _pages.add(t));
    });
  }

  Future<void> _photo(ImageSource src) async {
    final s = AppScope.of(context);
    setState(() => _busy = true);
    try {
      final got = await scanPages(src);
      final ok = got.where((t) => t.trim().isNotEmpty).toList();
      if (ok.isNotEmpty) {
        _pages.addAll(ok);
        _note = null;
      } else if (got.isNotEmpty) {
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
    final qs = a.split(_pages.join('\n'), subjectId: _subject);
    setState(() {
      _analyzer = a;
      _qs = qs;
      _analysed = false;
      _savedId = null;
      _open.clear();
      final chars = _pages.fold<int>(0, (n, t) => n + t.length);
      _note = qs.isEmpty
          ? '${s.t('paper_none')}\n$chars ${s.t('paper_chars')}'
          : '${qs.length} ${s.t('paper_found')} · $chars ${s.t('paper_chars')}';
    });
  }

  /// Shows the text read from one page so it can be corrected.
  Future<void> _editPage(AppState s, int i) async {
    final c = TextEditingController(text: _pages[i]);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${s.t('paper_page')} ${i + 1}'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('paper_page_text'), style: ts(12, c: C.mute)),
            const SizedBox(height: 8),
            Flexible(
              child: TextField(controller: c, maxLines: null, minLines: 8, style: ts(13)),
            ),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Clipboard.setData(ClipboardData(text: c.text)),
            child: Text(s.t('copy')),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('save'))),
        ],
      ),
    );
    if (ok == true && mounted) setState(() => _pages[i] = c.text);
    c.dispose();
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

  String _typeName(AppState s, QType t) => s.t('qt_${t.name}');

  String _marks(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1);

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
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
          _input(s),
          if (_qs.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(s.t('paper_marks_hint'), style: ts(12.5, c: C.mute)),
            const SizedBox(height: 10),
            ..._groups(s),
            const SizedBox(height: 8),
            PillButton(
              label: s.t('paper_analyze'),
              onTap: () => setState(() => _analysed = true),
            ),
          ],
          if (_analysed) ..._report(s),
        ],
      ),
    );
  }

  Widget _input(AppState s) => StudeCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.t('paper_how'), style: ts(13, c: C.mute)),
            const SizedBox(height: 10),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: s.t('test_name'),
                hintText: s.t('test_name_hint'),
              ),
            ),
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
                  label: s.t('paper_add_page'),
                  onTap: _busy ? null : () => _photo(ImageSource.camera),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PillButton(
                  label: s.t('paper_gallery'),
                  onTap: _busy ? null : () => _photo(ImageSource.gallery),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Text(s.t('ocr_private'), style: ts(11, c: C.mute)),
            const SizedBox(height: 4),
            Text(s.t('paper_scan_tip'), style: ts(11, c: C.mute)),
            if (_pages.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 6, children: [
                for (var i = 0; i < _pages.length; i++)
                  InputChip(
                    label: Text('${s.t('paper_page')} ${i + 1}'),
                    onPressed: () => _editPage(s, i),
                    onDeleted: () => setState(() {
                      _pages.removeAt(i);
                      _qs = [];
                      _analysed = false;
                    }),
                  ),
              ]),
            ],
            const SizedBox(height: 10),
            PillButton(
              label: _busy ? s.t('reading') : s.t('paper_read'),
              onTap: _busy || _pages.isEmpty ? null : () => _read(s),
            ),
            if (_note != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_note!, style: ts(12, c: C.mute)),
              ),
          ],
        ),
      );

  /// The questions, grouped under the chapter each one belongs to.
  List<Widget> _groups(AppState s) {
    final order = <String?>[];
    final by = <String?, List<PaperQuestion>>{};
    for (final q in _qs) {
      if (!by.containsKey(q.chapterId)) order.add(q.chapterId);
      (by[q.chapterId] ??= []).add(q);
    }
    // questions that matched no chapter go last
    order.sort((a, b) => (a == null ? 1 : 0).compareTo(b == null ? 1 : 0));
    return [
      for (final id in order)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: StudeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(_chapterName(s, id), style: ts(15, w: FontWeight.w700)),
                  ),
                  Text('${by[id]!.length}', style: ts(13, c: C.mute)),
                ]),
                for (final q in by[id]!) _question(s, q),
              ],
            ),
          ),
        ),
    ];
  }

  Widget _question(AppState s, PaperQuestion q) {
    final open = _open.contains(q);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: q.wrong ? C.pink : C.sand,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Text('Q${q.number}', style: ts(15, w: FontWeight.w800)),
            const SizedBox(width: 8),
            Flexible(
              child: GestureDetector(
                onTap: () => _editMarks(s, q),
                child: Text('${_typeName(s, q.type)} · ${q.maxMarks} ${s.t('paper_marks')} ✎',
                    overflow: TextOverflow.ellipsis, style: ts(12, c: C.mute)),
              ),
            ),
            const Spacer(),
            GestureDetector(
              onTap: () => setState(() {
                q.wrong = !q.wrong;
                _analysed = false;
              }),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: q.wrong ? C.pinkText : C.card,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(q.wrong ? Icons.close_rounded : Icons.check_rounded,
                      size: 16, color: q.wrong ? Colors.white : C.ink),
                  const SizedBox(width: 4),
                  Text(q.wrong ? s.t('paper_wrong') : s.t('paper_right'),
                      style: ts(12, w: FontWeight.w700, c: q.wrong ? Colors.white : C.ink)),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: () => setState(() => open ? _open.remove(q) : _open.add(q)),
            child: Text(q.text,
                maxLines: open ? null : 3,
                overflow: open ? TextOverflow.visible : TextOverflow.ellipsis,
                style: ts(13)),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (q.topic != null) _chip(q.topic!, C.sand),
            GestureDetector(
              onTap: () async {
                final id = await pickChapter(context, current: q.chapterId);
                if (id != null) {
                  setState(() {
                    _analyzer?.relink(q, id);
                    _analysed = false;
                  });
                }
              },
              child: _chip(s.t('paper_change_chapter'), C.card, icon: Icons.swap_horiz_rounded),
            ),
          ]),
        ],
      ),
    );
  }

  Future<void> _editMarks(AppState s, PaperQuestion q) async {
    final c = TextEditingController(text: '${q.maxMarks}');
    final v = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Q${q.number} ${s.t('paper_marks')}'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.t('cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)),
              child: Text(s.t('save'))),
        ],
      ),
    );
    c.dispose();
    if (v != null && v >= 1 && v <= 40) {
      setState(() {
        q.setMax(v);
        _analysed = false;
      });
    }
  }

  Widget _chip(String t, Color c, {IconData? icon}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(14)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14), const SizedBox(width: 4)],
          Flexible(child: Text(t, overflow: TextOverflow.ellipsis, style: ts(11.5, w: FontWeight.w600))),
        ]),
      );

  Widget _saveBtn(AppState s, List<WeakChapter> weak) => PillButton(
        label: _savedId == null ? s.t('paper_save_stats') : s.t('paper_saved_stats'),
        onTap: () {
          final got = _qs.fold(0.0, (a, q) => a + q.maxMarks - q.lost);
          final total = _qs.fold(0.0, (a, q) => a + q.maxMarks);
          final name = _name.text.trim().isEmpty
              ? '${s.t('test')} ${s.tests.length + 1}'
              : _name.text.trim();
          final id = s.saveTest(
            id: _savedId,
            name: name,
            got: got,
            total: total,
            weakChapters: [for (final w in weak.take(3)) _chapterName(s, w.chapterId)],
            wrongCount: _qs.where((q) => q.wrong).length,
            questionCount: _qs.length,
          );
          setState(() => _savedId = id);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('paper_saved_msg'))));
        },
      );

  /// What to work on: weak chapters, the sub-topics inside them, and the
  /// kinds of question that went wrong.
  List<Widget> _report(AppState s) {
    final weak = PaperAnalyzer.weakChapters(_qs);
    final topics = PaperAnalyzer.weakTopics(_qs);
    final types = PaperAnalyzer.byType(_qs);
    final lostTotal = _qs.fold(0.0, (a, q) => a + q.lost);
    if (lostTotal <= 0) {
      return [
        const SizedBox(height: 16),
        Text(s.t('paper_all_good'), style: ts(14, w: FontWeight.w600)),
        const SizedBox(height: 12),
        _saveBtn(s, const []),
      ];
    }
    final worstType = types.firstWhere((t) => t.wrong > 0, orElse: () => types.first);
    return [
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: C.yellow, borderRadius: BorderRadius.circular(24)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.t('paper_focus'), style: ts(17, w: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('${s.t('paper_lost')}: ${_marks(lostTotal)} / ${_marks(_qs.fold(0.0, (a, q) => a + q.maxMarks))}',
                style: ts(13)),
            const SizedBox(height: 10),
            for (final w in weak.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• ${_chapterName(s, w.chapterId)}  (-${_marks(w.lost)})',
                    style: ts(14, w: FontWeight.w700)),
              ),
            for (final t in topics.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('◦ ${t.topic}', style: ts(13.5)),
              ),
            const SizedBox(height: 6),
            Text('${s.t('paper_weakest_type')}: ${_typeName(s, worstType.type)} '
                '(${worstType.wrong}/${worstType.count})',
                style: ts(13, w: FontWeight.w600)),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Text(s.t('paper_weak_title'), style: ts(16, w: FontWeight.w700)),
      const SizedBox(height: 8),
      for (final w in weak)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: StudeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                      child: Text(_chapterName(s, w.chapterId), style: ts(14, w: FontWeight.w600))),
                  Text('-${_marks(w.lost)}', style: ts(16, w: FontWeight.w800, c: C.pinkText)),
                ]),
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
                for (final t in topics.where((t) => t.chapterId == w.chapterId))
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('${t.topic}  ·  ${t.wrong} ${s.t('paper_wrong').toLowerCase()}  ·  -${_marks(t.lost)}',
                        style: ts(12.5, c: C.mute)),
                  ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 6),
      Text(s.t('paper_by_type'), style: ts(16, w: FontWeight.w700)),
      const SizedBox(height: 8),
      StudeCard(
        child: Column(children: [
          for (final t in types)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                SizedBox(width: 120, child: Text(_typeName(s, t.type), style: ts(13))),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: t.wrongShare.clamp(0, 1),
                      minHeight: 8,
                      color: C.pinkText,
                      backgroundColor: C.sand,
                    ),
                  ),
                ),
                SizedBox(
                  width: 50,
                  child: Text('${t.wrong}/${t.count}',
                      textAlign: TextAlign.end, style: ts(12.5, w: FontWeight.w700)),
                ),
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 12),
      _saveBtn(s, weak),
      const SizedBox(height: 10),
      PillButton(
        label: s.t('paper_mark_weak'),
        onTap: () {
          final n = s.applyPaperResult(weak);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$n ${s.t('paper_marked')}')),
          );
        },
      ),
    ];
  }
}
