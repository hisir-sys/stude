import 'dart:math' as math;

import 'models.dart';

/// A study unit inside a chapter. Students can add, rename, remove and reorder
/// topics freely, so the roadmap is theirs, not just CBSE's.
class Topic {
  const Topic({
    required this.id,
    required this.title,
    this.status = TopicStatus.notStarted,
    this.isCustom = false,
    this.studiedSeconds = 0,
  });

  final String id;
  final String title;
  final TopicStatus status;
  final bool isCustom;
  final int studiedSeconds;

  Topic copyWith({String? title, TopicStatus? status, int? studiedSeconds}) =>
      Topic(
        id: id,
        title: title ?? this.title,
        status: status ?? this.status,
        isCustom: isCustom,
        studiedSeconds: studiedSeconds ?? this.studiedSeconds,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'status': status.name,
        'isCustom': isCustom,
        'studiedSeconds': studiedSeconds,
      };

  factory Topic.fromJson(Map<String, dynamic> j) => Topic(
        id: j['id'] as String,
        title: j['title'] as String,
        status: TopicStatus.values.byName(j['status'] as String),
        isCustom: (j['isCustom'] as bool?) ?? false,
        studiedSeconds: (j['studiedSeconds'] as int?) ?? 0,
      );
}

class Chapter {
  const Chapter({
    required this.id,
    required this.name,
    this.topics = const [],
    this.avgMarks = 0,
    this.effort = 3,
    this.rating = ChapterRating.ok,
    this.isCustom = false,
  });

  final String id;
  final String name;
  final List<Topic> topics;

  /// Average marks this chapter carries in the paper (from paper trends).
  final double avgMarks;

  /// 1 (light) to 5 (heavy). Set when the content is curated.
  final int effort;
  final ChapterRating rating;
  final bool isCustom;

  double get progress => topics.isEmpty
      ? 0
      : topics.fold(0.0, (a, t) => a + t.status.progress) / topics.length;

  Chapter copyWith({
    String? name,
    List<Topic>? topics,
    double? avgMarks,
    int? effort,
    ChapterRating? rating,
  }) =>
      Chapter(
        id: id,
        name: name ?? this.name,
        topics: topics ?? this.topics,
        avgMarks: avgMarks ?? this.avgMarks,
        effort: effort ?? this.effort,
        rating: rating ?? this.rating,
        isCustom: isCustom,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'topics': [for (final t in topics) t.toJson()],
        'avgMarks': avgMarks,
        'effort': effort,
        'rating': rating.name,
        'isCustom': isCustom,
      };

  factory Chapter.fromJson(Map<String, dynamic> j) => Chapter(
        id: j['id'] as String,
        name: j['name'] as String,
        topics: [
          for (final t in (j['topics'] as List))
            Topic.fromJson(Map<String, dynamic>.from(t as Map)),
        ],
        avgMarks: (j['avgMarks'] as num).toDouble(),
        effort: j['effort'] as int,
        rating: ChapterRating.values.byName(j['rating'] as String),
        isCustom: (j['isCustom'] as bool?) ?? false,
      );
}

class Subject {
  const Subject({
    required this.id,
    required this.name,
    this.chapters = const [],
    this.isCustom = false,
  });

  final String id;
  final String name;
  final List<Chapter> chapters;
  final bool isCustom;

  /// Syllabus done, weighted by the marks each chapter carries, so finishing
  /// a heavy chapter moves the bar more than a light one.
  double get progress {
    if (chapters.isEmpty) return 0;
    final marks = chapters.fold(0.0, (a, c) => a + c.avgMarks);
    if (marks <= 0) {
      return chapters.fold(0.0, (a, c) => a + c.progress) / chapters.length;
    }
    return chapters.fold(0.0, (a, c) => a + c.avgMarks * c.progress) / marks;
  }

  Subject copyWith({String? name, List<Chapter>? chapters}) => Subject(
        id: id,
        name: name ?? this.name,
        chapters: chapters ?? this.chapters,
        isCustom: isCustom,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'chapters': [for (final c in chapters) c.toJson()],
        'isCustom': isCustom,
      };

  factory Subject.fromJson(Map<String, dynamic> j) => Subject(
        id: j['id'] as String,
        name: j['name'] as String,
        chapters: [
          for (final c in (j['chapters'] as List))
            Chapter.fromJson(Map<String, dynamic>.from(c as Map)),
        ],
        isCustom: (j['isCustom'] as bool?) ?? false,
      );
}

/// The student's whole syllabus tree. Immutable: every change returns a new
/// [Roadmap], which keeps state management and undo simple.
/// Ids for new items come from the caller, so this stays deterministic.
class Roadmap {
  const Roadmap(this.subjects);

  static const empty = Roadmap([]);

  final List<Subject> subjects;

  double get overallProgress => subjects.isEmpty
      ? 0
      : subjects.fold(0.0, (a, s) => a + s.progress) / subjects.length;

