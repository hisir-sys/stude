import 'package:stude_core/stude_core.dart';
import 'package:test/test.dart';

Topic _t(String id) => Topic(id: id, title: id);

Roadmap _roadmap() => Roadmap([
      Subject(id: 'math', name: 'Maths', chapters: [
        Chapter(
          id: 'weak',
          name: 'Weak',
          avgMarks: 10,
          effort: 3,
          rating: ChapterRating.weak,
          topics: [_t('w1'), _t('w2'), _t('w3')],
        ),
        Chapter(
          id: 'good',
          name: 'Good',
          avgMarks: 10,
          effort: 3,
          rating: ChapterRating.good,
          topics: [_t('g1'), _t('g2'), _t('g3')],
        ),
      ]),
      Subject(id: 'sci', name: 'Science', chapters: [
        Chapter(
          id: 's1',
          name: 'S1',
          avgMarks: 8,
          effort: 3,
          topics: [_t('s1a'), _t('s1b')],
        ),
      ]),
    ]);

void main() {
  final today = DateTime(2026, 12, 16);
  final mathExam = DateTime(2027, 1, 20);
  final sciExam = DateTime(2027, 2, 3);
  final exams = {'math': mathExam, 'sci': sciExam};
  const planner = StudyPlanner();

  Iterable<({DateTime day, PlanSlice slice})> allSlices(StudyPlan p) sync* {
    for (final d in p.days) {
      for (final s in d.slices) {
        yield (day: d.date, slice: s);
      }
    }
  }

  test('every day uses exactly the daily budget', () {
    final plan = planner.plan(
      roadmap: _roadmap(),
      examDates: exams,
      today: today,
      minutesPerDay: 180,
    );
    expect(plan.days, hasLength(daysBetween(today, sciExam)));
    expect(plan.days.every((d) => d.minutes == 180), isTrue);
    expect(plan.overloaded, isFalse);
  });

  test('nothing is planned on or after a subject\'s exam day', () {
    final plan = planner.plan(
      roadmap: _roadmap(),
      examDates: exams,
      today: today,
      minutesPerDay: 180,
    );
    for (final e in allSlices(plan)) {
      final exam = e.slice.subjectId == 'math' ? mathExam : sciExam;
      expect(e.day.isBefore(exam), isTrue);
    }
  });

  test('the last days before an exam are revision', () {
    final plan = planner.plan(
      roadmap: _roadmap(),
      examDates: exams,
      today: today,
      minutesPerDay: 180,
    );
    final revisionStart = DateTime(2027, 1, 17); // 3 days before math
    for (final e in allSlices(plan).where((e) => e.slice.subjectId == 'math')) {
      expect(e.slice.isRevision, !e.day.isBefore(revisionStart));
    }
  });

  test('a weak chapter gets more time than a good one of equal size', () {
    final plan = planner.plan(
      roadmap: _roadmap(),
      examDates: exams,
      today: today,
      minutesPerDay: 180,
    );
    int study(String chapter) => allSlices(plan)
        .where((e) => e.slice.chapterId == chapter && !e.slice.isRevision)
        .fold(0, (a, e) => a + e.slice.minutes);
    expect(study('weak'), greaterThan(study('good')));
  });

  test('finished topics get no study time', () {
    final done = _roadmap()
        .setStatus('s1a', TopicStatus.done)
        .setStatus('s1b', TopicStatus.done);
    final plan = planner.plan(
      roadmap: done,
      examDates: exams,
      today: today,
      minutesPerDay: 180,
    );
    final sciStudy = allSlices(plan)
        .where((e) => e.slice.subjectId == 'sci' && !e.slice.isRevision);
    expect(sciStudy, isEmpty);
  });

  test('too little time is flagged', () {
    final plan = planner.plan(
      roadmap: _roadmap(),
      examDates: exams,
      today: today,
      minutesPerDay: 10,
    );
    expect(plan.overloaded, isTrue);
  });

  test('exams in the past and subjects without a date are ignored', () {
    final plan = planner.plan(
      roadmap: _roadmap(),
      examDates: {'math': DateTime(2026, 12, 15)},
      today: today,
      minutesPerDay: 180,
    );
    expect(plan.days, isEmpty);
  });

  test('no minutes means no plan', () {
    final plan = planner.plan(
      roadmap: _roadmap(),
      examDates: exams,
      today: today,
      minutesPerDay: 0,
    );
    expect(plan.days, isEmpty);
  });

  test('topics of a subject appear in roadmap order', () {
    final plan = planner.plan(
      roadmap: _roadmap(),
      examDates: {'sci': sciExam},
      today: today,
      minutesPerDay: 120,
    );
    final order = <String>[];
    for (final e in allSlices(plan)) {
      final id = e.slice.topicId;
      if (id != null && !order.contains(id)) order.add(id);
    }
    expect(order, ['s1a', 's1b']);
  });
}
