import 'package:stude_core/stude_core.dart';
import 'package:test/test.dart';

Roadmap _sample() => const Roadmap([
      Subject(id: 'math', name: 'Maths', chapters: [
        Chapter(
          id: 'm1',
          name: 'Real Numbers',
          avgMarks: 6,
          effort: 2,
          topics: [
            Topic(id: 'm1a', title: 'Euclid'),
            Topic(id: 'm1b', title: 'Irrationals'),
          ],
        ),
        Chapter(
          id: 'm2',
          name: 'Polynomials',
          avgMarks: 4,
          effort: 3,
          topics: [Topic(id: 'm2a', title: 'Zeroes')],
        ),
      ]),
    ]);

void main() {
  test('students can add their own topic', () {
    final r = _sample().addTopic('m1', id: 'c1', title: '  My shortcut  ');
    final t = r.findTopic('c1')!;
    expect(t.topic.title, 'My shortcut');
    expect(t.topic.isCustom, isTrue);
    expect(t.chapter.id, 'm1');
  });

  test('blank titles are ignored', () {
    final r = _sample().addTopic('m1', id: 'c1', title: '   ');
    expect(r.findTopic('c1'), isNull);
  });

  test('rename and remove topics', () {
    var r = _sample().renameTopic('m1a', 'Euclid division');
    expect(r.findTopic('m1a')!.topic.title, 'Euclid division');
    r = r.removeTopic('m1a');
    expect(r.findTopic('m1a'), isNull);
    expect(r.findChapter('m1')!.chapter.topics, hasLength(1));
  });

  test('reordering follows ReorderableListView rules', () {
    final r = _sample().moveTopic('m1', 0, 2);
    final ids = [for (final t in r.findChapter('m1')!.chapter.topics) t.id];
    expect(ids, ['m1b', 'm1a']);
  });

  test('progress is weighted by marks', () {
    final r = _sample().setStatus('m1a', TopicStatus.done);
    expect(r.findChapter('m1')!.chapter.progress, 0.5);
    // (6 marks * 0.5 + 4 marks * 0) / 10 marks
    expect(r.subjectById('math')!.progress, closeTo(0.3, 1e-9));
  });

  test('studying a topic starts it', () {
    final r = _sample().addStudiedSeconds('m2a', 1500);
    final t = r.findTopic('m2a')!.topic;
    expect(t.status, TopicStatus.inProgress);
    expect(t.studiedSeconds, 1500);
  });

  test('a finished topic stays finished when more time is logged', () {
    final r = _sample()
        .setStatus('m2a', TopicStatus.revised)
        .addStudiedSeconds('m2a', 600);
    expect(r.findTopic('m2a')!.topic.status, TopicStatus.revised);
  });

  test('custom chapters and subjects', () {
    final r = _sample()
        .addSubject(id: 'cs', name: 'Computer Science')
        .addChapter('cs', id: 'cs1', name: 'Python', effort: 4);
    expect(r.subjectById('cs')!.chapters.single.name, 'Python');
    expect(r.findChapter('cs1')!.chapter.isCustom, isTrue);
  });

  test('rating a chapter', () {
    final r = _sample().rateChapter('m1', ChapterRating.weak);
    expect(r.findChapter('m1')!.chapter.rating, ChapterRating.weak);
  });

  test('json round trip', () {
    final r = _sample()
        .addTopic('m1', id: 'c1', title: 'Mine')
        .setStatus('m1a', TopicStatus.done)
        .rateChapter('m2', ChapterRating.good);
    final copy = Roadmap.fromJson(r.toJson());
    expect(copy.toJson(), r.toJson());
  });

  test('effort vs marks quadrants', () {
    const r = Roadmap([
      Subject(id: 's', name: 'S', chapters: [
        Chapter(id: 'a', name: 'A', avgMarks: 10, effort: 2),
        Chapter(id: 'b', name: 'B', avgMarks: 10, effort: 5),
        Chapter(id: 'c', name: 'C', avgMarks: 2, effort: 1),
        Chapter(id: 'd', name: 'D', avgMarks: 2, effort: 5),
      ]),
    ]);
    final q = {for (final p in effortVsMarks(r)) p.chapterId: p.quadrant};
    expect(q['a'], Quadrant.doFirst);
    expect(q['b'], Quadrant.bigRocks);
    expect(q['c'], Quadrant.quickWins);
    expect(q['d'], Quadrant.later);
  });
}
