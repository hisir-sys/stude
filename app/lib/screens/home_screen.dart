import 'package:flutter/material.dart';
import 'package:stude_core/stude_core.dart';

import '../state/app_state.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/dumpy.dart';
import 'dumpy_gallery_screen.dart';
import 'library_screen.dart';
import 'my_syllabus_screen.dart';
import 'notices_screen.dart';
import 'paper_screen.dart';
import 'plan_screen.dart';
import 'settings_screen.dart';

/// Home, modelled on the journal reference: greeting, week strip, big yellow
/// "start your day" card with a side tab, quick cards, and a learning plan.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onTab, required this.onStart});

  final ValueChanged<int> onTab;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final now = s.clock.now();
    final week = s.log.weeklyMinutes(now);
    final monday = addDays(dateOnly(now), -(now.weekday - 1));
    final dumpy = s.dumpy;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
        children: [
          // header
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.t('hi_there'), style: ts(34, w: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      s.daysToExam == null
                          ? '${s.t('class_label')} ${s.classLevel}'
                          : '${s.t('class_label')} ${s.classLevel}  ·  '
                              '${s.t('exam_in')} ${s.daysToExam} ${s.t('days')}',
                      style: ts(13, c: C.mute),
                    ),
                  ],
                ),
              ),
              _RoundIcon(
                icon: Icons.settings_rounded,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const DumpyGalleryScreen()),
                ),
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF2B38C),
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(3),
                  child: Dumpy(mood: dumpy.mood, size: 48, animate: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // week strip
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 7; i++)
                _DayChip(
                  label: weekdayNames[s.lang]![i],
                  date: addDays(monday, i),
                  isToday: addDays(monday, i) == dateOnly(now),
                  studied: week[i] > 0,
                ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _Shortcut(Icons.campaign_rounded, s.t('notices'), C.pink,
                  () => _go(context, const NoticesScreen())),
              const SizedBox(width: 8),
              _Shortcut(Icons.folder_rounded, s.t('library'), C.lilac,
                  () => _go(context, const LibraryScreen())),
              const SizedBox(width: 8),
              _Shortcut(Icons.event_note_rounded, s.t('plan'), C.sand,
                  () => _go(context, const PlanScreen())),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _Shortcut(Icons.document_scanner_rounded, s.t('my_syllabus'), C.peach,
                  () => _go(context, const MySyllabusScreen())),
              const SizedBox(width: 8),
              _Shortcut(Icons.fact_check_rounded, s.t('paper_check'), C.lilac,
                  () => _go(context, const PaperScreen())),
            ],
          ),
          const SizedBox(height: 22),

          SectionHeader(
            s.t('my_study'),
            action: s.t('see_all'),
            onAction: () => onTab(1),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 300,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _StartCard(onStart: onStart)),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: onStart,
                  child: Container(
                    width: 58,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD3CBC4),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Center(
                      child: RotatedBox(
                        quarterTurns: 3,
                        child: Text(
                          s.t('revise'),
                          style: ts(17, w: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          SectionHeader(
            s.t('quick_study'),
            action: s.t('see_all'),
            onAction: () => onTab(1),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 158,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _suggestedCard(s),
                const SizedBox(width: 12),
                _weakCard(s),
                const SizedBox(width: 12),
                _goalCard(s),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _PlanCard(),
        ],
      ),
    );
  }

  Widget _suggestedCard(AppState s) {
    final sg = s.suggested;
    return _QuickCard(
      color: C.pink,
      title: sg?.topic.title ?? s.t('all_caught_up'),
      sub: sg?.chapter.name ?? '',
      tag: sg?.subject.name ?? s.t('done'),
      tagColor: C.pinkText,
      heading: s.t('suggested'),
    );
  }

  Widget _weakCard(AppState s) {
    Chapter? pick;
    for (final sub in s.roadmap.subjects) {
      for (final c in sub.chapters) {
        if (c.rating == ChapterRating.weak && c.progress < 1) {
          pick ??= c;
        }
      }
    }
    pick ??= s.suggested?.chapter;
    return _QuickCard(
      color: C.lilac,
      title: pick?.name ?? s.t('all_caught_up'),
      sub: pick == null ? '' : '${(pick.progress * 100).round()}% ${s.t('done_pct')}',
      tag: s.t('weak'),
      tagColor: C.lilacText,
      heading: s.t('weak_chapter'),
    );
  }

  Widget _goalCard(AppState s) => _QuickCard(
        color: const Color(0xFFE4E0D0),
        title: '${s.todayMinutes}/${s.dailyGoalMinutes} ${s.t('min')}',
        sub: s.t('daily_goal'),
        tag: s.t('today'),
        tagColor: C.cocoa,
        heading: s.t('daily_goal'),
      );
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(
            color: Color(0xFFF6F5F3),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 22, color: C.ink),
        ),
      );
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.label,
    required this.date,
    required this.isToday,
    required this.studied,
  });

  final String label;
  final DateTime date;
  final bool isToday;
  final bool studied;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(label, style: ts(12, w: FontWeight.w500, c: C.mute)),
          const SizedBox(height: 8),
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isToday ? C.yellow : const Color(0xFFF6F5F3),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${date.day}',
                  style: ts(15, w: isToday ? FontWeight.w800 : FontWeight.w500),
                ),
              ),
              if (studied)
                Positioned(
                  bottom: 5,
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(
                      color: C.cocoa,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ],
      );
}

