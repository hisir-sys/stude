import 'package:stude_core/stude_core.dart';

/// Decides which documents and notices belong to the subjects a student
/// picked. A title that names none of the class's subjects (a general
/// circular, say) is always shown.
class SubjectFilter {
  SubjectFilter(List<({String id, String name})> all, this.selected)
      : _subjects = [
          for (final s in all) (id: s.id, tokens: tokenize(s.name).toSet()),
        ];

  final Set<String>? selected;
  final List<({String id, Set<String> tokens})> _subjects;

  bool get active => selected != null && _subjects.isNotEmpty;

  /// Subjects named in [title]. A subject counts when all its words appear;
  /// when several match, only the most specific ones are kept, so "Social
  /// Science" does not also count as "Science".
  Set<String> named(String title) {
    final words = tokenize(title).toSet();
    final hits = [
      for (final s in _subjects)
        if (s.tokens.isNotEmpty && s.tokens.every(words.contains)) s,
    ];
    if (hits.isEmpty) return {};
    final best = hits.map((h) => h.tokens.length).reduce((a, b) => a > b ? a : b);
    return {
      for (final h in hits)
        if (h.tokens.length == best || !hits.any((o) => o.tokens.length > h.tokens.length && o.tokens.containsAll(h.tokens))) h.id,
    };
  }

  bool shows(String title, {String? subjectId}) {
    if (!active) return true;
    if (subjectId != null && _subjects.any((s) => s.id == subjectId)) {
      return selected!.contains(subjectId);
    }
    final n = named(title);
    if (n.isEmpty) return true;
    return n.any(selected!.contains);
  }
}
