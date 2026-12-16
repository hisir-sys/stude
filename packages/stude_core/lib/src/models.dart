/// How the student feels about a chapter. Set on onboarding, editable later.
enum ChapterRating { weak, ok, good }

enum TopicStatus { notStarted, inProgress, done, revised }

extension TopicStatusX on TopicStatus {
  /// Share of the topic that counts as finished, for progress bars.
  double get progress => switch (this) {
        TopicStatus.notStarted => 0.0,
        TopicStatus.inProgress => 0.5,
        TopicStatus.done => 1.0,
        TopicStatus.revised => 1.0,
      };
}

/// Calendar-day helpers. All app dates are local calendar days.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Whole calendar days from [from] to [to] (negative if [to] is earlier).
int daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day))
        .inDays;

/// One block of focused study. Created by the focus engine, stored on-device.
class StudySession {
  const StudySession({
    required this.startedAt,
    required this.endedAt,
    required this.seconds,
    required this.completed,
    this.topicId,
    this.distractions = 0,
  });

  final String? topicId;
  final DateTime startedAt;
  final DateTime endedAt;

  /// Credited focus time. Paused time and time away from the app is excluded.
  final int seconds;

  /// True if the full focus block was finished, false if the student stopped early.
  final bool completed;

  /// How many times the student left the app for longer than the grace period.
  final int distractions;

  int get minutes => seconds ~/ 60;

  Map<String, dynamic> toJson() => {
        'topicId': topicId,
        'startedAt': startedAt.millisecondsSinceEpoch,
        'endedAt': endedAt.millisecondsSinceEpoch,
        'seconds': seconds,
        'completed': completed,
        'distractions': distractions,
      };

  factory StudySession.fromJson(Map<String, dynamic> j) => StudySession(
        topicId: j['topicId'] as String?,
        startedAt: DateTime.fromMillisecondsSinceEpoch(j['startedAt'] as int),
        endedAt: DateTime.fromMillisecondsSinceEpoch(j['endedAt'] as int),
        seconds: j['seconds'] as int,
        completed: j['completed'] as bool,
        distractions: (j['distractions'] as int?) ?? 0,
      );
}
