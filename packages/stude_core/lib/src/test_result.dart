/// A checked paper saved to the stats screen.
class TestResult {
  TestResult({
    required this.id,
    required this.name,
    required this.date,
    required this.got,
    required this.total,
    this.weakChapters = const [],
    this.wrongCount = 0,
    this.questionCount = 0,
  });

  final String id;
  String name;
  final DateTime date;

  /// Marks scored and the marks the paper was out of.
  final double got;
  final double total;

  /// Names of the chapters that cost the most marks.
  final List<String> weakChapters;
  final int wrongCount;
  final int questionCount;

  /// 0..100
  double get percent => total <= 0 ? 0 : (got / total * 100).clamp(0, 100).toDouble();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'date': date.toIso8601String(),
        'got': got,
        'total': total,
        'weak': weakChapters,
        'wrong': wrongCount,
        'qs': questionCount,
      };

  factory TestResult.fromJson(Map<String, dynamic> j) => TestResult(
        id: j['id'] as String,
        name: j['name'] as String,
        date: DateTime.parse(j['date'] as String),
        got: (j['got'] as num).toDouble(),
        total: (j['total'] as num).toDouble(),
        weakChapters: [for (final x in (j['weak'] as List? ?? const [])) x as String],
        wrongCount: (j['wrong'] as num?)?.toInt() ?? 0,
        questionCount: (j['qs'] as num?)?.toInt() ?? 0,
      );
}
