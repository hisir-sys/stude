import 'package:stude_core/stude_core.dart';
import 'package:test/test.dart';

const chapters = [
  MatchChapter(id: 'p1', subjectId: 'phy', name: 'Light - Reflection and Refraction', topics: ['Reflection of light by spherical mirrors', 'Refraction of light', 'Lens formula']),
  MatchChapter(id: 'p2', subjectId: 'phy', name: 'Electricity', topics: ['Ohm law', 'Electric current and circuit', 'Resistance']),
  MatchChapter(id: 'c1', subjectId: 'chem', name: 'Acids, Bases and Salts', topics: ['pH scale', 'Neutralisation']),
  MatchChapter(id: 'm1', subjectId: 'math', name: 'Quadratic Equations', topics: ['Roots of quadratic equation', 'Discriminant']),
];

void main() {
  final m = SyllabusMatcher(chapters);

  test('matches a question to its chapter', () {
    final h = m.match('State Ohm law and define resistance of a conductor');
    expect(h.first.chapterId, 'p2');
  });

  test('scan finds chapters from a syllabus list', () {
    final hits = m.scan('Syllabus for half yearly\n- Electricity, Light\n- Acids bases and salts\n- Dance');
    final ids = hits.map((h) => h.chapterId).toSet();
    expect(ids, containsAll(['p1', 'p2', 'c1']));
    expect(ids.contains('m1'), isFalse);
  });

  test('unknown text matches nothing', () {
    expect(m.match('hello there'), isEmpty);
  });

  test('subject filter limits results', () {
    expect(m.match('reflection of light', subjectId: 'chem'), isEmpty);
  });

  test('paper analyzer splits questions and ranks weak chapters', () {
    const paper = '''
1. State Ohm law and define resistance. [3]
2. What is the pH scale used for? (2 marks)
3. Find the discriminant of a quadratic equation x2+3x+2. [2]
''';
    final a = PaperAnalyzer(m);
    final qs = a.split(paper);
    expect(qs.length, 3);
    expect(qs[0].chapterId, 'p2');
    expect(qs[0].maxMarks, 3);
    expect(qs[1].chapterId, 'c1');
    qs[0].gotMarks = 0;
    qs[2].gotMarks = 1;
    final weak = PaperAnalyzer.weakChapters(qs);
    expect(weak.first.chapterId, 'p2');
    expect(weak.first.lost, 3);
    expect(weak.map((w) => w.chapterId), isNot(contains('c1')));
  });

  test('exam scope round trips json', () {
    final s = ExamScope(id: 'a', name: 'Half-yearly', chapterIds: {'p2', 'p1'});
    final back = ExamScope.fromJson(s.toJson());
    expect(back.chapterIds, {'p1', 'p2'});
    expect(back.name, 'Half-yearly');
  });
}
