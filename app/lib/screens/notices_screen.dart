import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/content_repo.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'pdf_screen.dart';

Future<void> openUrl(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// CBSE circulars for the student's class. Pull to refresh.
class NoticesScreen extends StatelessWidget {
  const NoticesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final list = s.content.noticesFor(s.classLevel);
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text('${s.t('notices')} · ${s.t('class_label')} ${s.classLevel}',
            style: ts(20, w: FontWeight.w600)),
      ),
      body: RefreshIndicator(
        onRefresh: s.refreshContent,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            if (s.content.offline)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(s.t('offline_note'), style: ts(12, c: C.mute)),
              ),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 60),
                child: Text(s.t('no_notices'),
                    textAlign: TextAlign.center, style: ts(14, c: C.mute)),
              ),
            for (var i = 0; i < list.length; i++)
              GestureDetector(
                onTap: () => openPdf(context, list[i].title, list[i].pdfUrl),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: [C.pink, C.lilac, C.sand][i % 3],
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(list[i].title,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: ts(15, w: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(list[i].publishedAt ?? '',
                              style: ts(12, c: C.ink.withOpacity(0.6))),
                          const Spacer(),
                          const Icon(Icons.picture_as_pdf_rounded, size: 18),
                          const SizedBox(width: 4),
                          Text(s.t('open_pdf'), style: ts(12, w: FontWeight.w700)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
