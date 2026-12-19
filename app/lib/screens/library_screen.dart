import 'package:flutter/material.dart';

import '../data/content_repo.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'pdf_screen.dart';

const _kinds = [
  'chapter',
  'book',
  'syllabus',
  'sample_paper',
  'marking_scheme',
  'past_paper',
  'support',
];

/// Official downloads as dark folders, one per kind, for the chosen class.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final mine = [for (final d in s.content.docs) if (d.classLevel == s.classLevel) d];
    const colors = [C.yellow, C.lime, C.mint, C.coral, C.teal, C.lilac, C.peach];
    return Scaffold(
      backgroundColor: C.night,
      appBar: AppBar(
        backgroundColor: C.night,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('${s.t('library')} · ${s.t('class_label')} ${s.classLevel}',
            style: ts(20, w: FontWeight.w600, c: Colors.white)),
      ),
      body: RefreshIndicator(
        onRefresh: s.refreshContent,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            if (mine.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 40, bottom: 20),
                child: Text(s.t('no_docs'),
                    textAlign: TextAlign.center,
                    style: ts(14, c: Colors.white54)),
              ),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.05,
              children: [
                for (var i = 0; i < _kinds.length; i++)
                  GestureDetector(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => _KindScreen(
                        kind: _kinds[i],
                        docs: [for (final d in mine) if (d.kind == _kinds[i]) d],
                      ),
                    )),
                    child: FolderCard(
                      color: colors[i],
                      icon: Icons.folder_rounded,
                      value: '${mine.where((d) => d.kind == _kinds[i]).length}',
                      label: s.t('kind_${_kinds[i]}'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _KindScreen extends StatelessWidget {
  const _KindScreen({required this.kind, required this.docs});

  final String kind;
  final List<Doc> docs;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Scaffold(
      backgroundColor: C.night,
      appBar: AppBar(
        backgroundColor: C.night,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(s.t('kind_$kind'),
            style: ts(20, w: FontWeight.w600, c: Colors.white)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          if (docs.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 60),
              child: Text(s.t('no_docs'),
                  textAlign: TextAlign.center,
                  style: ts(14, c: Colors.white54)),
            ),
          for (final d in docs)
            GestureDetector(
              onTap: () => openPdf(context, d.title, d.url),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: C.night2,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.picture_as_pdf_rounded, color: C.lime),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(d.title,
                          style: ts(14, w: FontWeight.w600, c: Colors.white)),
                    ),
                    Text(d.language.toUpperCase(),
                        style: ts(11, c: Colors.white54)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