class _StartCard extends StatelessWidget {
  const _StartCard({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: Container(
        color: C.yellowSoft,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _HillsPainter())),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: Column(
                children: [
                  Text(
                    s.t('start_day'),
                    textAlign: TextAlign.center,
                    style: ts(21, w: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.dumpyLine,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ts(12.5, w: FontWeight.w500, c: C.ink.withOpacity(0.75)),
                  ),
                ],
              ),
            ),
            Align(
              alignment: const Alignment(0, 0.38),
              child: Dumpy(mood: s.dumpy.mood, size: 128),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: GestureDetector(
                  onTap: onStart,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: C.ink,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.play_arrow_rounded,
                            color: Colors.white, size: 20),
                        const SizedBox(width: 6),
                        Text(
                          s.t('start_focus'),
                          style: ts(14, w: FontWeight.w700, c: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HillsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cloud = Paint()..color = Colors.white.withOpacity(0.45);
    canvas.drawOval(Rect.fromLTWH(w * 0.08, h * 0.30, w * 0.26, h * 0.05), cloud);
    canvas.drawOval(Rect.fromLTWH(w * 0.66, h * 0.36, w * 0.24, h * 0.045), cloud);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.78, h * 0.86), width: w * 1.1, height: h * 0.5),
      Paint()..color = const Color(0xFFA6BF5A),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.2, h * 0.95), width: w * 1.2, height: h * 0.46),
      Paint()..color = C.olive,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _QuickCard extends StatelessWidget {
  const _QuickCard({
    required this.color,
    required this.heading,
    required this.title,
    required this.sub,
    required this.tag,
    required this.tagColor,
  });

  final Color color;
  final String heading;
  final String title;
  final String sub;
  final String tag;
  final Color tagColor;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Container(
      width: 172,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(heading, style: ts(11.5, w: FontWeight.w500, c: C.ink.withOpacity(0.55))),
          const SizedBox(height: 4),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ts(15, w: FontWeight.w700, h: 1.2),
          ),
          const SizedBox(height: 4),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ts(12, w: FontWeight.w500, c: C.ink.withOpacity(0.6)),
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(s.t('today'), style: ts(11.5, w: FontWeight.w500, c: C.ink.withOpacity(0.45))),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    tag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(11.5, w: FontWeight.w700, c: tagColor),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Learning plan" card from the education reference: three counters, a big
/// percentage and a curve of recent weeks.
class _PlanCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final total = s.topicsTotal;
    final done = s.topicsDone;
    final pct = (s.roadmap.overallProgress * 100).round();
    return StudeCard(
      color: const Color(0xFFFBF7DC),
      radius: 30,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.t('learning_plan'), style: ts(22, w: FontWeight.w700)),
          const SizedBox(height: 14),
          Row(
            children: [
              _Counter(
                icon: Icons.menu_book_rounded,
                color: const Color(0xFFBFE6DC),
                value: total,
                label: s.t('total'),
              ),
              const SizedBox(width: 12),
              _Counter(
                icon: Icons.check_rounded,
                color: C.pink,
                value: done,
                label: s.t('done'),
              ),
              const SizedBox(width: 12),
              _Counter(
                icon: Icons.hourglass_bottom_rounded,
                color: const Color(0xFFE5E3DA),
                value: total - done,
                label: s.t('left'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text('$pct%', style: ts(52, w: FontWeight.w800)),
          Text(s.t('avg_progress'), style: ts(13, w: FontWeight.w500, c: C.mute)),
          const SizedBox(height: 8),
          CurveChart(
            values: s.weeklyTotals(8),
            color: const Color(0xFFE5576F),
            tooltipColor: C.ink,
            height: 120,
          ),
        ],
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(icon, size: 22, color: C.ink),
            ),
            const SizedBox(height: 8),
            Text('$value', style: ts(20, w: FontWeight.w800)),
            Text(label, style: ts(11.5, w: FontWeight.w500, c: C.mute)),
          ],
        ),
      );
}


void _go(BuildContext context, Widget w) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

class _Shortcut extends StatelessWidget {
  const _Shortcut(this.icon, this.label, this.color, this.onTap);

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Icon(icon, size: 22),
                const SizedBox(height: 4),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(12, w: FontWeight.w600)),
              ],
            ),
          ),
        ),
      );
}
