/// A named part of the syllabus a student is being tested on, for example
/// "Half-yearly" or "Unit test 2". Lives only on the phone.
class ExamScope {
  const ExamScope({required this.id, required this.name, required this.chapterIds});

  final String id;
  final String name;
  final Set<String> chapterIds;

  ExamScope copyWith({String? name, Set<String>? chapterIds}) => ExamScope(
        id: id,
        name: name ?? this.name,
        chapterIds: chapterIds ?? this.chapterIds,
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'chapters': chapterIds.toList()..sort()};

  factory ExamScope.fromJson(Map<String, dynamic> j) => ExamScope(
        id: j['id'] as String,
        name: j['name'] as String,
        chapterIds: {for (final c in (j['chapters'] as List)) c as String},
      );
}
