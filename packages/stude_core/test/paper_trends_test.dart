import 'package:stude_core/stude_core.dart';
import 'package:test/test.dart';

void main() {
  final records = [
    const QuestionRecord(year: 2023, chapterId: 'ch1', marks: 4),
    const QuestionRecord(year: 2024, chapterId: 'ch1', marks: 6),
    const QuestionRecord(year: 2025, chapterId: 'ch1', marks: 8),
    const QuestionRecord(
      year: 2024,
      chapterId: 'ch2',
      marks: 3,
      type: QuestionType.mcq,
    ),
  ];

  test('average, slope and projection', () {
    final t = PaperTrends.analyze(records)['ch1']!;
    expect(t.avgMarks, closeTo(6, 1e-9));
    expect(t.slope, closeTo(2, 1e-9));
    expect(t.projectedMarks, closeTo(10, 1e-9));
    expect(t.direction, TrendDirection.rising);
    expect(t.frequency, 1);
  });

  test('years without a question count as zero marks', () {
    final t = PaperTrends.analyze(records)['ch2']!;
    expect(t.avgMarks, closeTo(1, 1e-9));
    expect(t.yearsAppeared, 1);
    expect(t.yearsConsidered, 3);
    expect(t.frequency, closeTo(1 / 3, 1e-9));
    expect(t.direction, TrendDirection.steady);
    expect(t.typeShare[QuestionType.mcq], closeTo(1, 1e-9));
  });

  test('chapters that never appeared still get an entry', () {
    final t =
        PaperTrends.analyze(records, chapterIds: ['ch3'])['ch3']!;
    expect(t.avgMarks, 0);
    expect(t.projectedMarks, 0);
    expect(t.typeShare, isEmpty);
  });

  test('no records, no trends', () {
    expect(PaperTrends.analyze(const []), isEmpty);
  });
}
