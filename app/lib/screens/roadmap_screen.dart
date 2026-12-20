import 'package:flutter/material.dart';
import 'package:stude_core/stude_core.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/dumpy.dart';

/// Course path: a winding road of chapter nodes (green done, blue in
/// progress, pale not started), like the course-progress reference.
class RoadmapScreen extends StatefulWidget {
  const RoadmapScreen({super.key});

  @override
  State<RoadmapScreen> createState() => _RoadmapScreenState();
}

class _RoadmapScreenState extends State<RoadmapScreen> {
  int _subject = 0;
  int _tab = 0; // 0 = to-do list, 1 = roadmap

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final subjects = s.roadmap.subjects;
    if (subjects.isEmpty) return const SizedBox();
    final sub = subjects[_subject.clamp(0, subjects.length - 1)];
    // Roadmap order: finished chapters at the top, then what is left (weak
    // ones earlier, otherwise syllabus order). Ticking a chapter in any order
    // re-sorts this by itself.
    final open = [for (final c in sub.chapters) if (c.progress < 1) c]
      ..sort((a, b) => (b.rating == ChapterRating.weak ? 1 : 0)
          .compareTo(a.rating == ChapterRating.weak ? 1 : 0));
    final finished = [for (final c in sub.chapters) if (c.progress >= 1) c];
    final ordered = [...finished, ...open];

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(s.t('roadmap'), style: ts(30, w: FontWeight.w600)),
            ),
          ),
          if (!s.realContent)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(s.t('content_note'), style: ts(12, c: C.mute)),
            ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: subjects.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final on = i == _subject;
                return GestureDetector(
                  onTap: () => setState(() => _subject = i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? C.ink : C.card,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Text(
                      '${subjects[i].name}  ${(subjects[i].progress * 100).round()}%',
                      style: ts(13, w: FontWeight.w600, c: on ? Colors.white : C.ink),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(
              children: [
                for (final e in [s.t('todo_tab'), s.t('roadmap_tab')].asMap().entries)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _tab = e.key),
                      child: Container(
                        margin: EdgeInsets.only(right: e.key == 0 ? 8 : 0),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _tab == e.key ? C.yellow : C.card,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(e.value, style: ts(14, w: FontWeight.w700)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 10, 20, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${finished.length}/${sub.chapters.length} ${s.t('chapters_done')}',
                style: ts(12.5, c: C.mute),
              ),
            ),
          ),
          Expanded(
            child: _tab == 0
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
                    children: [
                      for (final ch in sub.chapters)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: C.card,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            children: [
                              Checkbox(
                                value: ch.progress >= 1,
                                activeColor: C.pathGreen,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(6)),
                                onChanged: (v) => s.setChapterDone(ch.id, v == true),
                              ),
                              Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _openChapter(context, ch.id),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          ch.name,
                                          style: ts(
                                            14.5,
                                            w: FontWeight.w600,
                                            c: ch.progress >= 1 ? C.mute : C.ink,
                                          ),
                                        ),
                                        if (ch.topics.length > 1)
                                          Text(
                                            '${ch.topics.where((t) => t.status == TopicStatus.done || t.status == TopicStatus.revised).length}/${ch.topics.length} ${s.t('topics')}',
                                            style: ts(11.5, c: C.mute),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.only(right: 12),
                                child: Icon(Icons.chevron_right_rounded, color: C.mute),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 6),
                      _AddTodo(subjectId: sub.id),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 130),
                    itemCount: ordered.length,
                    itemBuilder: (context, i) {
                      final ch = ordered[i];
                      return _PathRow(
                        index: i,
                        last: i == ordered.length - 1,
                        chapter: ch,
                        current: open.isNotEmpty && i == finished.length,
                        onTap: () => _openChapter(context, ch.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _openChapter(BuildContext context, String chapterId) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _ChapterSheet(chapterId: chapterId),
    );
  }
}

class _PathRow extends StatelessWidget {
  const _PathRow({
    required this.index,
    required this.last,
    required this.chapter,
    required this.current,
    required this.onTap,
  });

  final int index;
  final bool last;
  final Chapter chapter;
  final bool current;
  final VoidCallback onTap;

  static const double _h = 118;

  @override
  Widget build(BuildContext context) {
    final p = chapter.progress;
    final done = p >= 1;
    final started = p > 0;
    final color = done ? C.pathGreen : (started || current ? C.pathBlue : C.pathPale);
    final left = index.isEven;
    return SizedBox(
      height: _h,
      child: CustomPaint(
        painter: _RoadPainter(
          left: left,
          last: last,
          color: done ? C.pathGreen : C.pathPale,
        ),
        child: Align(
          alignment: left ? Alignment.centerLeft : Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: GestureDetector(
              onTap: onTap,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                textDirection: left ? TextDirection.ltr : TextDirection.rtl,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                        ),
                        alignment: Alignment.center,
                        child: done
                            ? const Icon(Icons.check_rounded,
                                color: Colors.white, size: 30)
                            : Text('${index + 1}',
                                style: ts(20, w: FontWeight.w700, c: Colors.white)),
                      ),
                      if (current)
                        const Positioned(
                          right: -14,
                          top: -22,
                          child: Dumpy(mood: DumpyMood.focused, size: 38, animate: false),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Column(
                      crossAxisAlignment:
                          left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          chapter.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: left ? TextAlign.left : TextAlign.right,
                          style: ts(13, w: FontWeight.w600),
                        ),
                        Text('${(p * 100).round()}%',
                            style: ts(12, c: C.mute)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Elbow connector from this node down to the next one on the other side.
class _RoadPainter extends CustomPainter {
  _RoadPainter({required this.left, required this.last, required this.color});

  final bool left;
  final bool last;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (last) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final x1 = left ? 38.0 : size.width - 38;
    final x2 = left ? size.width - 38 : 38.0;
    final y1 = size.height / 2;
    final y2 = size.height * 1.5;
    final path = Path()
      ..moveTo(x1, y1)
      ..lineTo(x1, y1 + 24)
      ..lineTo(x2, y1 + 24)
      ..lineTo(x2, y2);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _RoadPainter o) =>
      o.color != color || o.left != left || o.last != last;
}

class _ChapterSheet extends StatelessWidget {
  const _ChapterSheet({required this.chapterId});

  final String chapterId;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final found = s.roadmap.findChapter(chapterId);
    if (found == null) return const SizedBox(height: 80);
    final ch = found.chapter;
    final ratings = {
      ChapterRating.weak: s.t('rating_weak'),
      ChapterRating.ok: s.t('rating_ok'),
      ChapterRating.good: s.t('rating_good'),
    };
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
        children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: C.sand,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(ch.name, style: ts(22, w: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            '${ch.avgMarks.toStringAsFixed(0)} ${s.t('marks')}  ·  '
            '${s.t('effort')} ${ch.effort}/5  ·  ${(ch.progress * 100).round()}%',
            style: ts(13, c: C.mute),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final e in ratings.entries)
                Expanded(
                  child: GestureDetector(
                    onTap: () => s.rateChapter(ch.id, e.key),
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: ch.rating == e.key ? C.yellow : C.card,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(e.value, style: ts(13, w: FontWeight.w600)),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: ch.topics.length * 64.0,
            child: ReorderableListView.builder(
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: true,
              itemCount: ch.topics.length,
              onReorder: (a, b) => s.moveTopic(ch.id, a, b),
              itemBuilder: (context, i) {
                final t = ch.topics[i];
                return Container(
                  key: ValueKey(t.id),
                  height: 56,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.only(left: 6, right: 36),
                  decoration: BoxDecoration(
                    color: C.card,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => s.setTopicStatus(t.id, _next(t.status)),
                        icon: Icon(_icon(t.status),
                            color: t.status == TopicStatus.notStarted
                                ? C.mute
                                : C.pathGreen),
                      ),
                      Expanded(
                        child: Text(t.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: ts(14)),
                      ),
                      if (t.isCustom)
                        GestureDetector(
                          onTap: () => s.removeTopic(t.id),
                          child: const Icon(Icons.close_rounded,
                              size: 18, color: C.mute),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          _AddTopic(chapterId: ch.id),
        ],
      ),
    );
  }

  static TopicStatus _next(TopicStatus x) => switch (x) {
        TopicStatus.notStarted => TopicStatus.inProgress,
        TopicStatus.inProgress => TopicStatus.done,
        TopicStatus.done => TopicStatus.revised,
        TopicStatus.revised => TopicStatus.notStarted,
      };

  static IconData _icon(TopicStatus x) => switch (x) {
        TopicStatus.notStarted => Icons.radio_button_unchecked_rounded,
        TopicStatus.inProgress => Icons.timelapse_rounded,
        TopicStatus.done => Icons.check_circle_rounded,
        TopicStatus.revised => Icons.verified_rounded,
      };
}

class _AddTopic extends StatefulWidget {
  const _AddTopic({required this.chapterId});

  final String chapterId;

  @override
  State<_AddTopic> createState() => _AddTopicState();
}

class _AddTopicState extends State<_AddTopic> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _c.text.trim();
    if (v.isEmpty) return;
    AppScope.read(context).addTopic(widget.chapterId, v);
    _c.clear();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return TextField(
      controller: _c,
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        hintText: s.t('add_topic'),
        filled: true,
        fillColor: C.card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        suffixIcon: IconButton(
          onPressed: _submit,
          icon: const Icon(Icons.add_circle_rounded, color: C.yellow),
        ),
      ),
    );
  }
}

class _AddTodo extends StatefulWidget {
  const _AddTodo({required this.subjectId});

  final String subjectId;

  @override
  State<_AddTodo> createState() => _AddTodoState();
}

class _AddTodoState extends State<_AddTodo> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _c.text.trim();
    if (v.isEmpty) return;
    AppScope.read(context).addTodo(widget.subjectId, v);
    _c.clear();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return TextField(
      controller: _c,
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        hintText: s.t('add_todo'),
        filled: true,
        fillColor: C.card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        suffixIcon: IconButton(
          onPressed: _submit,
          icon: const Icon(Icons.add_circle_rounded, color: C.yellow),
        ),
      ),
    );
  }
}
