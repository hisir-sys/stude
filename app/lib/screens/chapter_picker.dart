import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme.dart';

/// Bottom sheet listing every chapter, grouped by subject. Returns the id.
Future<String?> pickChapter(BuildContext context, {String? current}) {
  final s = AppScope.of(context);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: C.bg,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          for (final sub in s.roadmap.subjects) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Text(sub.name, style: ts(13, w: FontWeight.w700, c: C.mute)),
            ),
            for (final c in sub.chapters)
              ListTile(
                dense: true,
                title: Text(c.name, style: ts(14)),
                trailing: c.id == current ? const Icon(Icons.check_rounded) : null,
                onTap: () => Navigator.of(ctx).pop(c.id),
              ),
          ],
        ],
      ),
    ),
  );
}
