import 'dart:convert';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'content_repo.dart' show supabaseUrl, supabaseKey;

/// Public OAuth client id (the "web" client of the Google Cloud project that
/// Supabase's Google provider uses). Not a secret. Passed at build time with
/// --dart-define=GOOGLE_WEB_CLIENT_ID=...; when empty the leaderboard shows
/// that it is not set up yet.
const googleWebClientId = String.fromEnvironment(
  'GOOGLE_WEB_CLIENT_ID',
  defaultValue: '268088537950-a5ngu9304rficv1abbbff21p8ucdsc0i.apps.googleusercontent.com',
);

class Row2 {
  const Row2(this.rank, this.nickname, this.minutes, this.isMe);
  final int rank;
  final String nickname;
  final int minutes;
  final bool isMe;
}

/// Optional sign-in and the study-time leaderboard. The only things that ever
/// leave the phone are the nickname and the minutes studied per day. The email
/// is used by Google sign-in only and is never read by the app or shown to
/// anyone.
class LeaderboardRepo {
  LeaderboardRepo(this._prefs);

  final SharedPreferences _prefs;

  bool get configured => googleWebClientId.isNotEmpty;
  bool get signedIn => _prefs.getString('lb_refresh') != null;
  String? get nickname => _prefs.getString('lb_nick');

  String? _access;
  DateTime _accessUntil = DateTime.fromMillisecondsSinceEpoch(0);

  Map<String, String> _h([String? token]) => {
        'apikey': supabaseKey,
        'Authorization': 'Bearer ${token ?? supabaseKey}',
        'Content-Type': 'application/json',
      };

  void _store(Map<String, dynamic> j) {
    _access = j['access_token'] as String?;
    _accessUntil = DateTime.now().add(Duration(seconds: ((j['expires_in'] as num?) ?? 3600).toInt() - 60));
    final r = j['refresh_token'] as String?;
    if (r != null) _prefs.setString('lb_refresh', r);
  }

  Future<String> _token() async {
    if (_access != null && DateTime.now().isBefore(_accessUntil)) return _access!;
    final r = _prefs.getString('lb_refresh');
    if (r == null) throw StateError('signed out');
    final res = await http.post(
      Uri.parse('$supabaseUrl/auth/v1/token?grant_type=refresh_token'),
      headers: _h(),
      body: jsonEncode({'refresh_token': r}),
    );
    if (res.statusCode != 200) {
      await signOut();
      throw StateError('session expired');
    }
    _store(jsonDecode(res.body) as Map<String, dynamic>);
    return _access!;
  }

  /// Returns false if the student cancelled the Google dialog.
  Future<bool> signIn() async {
    final g = GoogleSignIn(serverClientId: googleWebClientId, scopes: const ['email']);
    final acct = await g.signIn();
    if (acct == null) return false;
    final idToken = (await acct.authentication).idToken;
    if (idToken == null) throw Exception('no id token');
    final res = await http.post(
      Uri.parse('$supabaseUrl/auth/v1/token?grant_type=id_token'),
      headers: _h(),
      body: jsonEncode({'provider': 'google', 'id_token': idToken}),
    );
    if (res.statusCode != 200) throw Exception('sign-in failed (${res.statusCode})');
    _store(jsonDecode(res.body) as Map<String, dynamic>);
    await _loadProfile();
    return true;
  }

  Future<void> signOut() async {
    _access = null;
    await _prefs.remove('lb_refresh');
    await _prefs.remove('lb_nick');
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
  }

  Future<void> _loadProfile() async {
    final t = await _token();
    final res = await http.get(Uri.parse('$supabaseUrl/rest/v1/profiles?select=nickname'), headers: _h(t));
    if (res.statusCode == 200) {
      final l = jsonDecode(res.body) as List;
      if (l.isNotEmpty) await _prefs.setString('lb_nick', (l.first as Map)['nickname'] as String);
    }
  }

  /// null when saved, otherwise a short reason.
  Future<String?> setNickname(String nick) async {
    if (!RegExp(r'^[A-Za-z0-9_]{3,16}$').hasMatch(nick)) return 'format';
    final t = await _token();
    final me = nickname;
    final res = me == null
        ? await http.post(Uri.parse('$supabaseUrl/rest/v1/profiles'),
            headers: {..._h(t), 'Prefer': 'return=minimal'},
            body: jsonEncode({'user_id': _uid(t), 'nickname': nick}))
        : await http.patch(Uri.parse('$supabaseUrl/rest/v1/profiles?user_id=eq.${_uid(t)}'),
            headers: {..._h(t), 'Prefer': 'return=minimal'}, body: jsonEncode({'nickname': nick}));
    if (res.statusCode == 409) return 'taken';
    if (res.statusCode >= 300) return 'error';
    await _prefs.setString('lb_nick', nick);
    return null;
  }

  String _uid(String jwt) {
    final p = jwt.split('.')[1];
    final j = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(p)))) as Map;
    return j['sub'] as String;
  }

  /// Uploads minutes for recent days. [days] maps yyyy-mm-dd to minutes.
  Future<void> pushMinutes(Map<String, int> days) async {
    if (!signedIn || nickname == null || days.isEmpty) return;
    final t = await _token();
    final uid = _uid(t);
    await http.post(
      Uri.parse('$supabaseUrl/rest/v1/study_minutes?on_conflict=user_id,day'),
      headers: {..._h(t), 'Prefer': 'resolution=merge-duplicates,return=minimal'},
      body: jsonEncode([
        for (final e in days.entries)
          {'user_id': uid, 'day': e.key, 'minutes': e.value.clamp(0, 1440)},
      ]),
    );
  }

  Future<List<Row2>> board(String period) async {
    final t = await _token();
    final res = await http.post(Uri.parse('$supabaseUrl/rest/v1/rpc/leaderboard'),
        headers: _h(t), body: jsonEncode({'period': period}));
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return [
      for (final r in jsonDecode(res.body) as List)
        Row2((r['rank'] as num).toInt(), r['nickname'] as String, (r['minutes'] as num).toInt(),
            r['is_me'] as bool),
    ];
  }

  /// Deletes the account and everything stored about it on the server.
  Future<void> deleteAccount() async {
    final t = await _token();
    await http.post(Uri.parse('$supabaseUrl/rest/v1/rpc/delete_my_account'),
        headers: _h(t), body: '{}');
    await signOut();
  }
}
