enum QuestionType {
  mcq,
  veryShort,
  short,
  long,
  caseBased,
  assertionReason,
  other,
}

/// One tagged question from a past paper. Produced offline by the content
/// pipeline, never by the app.
class QuestionRecord {
  const QuestionRecord({
    required this.year,
    required this.chapterId,
    required this.marks,
    this.type = QuestionType.other,
  });

  final int year;
  final String chapterId;
  final double marks;
  final QuestionType type;
}

enum TrendDirection { rising, steady, falling }

class ChapterTrend {
  const ChapterTrend({
    required this.chapterId,
    required this.avgMarks,
    required this.projectedMarks,
    required this.slope,
    required this.yearsAppeared,
    required this.yearsConsidered,
    required this.typeShare,
  });

  final String chapterId;

  /// Average marks per paper over all years considered.
  final double avgMarks;

  /// Straight-line estimate for the next paper. Treat as a hint, not a promise.
  final double projectedMarks;

  /// Change in marks per year (least-squares line).
  final double slope;
  final int yearsAppeared;
  final int yearsConsidered;

  /// Share of this chapter's marks by question type, summing to 1.
  final Map<QuestionType, double> typeShare;

  double get frequency =>
      yearsConsidered == 0 ? 0 : yearsAppeared / yearsConsidered;

  TrendDirection get direction => slope > 0.25
      ? TrendDirection.rising
      : (slope < -0.25 ? TrendDirection.falling : TrendDirection.steady);
}

class PaperTrends {
  const PaperTrends._();

  /// Per-chapter statistics. Years with no question for a chapter count as 0 marks.
  /// [chapterIds] lets chapters that never appeared show up with zeros.
  static Map<String, ChapterTrend> analyze(
    Iterable<QuestionRecord> records, {
    Iterable<String> chapterIds = const [],
  }) {
    final list = records.toList();
    final years = (list.map((r) => r.year).toSet().toList()..sort());
    if (years.isEmpty) return const {};

    final ids = <String>{...chapterIds, ...list.map((r) => r.chapterId)};
    final result = <String, ChapterTrend>{};

    for (final id in ids) {
      final mine = list.where((r) => r.chapterId == id).toList();
      final byYear = <int, double>{};
      final byType = <QuestionType, double>{};
      for (final r in mine) {
        byYear[r.year] = (byYear[r.year] ?? 0) + r.marks;
        byType[r.type] = (byType[r.type] ?? 0) + r.marks;
      }
      final ys = [for (final y in years) byYear[y] ?? 0.0];
      final n = years.length;
      final mean = ys.fold(0.0, (a, b) => a + b) / n;

      var slope = 0.0;
      var intercept = mean;
      if (n >= 2) {
        final xMean = years.fold(0.0, (a, b) => a + b) / n;
        var numer = 0.0;
        var denom = 0.0;
        for (var i = 0; i < n; i++) {
          final dx = years[i] - xMean;
          numer += dx * (ys[i] - mean);
          denom += dx * dx;
        }
        slope = denom == 0 ? 0 : numer / denom;
        intercept = mean - slope * xMean;
      }

      final maxY = ys.reduce((a, b) => a > b ? a : b);
      var projected = intercept + slope * (years.last + 1);
      if (projected < 0) projected = 0;
      if (projected > maxY * 1.5) projected = maxY * 1.5;

      final totalMarks = byType.values.fold(0.0, (a, b) => a + b);
      result[id] = ChapterTrend(
        chapterId: id,
        avgMarks: mean,
        projectedMarks: projected,
        slope: slope,
        yearsAppeared: byYear.length,
        yearsConsidered: n,
        typeShare: {
          if (totalMarks > 0)
            for (final e in byType.entries) e.key: e.value / totalMarks,
        },
      );
    }
    return result;
  }
}
