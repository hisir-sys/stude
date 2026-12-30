import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/focus_bridge.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// Choose which installed apps the focus guard covers.
class AppPickerScreen extends StatefulWidget {
  const AppPickerScreen({super.key});

  @override
  State<AppPickerScreen> createState() => _AppPickerScreenState();
}

class _AppPickerScreenState extends State<AppPickerScreen> {
  /// Apps students most often lose time to (package names).
  static const _suggested = {
    'com.instagram.android',
    'com.instagram.lite',
    'com.google.android.youtube',
    'com.snapchat.android',
    'com.facebook.katana',
    'com.facebook.lite',
    'com.twitter.android',
    'com.reddit.frontpage',
    'com.netflix.mediaclient',
    'com.zhiliaoapp.musically',
    'in.mohalla.sharechat',
    'com.discord',
    'com.pinterest',
    'tv.twitch.android.app',
    'com.dts.freefireth',
    'com.pubg.imobile',
    'com.supercell.clashofclans',
    'com.kiloo.subwaysurf',
  };

  List<({String pkg, String name, Uint8List? icon})>? _apps;
  String _q = '';

  @override
  void initState() {
    super.initState();
    FocusBridge.installedApps().then((l) {
      if (mounted) setState(() => _apps = l);
    });
  }

  void _toggle(AppState s, String pkg, bool on) {
    final sel = {...s.guardApps};
    on ? sel.add(pkg) : sel.remove(pkg);
    s.setGuardApps(sel);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final sel = s.guardApps;
    final all = _apps;
    final q = _q.trim().toLowerCase();
    final shown = [
      for (final a in all ?? const <({String pkg, String name, Uint8List? icon})>[])
        if (q.isEmpty || a.name.toLowerCase().contains(q)) a,
    ];
    final sug = q.isEmpty ? [for (final a in shown) if (_suggested.contains(a.pkg)) a] : const <({String pkg, String name, Uint8List? icon})>[];

    Widget tile(({String pkg, String name, Uint8List? icon}) a) => CheckboxListTile(
          value: sel.contains(a.pkg),
          activeColor: C.yellow,
          checkColor: C.ink,
          contentPadding: EdgeInsets.zero,
          secondary: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: a.icon == null
                ? const SizedBox(width: 40, height: 40, child: Icon(Icons.apps_rounded, color: C.mute))
                : Image.memory(a.icon!, width: 40, height: 40, gaplessPlayback: true, filterQuality: FilterQuality.medium),
          ),
          controlAffinity: ListTileControlAffinity.trailing,
          title: Text(a.name, style: ts(15)),
          onChanged: (v) => _toggle(s, a.pkg, v ?? false),
        );

    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text('${s.t('gs_pick')} (${sel.length})', style: ts(20, w: FontWeight.w600)),
      ),
      body: all == null
          ? const Center(child: CircularProgressIndicator(color: C.yellow))
          : all.isEmpty
              ? Center(child: Text(s.t('gs_none'), style: ts(14, c: C.mute)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                  children: [
                    TextField(
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search_rounded),
                        hintText: s.t('gs_search'),
                      ),
                      onChanged: (v) => setState(() => _q = v),
                    ),
                    const SizedBox(height: 8),
                    if (sug.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(s.t('gs_suggested'), style: ts(13, c: C.mute, w: FontWeight.w600)),
                      ),
                      for (final a in sug) tile(a),
                    ],
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(s.t('gs_all'), style: ts(13, c: C.mute, w: FontWeight.w600)),
                    ),
                    for (final a in shown) tile(a),
                  ],
                ),
    );
  }
}
