import 'dart:io';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';

import '../state/app_state.dart';
import '../theme.dart';
import 'web_screen.dart';

void openPdf(BuildContext context, String title, String url) {
  // Everything opens inside the app: PDFs in the viewer, other official
  // pages in an in-app web view.
  final isPdf = url.toLowerCase().contains('.pdf');
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) =>
          isPdf ? PdfScreen(title: title, url: url) : WebScreen(title: title, url: url),
    ),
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
  String _reason = '';
  File? _file;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _reason = '';
    });
    try {
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/pdfs');
      await dir.create(recursive: true);
      final file = File('${dir.path}/${_fnv(widget.url)}.pdf');
      _file = file;
      if (!await file.exists()) {
        final uri = Uri.parse(widget.url);
        final r = await http.get(uri, headers: {
          'User-Agent': 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 '
              '(KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36',
          'Accept': 'application/pdf,*/*',
          'Referer': '${uri.scheme}://${uri.host}/',
        }).timeout(const Duration(seconds: 60));
        if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
        final b = r.bodyBytes;
        final isPdf = b.length > 5 &&
            String.fromCharCodes(b.sublist(0, b.length < 1024 ? b.length : 1024))
                .contains('%PDF');
        if (!isPdf) throw Exception('the server did not return a PDF');
        await file.writeAsBytes(b);
      }
      _file = file;
      final c = PdfController(document: PdfDocument.openFile(file.path));
      if (!mounted) return;
      setState(() => _controller = c);
    } catch (e) {
      // A bad or half-saved file must not be reused next time.
      try {
        final f = _file;
        if (f != null && await f.exists() && await f.length() < 1000) await f.delete();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _failed = true;
          _reason = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  /// Saves a copy to the phone's Downloads folder.
  Future<void> _save() async {
    final s = AppScope.of(context);
    final f = _file;
    if (f == null) return;
    try {
      final base = widget.title.replaceAll(RegExp(r'[^A-Za-z0-9 _.-]'), '').trim();
      await FileSaver.instance.saveFile(
        name: base.isEmpty ? 'stude' : base,
        bytes: await f.readAsBytes(),
        ext: 'pdf',
        mimeType: MimeType.pdf,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('pdf_saved'))));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('pdf_save_failed'))));
      }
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
            onPressed: _save,
          ),
        ],
      ),
      body: _failed
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(s.t('pdf_failed'), style: ts(14, c: C.mute)),
                  if (_reason.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 6, 28, 0),
                      child: Text(_reason,
                          textAlign: TextAlign.center, style: ts(11.5, c: C.mute)),
                    ),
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
