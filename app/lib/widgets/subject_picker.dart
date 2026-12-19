import 'package:flutter/material.dart';

import '../theme.dart';

/// Multi-select chips for subjects. Nothing selected means all subjects.
class SubjectPicker extends StatelessWidget {
  const SubjectPicker({
    super.key,
    required this.subjects,
    required this.selected,
    required this.onChanged,
  });

  final List<({String id, String name})> subjects;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final x in subjects)
            FilterChip(
              label: Text(x.name, style: ts(13, w: FontWeight.w600)),
              selected: selected.contains(x.id),
              selectedColor: C.yellow,
              backgroundColor: C.card,
              showCheckmark: false,
              onSelected: (on) {
                final n = {...selected};
                on ? n.add(x.id) : n.remove(x.id);
                onChanged(n);
              },
            ),
        ],
      );
}
