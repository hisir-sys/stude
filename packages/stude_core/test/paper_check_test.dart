import 'package:stude_core/stude_core.dart';
import 'package:test/test.dart';

const chapters = [
  MatchChapter(id: 'p2', subjectId: 'phy', name: 'Electricity', topics: ['Ohm law', 'Electric current and circuit', 'Resistance']),
  MatchChapter(id: 'c1', subjectId: 'chem', name: 'Acids, Bases and Salts', topics: ['pH scale', 'Neutralisation']),
  MatchChapter(id: 'm1', subjectId: 'math', name: 'Quadratic Equations', topics: ['Roots of quadratic equation', 'Discriminant']),
];

const paper = '''
SECTION A (1 mark each)
1. The pH of a neutral solution is
(a) 0 (b) 7 (c) 14 (d) 1
2 Assertion: Ohm law holds for all conductors. Reason: Resistance is constant.
SECTION B
3) Calculate the discriminant of the quadratic equation 2x2 + 3x + 1 = 0. [2]
Q4. Explain neutralisation with an example of an everyday use and
why the reaction is exothermic in nature. (5 marks)
''';

void main() {
  final a = PaperAnalyzer(SyllabusMatcher(chapters));

  test('numbers, marks and chapters are separated', () {
    final qs = a.split(paper);
    expect(qs.map((q) => q.number), ['1', '2', '3', '4']);
    expect(qs[0].maxMarks, 1); // from the section header
    expect(qs[2].maxMarks, 2);
    expect(qs[3].maxMarks, 5);
    expect(qs[0].chapterId, 'c1');
    expect(qs[1].chapterId, 'p2');
    expect(qs[2].chapterId, 'm1');
    expect(qs[3].chapterId, 'c1');
  });

  test('a real board-style paper: header, instructions, SECTION - A', () {
    const real = '''
PRE-BOARD EXAMINATION - 2
Class X  Science
Time allowed: 3 Hours   Max. Marks: 80
General Instructions:
1. This question paper contains 39 questions. All questions are compulsory.
2. Question paper is divided into five sections - A, B, C, D and E.
3. There is no overall choice. However, internal choice has been provided.
SECTION - A
Section A consists of 20 questions of 1 mark each.
1. The pH of a neutral solution is
(a) 0 (b) 7 (c) 14 (d) 1
2. Assertion: Ohm law holds for all conductors. Reason: Resistance is constant.
SECTION - B
Section B consists of 6 questions of 2 marks each.
3. Calculate the discriminant of the quadratic equation 2x2 + 3x + 1 = 0.
4. Explain neutralisation with an example of an everyday use.
''';
    final qs = a.split(real);
    expect(qs.map((q) => q.number), ['1', '2', '3', '4']);
    expect(qs[0].maxMarks, 1);
    expect(qs[2].maxMarks, 2);
    expect(qs.any((q) => q.text.contains('Max. Marks')), isFalse);
  });

  test('instruction block with no section line before the questions', () {
    const t = '''
Time: 3 Hours Max. Marks: 80
General Instructions
Read the following instructions carefully.
State the pH of a neutral solution?
Calculate the discriminant of the quadratic equation 2x2 + 3x + 1 = 0.
Explain neutralisation with an example of an everyday use.
Why does Ohm law hold for a metallic conductor?
''';
    final qs = a.split(t);
    expect(qs.length >= 3, isTrue);
    expect(qs.any((q) => q.text.contains('Max. Marks')), isFalse);
  });

  test('numbers out of order and 1 read as l still split', () {
    const t = '''
l. State Ohm law and write its formula.
5 Why is neutralisation exothermic in nature?
9 Calculate the discriminant of 2x2 + 3x + 1 = 0.
12 Define resistance and give its unit.
''';
    final qs = a.split(t);
    expect(qs.length, 4);
  });

  test('boxed question table: borders, l for 1, marks column, options', () {
    const t = '''
KENDRIYA VIDYALAYA SANGATHAN
ERNAKULAM REGION
First Pre- Board examination 2026-27
Class: X Subject: SCIENCE
Max.Marks: 80 Time: 3 hrs
General Instructions:
(i) This question paper consists of 39 questions in 3 sections. Section A is Biology,
Section B is Chemistry and Section C is Physics.
(ii) All questions are compulsory. However, an internal choice is provided in some
questions. A student is expected to attempt only one of the alternatives in these
questions.
= SECTION A
l When a person consumes a meal rich in boiled rice which component of the 1
digestive system initiates the chemical breakdown and what is the optimal
chemical environment required for it?
a) Stomach in an acidic medium provided by HCl.
b) Small intestine in an alkaline medium provided by bile juice.
| c) Liver in a neutral medium provided by bile juice.
| d) Mouth cavity in a slightly alkaline or neutral medium aided by saliva.
| 2 During which of the following stages of the circulation of blood in a normal 1
human being, the oxygenated blood is pumped to all parts of the body?
a) Contraction of the left atrium.
b) Contraction of the left ventricle.
c) Relaxation of the right atrium.
d) Relaxation of the right ventricle.
3 There was a cerebellar dysfunction in a patient. Which of the following 1
activities will get disturbed in the patient as a result of this?
a) Salivation b) Hunger control
c) Posture and balance d0 Regulation of blood pressure
| 4 An organism which can reproduce by two asexual reproduction methods, one 1
similar to reproduction in yeast and other similar to the reproduction in
Planaria is
a) Spirogyra b) Bryophyllum c) Hydra d) Sea anemone
5 Which of the following is the correct sequence of events of sexual 1
reproduction in a flower?
a) Pollination, fertilization, seed, embryo
b) Seed, embryo, fertilization, pollination
c) Pollination, fertilization, embryo, seed
d) embryo, seed Pollination, fertilization
6 A zygote which has inherited an X chromosome from the father will develop 1
into
A) Baby Boy b) Baby girl c) Adult d) Either boy or girl
''';
    final qs = a.split(t);
    expect(qs.map((q) => q.number).toList(), ['1', '2', '3', '4', '5', '6']);
    expect(qs.every((q) => q.maxMarks == 1), isTrue);
    expect(qs.first.type, QType.mcq);
    expect(qs.any((q) => q.text.contains('Max.Marks')), isFalse);
  });

  test('question types are recognised', () {
    final qs = a.split(paper);
    expect(qs[0].type, QType.mcq);
    expect(qs[1].type, QType.assertion);
    expect(qs[2].type, QType.numerical);
    expect(qs[3].type, QType.longAnswer);
  });

  test('sub-topics are found', () {
    final qs = a.split(paper);
    expect(qs[2].topic, 'Discriminant');
    expect(qs[3].topic, 'Neutralisation');
  });

  test('a decimal at the start of a line is not a new question', () {
    final qs = a.split('1. Find the resistance of a wire of 2.5 mm\n2.5 ohm is its length. [2]');
    expect(qs.length, 1);
  });

  test('weak sub-topics and question types are ranked', () {
    final qs = a.split(paper);
    qs[3].wrong = true;
    qs[2].wrong = true;
    final topics = PaperAnalyzer.weakTopics(qs);
    expect(topics.first.topic, 'Neutralisation');
    expect(topics.first.lost, 5);
    final types = PaperAnalyzer.byType(qs);
    expect(types.where((t) => t.wrong > 0).map((t) => t.type), containsAll([QType.longAnswer, QType.numerical]));
    expect(types.firstWhere((t) => t.type == QType.mcq).wrong, 0);
  });

  test('instructions at the top are not questions and numbering restarts', () {
    const p = '''
General Instructions:
1. This question paper contains 5 questions.
2. All questions are compulsory.
3. Use of calculators is not permitted.
SECTION A
1. The pH of a neutral solution is
(a) 0 (b) 7 (c) 14 (d) 1
2. State Ohm law. [2]
3. Find the discriminant of 2x2 + 3x + 1 = 0. [2]
''';
    final qs = a.split(p);
    expect(qs.length, 3);
    expect(qs.first.chapterId, 'c1');
  });

  test('several questions on one OCR line are separated', () {
    final qs = a.split('1. State Ohm law. [2] 2. What is the pH scale used for? [2] 3. Find the discriminant of 2x2 + 3x + 1 = 0. [2]');
    expect(qs.length, 3);
    expect(qs.map((q) => q.chapterId), ['p2', 'c1', 'm1']);
  });

  test('a number on its own line starts a question', () {
    final qs = a.split('1.\nState Ohm law and define resistance. [3]\n2.\nWhat is the pH scale used for? [2]\n3.\nFind the discriminant of 2x2 + 3x + 1 = 0. [2]');
    expect(qs.length, 3);
  });

  test('without any numbers the questions are split by their wording', () {
    const p = '''
State Ohm law and define resistance. [3]
What is the pH scale used for? [2]
Find the discriminant of the quadratic equation 2x2 + 3x + 1 = 0. [2]
''';
    final qs = a.split(p);
    expect(qs.length, 3);
    expect(qs.map((q) => q.number), ['1', '2', '3']);
  });
}
