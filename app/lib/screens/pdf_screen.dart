import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';

import '../state/app_state.dart';
import '../theme.dart';
import 'notices_screen.dart' show openUrl;

void openPdf(BuildContext context, String title, String url) {
  // Official pages that are not PDFs open in the browser instead.
  if (!url.toLowerCase().contains('.pdf')) {
    openUrl(url);
    return;
  }
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => PdfScreen(title: title, url: url)),
  );
}

/// Views a PDF inside the app. The file is kept on the phone after the first
/// open, so it works offline afterwards.
class PdfScreen extends StatefulWidget {
  const PdfScreen({super.key, required this.title, required this.url});

  final String title;
  final String url;

  @override
  State<PdfScreen> createState() => _PdfScreenState();
}

class _PdfScreenState extends State<PdfScreen> {
  PdfController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/pdfs');
      await dir.create(recursive: true);
      final file = File('${dir.path}/${_fnv(widget.url)}.pdf');
      if (!await file.exists()) {
        final r = await http
            .get(Uri.parse(widget.url))
            .timeout(const Duration(seconds: 40));
        if (r.statusCode != 200) throw Exception('http ${r.statusCode}');
        await file.writeAsBytes(r.bodyBytes);
      }
      final c = PdfController(document: PdfDocument.openFile(file.path));
      if (!mounted) return;
      setState(() => _controller = c);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(widget.title,
            maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, w: FontWeight.w600)),
        actions: [
          IconButton(
            tooltip: s.t('download'),
            icon: const Icon(Icons.download_rounded),
            onPressed: () => openUrl(widget.url),
          ),
        ],
      ),
      body: _failed
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(s.t('pdf_failed'), style: ts(14, c: C.mute)),
                  TextButton(onPressed: _load, child: Text(s.t('retry'))),
                ],
              ),
            )
          : _controller == null
              ? const Center(child: CircularProgressIndicator(color: C.yellow))
              : PdfView(controller: _controller!),
    );
  }
}

/// Stable file name for a URL (String.hashCode is not guaranteed stable).
String _fnv(String s) {
  var h = 0x811c9dc5;
  for (final u in s.codeUnits) {
    h = ((h ^ u) * 0x01000193) & 0xFFFFFFFF;
  }
  return h.toRadixString(16);
}
