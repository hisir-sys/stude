import 'package:flutter/material.dart';

import '../data/leaderboard_repo.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Optional leaderboard of who studied the most. Signing in is only needed to
/// join it; the rest of the app never asks for it.
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key, this.autoSignIn = false});

  final bool autoSignIn;

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  String _period = 'week';
  List<Row2>? _rows;
  String? _error;
  bool _busy = false;
  final _nick = TextEditingController();
  String? _nickError;

  @override
  void dispose() {
    _nick.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final lb = AppScope.read(context).leaderboard;
      if (widget.autoSignIn && lb.configured && !lb.signedIn) {
        _signIn();
      } else {
        _load();
      }
    });
  }

  Future<void> _load() async {
    final s = AppScope.read(context);
    final lb = s.leaderboard;
    if (!lb.signedIn || lb.nickname == null) return;
    setState(() {
      _error = null;
      _rows = null;
    });
    try {
      await s.syncLeaderboard();
      final r = await lb.board(_period);
      if (mounted) setState(() => _rows = r);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _signIn() async {
    final s = AppScope.read(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await s.leaderboard.signIn();
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _busy = false);
    await _load();
  }

  Future<void> _saveNick() async {
    final s = AppScope.read(context);
    setState(() => _busy = true);
    String? err;
    try {
      err = await s.leaderboard.setNickname(_nick.text.trim());
    } catch (_) {
      err = 'error';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _nickError = err == null ? null : s.t(err == 'taken' ? 'lb_nick_taken' : 'lb_nick_bad');
    });
    if (err == null) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final lb = s.leaderboard;
    Widget body;
    if (!lb.configured) {
      body = _note(s.t('lb_not_setup'));
    } else if (!lb.signedIn) {
      body = _intro(s, [
        PillButton(label: s.t('lb_signin'), onTap: _busy ? null : _signIn),
      ]);
    } else if (lb.nickname == null) {
      body = _intro(s, [
        Text(s.t('lb_pick_nick'), style: ts(14, w: FontWeight.w600)),
        const SizedBox(height: 8),
        TextField(
          controller: _nick,
          maxLength: 16,
          decoration: InputDecoration(
            hintText: s.t('lb_nick_hint'),
            errorText: _nickError,
            filled: true,
            fillColor: C.card,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 8),
        PillButton(label: s.t('save'), onTap: _busy ? null : _saveNick),
      ]);
    } else {
      body = _board(s);
    }
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(s.t('lb_title'), style: ts(20, w: FontWeight.w600)),
      ),
      body: body,
    );
  }

  Widget _note(String t) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(t, textAlign: TextAlign.center, style: ts(14, c: C.mute)),
        ),
      );

  Widget _intro(AppState s, List<Widget> actions) => ListView(
        padding: const EdgeInsets.all(22),
        children: [
          Text(s.t('lb_intro'), style: ts(15)),
          const SizedBox(height: 10),
          Text(s.t('lb_privacy'), style: ts(12.5, c: C.mute)),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_error!, style: ts(12, c: C.pinkText)),
            ),
          const SizedBox(height: 16),
          ...actions,
        ],
      );

  Widget _board(AppState s) {
    final labels = {'today': s.t('lb_today'), 'week': s.t('lb_week'), 'all': s.t('lb_all')};
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: Row(
            children: [
              for (final e in labels.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(e.value),
                    selected: _period == e.key,
                    onSelected: (_) {
                      setState(() => _period = e.key);
                      _load();
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _error != null
              ? _note(_error!)
              : _rows == null
                  ? const Center(child: CircularProgressIndicator(color: C.yellow))
                  : _rows!.isEmpty
                      ? _note(s.t('lb_empty'))
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                          children: [
                            for (final r in _rows!)
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                decoration: BoxDecoration(
                                  color: r.isMe ? C.yellow : C.card,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(
                                        width: 36,
                                        child: Text('${r.rank}', style: ts(16, w: FontWeight.w800))),
                                    Expanded(
                                        child: Text(r.nickname, style: ts(15, w: FontWeight.w600))),
                                    Text(_fmt(r.minutes), style: ts(14, w: FontWeight.w700)),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 10),
                            TextButton(
                              onPressed: () async {
                                await s.leaderboard.signOut();
                                if (mounted) setState(() {});
                              },
                              child: Text(s.t('lb_signout')),
                            ),
                            TextButton(
                              onPressed: _confirmDelete,
                              child: Text(s.t('lb_delete'), style: ts(13, c: C.pinkText)),
                            ),
                          ],
                        ),
        ),
      ],
    );
  }

  String _fmt(int m) => m >= 60 ? '${m ~/ 60}h ${m % 60}m' : '${m}m';

  Future<void> _confirmDelete() async {
    final s = AppScope.read(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.t('lb_delete_ask')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('lb_delete'))),
        ],
      ),
    );
    if (ok == true) {
      try {
        await s.leaderboard.deleteAccount();
      } catch (_) {}
      if (mounted) setState(() {});
    }
  }
}