  Subject? subjectById(String id) {
    for (final s in subjects) {
      if (s.id == id) return s;
    }
    return null;
  }

  ({Subject subject, Chapter chapter})? findChapter(String chapterId) {
    for (final s in subjects) {
      for (final c in s.chapters) {
        if (c.id == chapterId) return (subject: s, chapter: c);
      }
    }
    return null;
  }

  ({Subject subject, Chapter chapter, Topic topic})? findTopic(String topicId) {
    for (final s in subjects) {
      for (final c in s.chapters) {
        for (final t in c.topics) {
          if (t.id == topicId) return (subject: s, chapter: c, topic: t);
        }
      }
    }
    return null;
  }

  // ---- edits -------------------------------------------------------------

  Roadmap addSubject({required String id, required String name}) {
    final n = name.trim();
    if (n.isEmpty) return this;
    return Roadmap([...subjects, Subject(id: id, name: n, isCustom: true)]);
  }

  Roadmap addChapter(
    String subjectId, {
    required String id,
    required String name,
    int effort = 3,
    double avgMarks = 0,
  }) {
    final n = name.trim();
    if (n.isEmpty) return this;
    return _mapSubject(
      subjectId,
      (s) => s.copyWith(chapters: [
        ...s.chapters,
        Chapter(
          id: id,
          name: n,
          effort: effort,
          avgMarks: avgMarks,
          isCustom: true,
        ),
      ]),
    );
  }

  Roadmap addTopic(
    String chapterId, {
    required String id,
    required String title,
  }) {
    final n = title.trim();
    if (n.isEmpty) return this;
    return _mapChapter(
      chapterId,
      (c) => c.copyWith(topics: [
        ...c.topics,
        Topic(id: id, title: n, isCustom: true),
      ]),
    );
  }

  Roadmap renameTopic(String topicId, String title) {
    final n = title.trim();
    if (n.isEmpty) return this;
    return _mapTopic(topicId, (t) => t.copyWith(title: n));
  }

  Roadmap removeTopic(String topicId) => _mapTopic(topicId, (_) => null);

  /// [newIndex] is the position before removal, like Flutter's ReorderableListView.
  Roadmap moveTopic(String chapterId, int oldIndex, int newIndex) {
    return _mapChapter(chapterId, (c) {
      if (oldIndex < 0 || oldIndex >= c.topics.length) return c;
      final list = [...c.topics];
      final t = list.removeAt(oldIndex);
      var n = newIndex;
      if (n > oldIndex) n -= 1;
      n = math.max(0, math.min(list.length, n));
      list.insert(n, t);
      return c.copyWith(topics: list);
    });
  }

  Roadmap setStatus(String topicId, TopicStatus status) =>
      _mapTopic(topicId, (t) => t.copyWith(status: status));

  /// Adds focus time to a topic. A topic not yet started becomes "in progress".
  Roadmap addStudiedSeconds(String topicId, int seconds) =>
      _mapTopic(
        topicId,
        (t) => t.copyWith(
          studiedSeconds: t.studiedSeconds + seconds,
          status: t.status == TopicStatus.notStarted
              ? TopicStatus.inProgress
              : t.status,
        ),
      );

  Roadmap rateChapter(String chapterId, ChapterRating rating) =>
      _mapChapter(chapterId, (c) => c.copyWith(rating: rating));

  // ---- json --------------------------------------------------------------

  Map<String, dynamic> toJson() => {
        'subjects': [for (final s in subjects) s.toJson()],
      };

  factory Roadmap.fromJson(Map<String, dynamic> j) => Roadmap([
        for (final s in (j['subjects'] as List))
          Subject.fromJson(Map<String, dynamic>.from(s as Map)),
      ]);

  // ---- helpers -----------------------------------------------------------

  Roadmap _mapSubject(String id, Subject Function(Subject) f) =>
      Roadmap([for (final s in subjects) s.id == id ? f(s) : s]);

  Roadmap _mapChapter(String chapterId, Chapter Function(Chapter) f) =>
      Roadmap([
        for (final s in subjects)
          s.copyWith(chapters: [
            for (final c in s.chapters) c.id == chapterId ? f(c) : c,
          ]),
      ]);

  /// [f] returns the replacement topic, or null to remove it.
  Roadmap _mapTopic(String topicId, Topic? Function(Topic) f) => Roadmap([
        for (final s in subjects)
          s.copyWith(chapters: [
            for (final c in s.chapters)
              c.copyWith(topics: _applyTopic(c.topics, topicId, f)),
          ]),
      ]);

  static List<Topic> _applyTopic(
    List<Topic> topics,
    String id,
    Topic? Function(Topic) f,
  ) {
    final out = <Topic>[];
    for (final t in topics) {
      if (t.id != id) {
        out.add(t);
        continue;
      }
      final n = f(t);
      if (n != null) out.add(n);
    }
    return out;
  }
}
