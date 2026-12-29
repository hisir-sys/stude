import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stude_core/stude_core.dart';

import '../data/apk_installer.dart';
import '../data/focus_bridge.dart';
import '../data/leaderboard_repo.dart';
import '../data/subject_filter.dart';

import '../data/content_repo.dart';
import '../data/update_repo.dart';

import '../data/sample_content.dart';
import '../strings.dart';

typedef TopicRef = ({Subject subject, Chapter chapter, Topic topic});

/// All app state. Everything is saved on the phone only (shared_preferences);
/// nothing about the student leaves the device.
class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState._(this._prefs, this.clock)
      : engine = FocusEngine(clock: clock),
        content = ContentRepo(_prefs);

  final ContentRepo content;

  static Future<AppState> create() async {
    final prefs = await SharedPreferences.getInstance();
    final s = AppState._(prefs, const SystemClock());
    s._load();
    await s._loadHindi();
    s._pushGuard();
    await s._loadVersion();
    s.checkUpdate();
    s.content.loadCache();
    s.syncRoadmap();
    s.content.refresh().then((_) async {
      await s.syncRoadmap(fetch: true);
      s.notifyListeners();
    });
    WidgetsBinding.instance.addObserver(s);
    s._ticker = Timer.periodic(const Duration(seconds: 1), (_) => s._onTick());
    return s;
  }

  final SharedPreferences _prefs;
  final Clock clock;
  final FocusEngine engine;
  Timer? _ticker;

  Roadmap roadmap = Roadmap.empty;
  List<StudySession> sessions = [];
  StudyLog? _log;

  String lang = 'en';
  int classLevel = 10;
  String? stream;
  bool onboarded = false;
  int dailyGoalMinutes = 120;
  /// Optional. Null means the student has not set an exam date.
  DateTime? examDate;

  /// Subjects the student studies (null = all subjects of the class and stream).
  Set<String>? subjectIds;
  late DateTime startDate;

  DateTime? _lastFinishedAt;
  bool _lastWasRecord = false;

  // ---- loading and saving ------------------------------------------------

  void _load() {
    lang = _prefs.getString('lang') ?? 'en';
    classLevel = _prefs.getInt('class') ?? 10;
    stream = _prefs.getString('stream');
    onboarded = _prefs.getBool('onboarded') ?? false;
    dailyGoalMinutes = _prefs.getInt('goal') ?? 120;
    final ex = _prefs.getInt('exam');
    if (ex != null) examDate = DateTime.fromMillisecondsSinceEpoch(ex);
    final sl = _prefs.getStringList('subjects');
    subjectIds = sl == null || sl.isEmpty ? null : sl.toSet();
    final st = _prefs.getInt('start');
    startDate = st != null
        ? DateTime.fromMillisecondsSinceEpoch(st)
        : dateOnly(clock.now());
    if (st == null) _prefs.setInt('start', startDate.millisecondsSinceEpoch);

    final rj = _prefs.getString('roadmap');
    roadmap = rj != null
        ? Roadmap.fromJson(jsonDecode(rj) as Map<String, dynamic>)
        : sampleRoadmap();

    final tj = _prefs.getString('tests');
    if (tj != null) {
      try {
        tests = [
          for (final m in (jsonDecode(tj) as List))
            TestResult.fromJson(Map<String, dynamic>.from(m as Map)),
        ];
      } catch (_) {}
    }

    final scj = _prefs.getString('scopes');
    if (scj != null) {
      try {
        scopes = [
          for (final m in (jsonDecode(scj) as List))
            ExamScope.fromJson(Map<String, dynamic>.from(m as Map)),
        ];
      } catch (_) {}
    }

    final sj = _prefs.getString('sessions');
    if (sj != null) {
      sessions = [
        for (final m in (jsonDecode(sj) as List))
          StudySession.fromJson(Map<String, dynamic>.from(m as Map)),
      ];
    }

    engine.settings = FocusSettings(
      focus: Duration(minutes: _prefs.getInt('focusMin') ?? 25),
      shortBreak: Duration(minutes: _prefs.getInt('shortMin') ?? 10),
      longBreak: Duration(minutes: _prefs.getInt('longMin') ?? 30),
      sessionsBeforeLongBreak: _prefs.getInt('cycle') ?? 4,
      awayGrace: Duration.zero,
    );

    final ej = _prefs.getString('engine');
    if (ej != null) {
      engine.restore(jsonDecode(ej) as Map<String, dynamic>);
      engine.appForegrounded();
      _collect();
    }
  }

  void _save() {
    _prefs.setString('roadmap', jsonEncode(roadmap.toJson()));
    _prefs.setString(
      'sessions',
      jsonEncode([for (final s in sessions) s.toJson()]),
    );
    _prefs.setString('engine', jsonEncode(engine.toJson()));
    _prefs.setString('scopes', jsonEncode([for (final x in scopes) x.toJson()]));
    _prefs.setString('tests', jsonEncode([for (final x in tests) x.toJson()]));
    _syncService();
  }

  // ---- ticking and lifecycle ----------------------------------------------

  void _onTick() {
    final wasRunning = engine.status != FocusStatus.idle;
    engine.tick();
    final changed = _collect();
    if (wasRunning || engine.status != FocusStatus.idle || changed) {
      notifyListeners();
    }
  }

  /// Moves finished focus blocks from the engine into the log and roadmap.
  bool _collect() {
    final done = engine.takeCompletedSessions();
    if (done.isEmpty) return false;
    final before = StudyLog(sessions).bestDayMinutes;
    for (final s in done) {
      sessions.add(s);
      final id = s.topicId;
      if (id != null) roadmap = roadmap.addStudiedSeconds(id, s.seconds);
    }
    _log = null;
    final after = StudyLog(sessions).bestDayMinutes;
    _lastFinishedAt = clock.now();
    _lastWasRecord = before > 0 && after > before;
    _save();
    unawaited(syncLeaderboard());
    return true;
  }

  // ---- leaving the app during a session --------------------------------------
  //
  // Screen off or phone locked: the timer keeps running, nothing is lost.
  // Another app with the screen on: the timer pauses at once, and the session
  // ends if the student stays away longer than [awayLimit].

  static const awayLimit = Duration(minutes: 2);
  bool _foreground = true;
  DateTime? _leftAt;

  /// Set when a session ended because the student was away too long. The shell
  /// shows a message once and clears it.
  bool endedAway = false;

  /// Bumped when the app comes back during a session so the shell can show the
  /// focus screen again.
  final focusRequest = ValueNotifier<int>(0);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _foreground = true;
      final left = _leftAt;
      _leftAt = null;
      if (left != null && engine.status != FocusStatus.idle && clock.now().difference(left) > awayLimit) {
        engine.stop();
        endedAway = true;
      } else {
        engine.appForegrounded();
      }
      _collect();
      _save();
      if (engine.status != FocusStatus.idle) focusRequest.value++;
      notifyListeners();
    } else if (state == AppLifecycleState.paused) {
      _foreground = false;
      _save();
      if (engine.status == FocusStatus.running) unawaited(_checkLeft());
    }
  }

  Future<void> _checkLeft() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (_foreground || engine.status != FocusStatus.running) return;
    if (await FocusBridge.interactive()) {
      // The screen is still on: the student went to another app.
      engine.appBackgrounded();
      _leftAt = clock.now();
      _save();
      notifyListeners();
    }
  }

  /// Keeps the Android service, notification and lock-screen display in step
  /// with the session.
  void _syncService() {
    if (engine.status == FocusStatus.idle) {
      FocusBridge.stop();
      FocusBridge.overLock(false);
      return;
    }
    FocusBridge.overLock(true);
    if (_leftAt != null) {
      FocusBridge.away(title: t('svc_title'), text: t('svc_away'));
      return;
    }
    final now = clock.now();
    if (engine.status == FocusStatus.paused) {
      FocusBridge.run(title: t('svc_title'), text: t('svc_paused'), whenMs: 0, down: false);
      return;
    }
    final down = !engine.isStopwatch;
    final when = down ? now.add(engine.phaseRemaining) : now.subtract(engine.phaseElapsed);
    FocusBridge.run(
      title: t('svc_title'),
      text: engine.phase == FocusPhase.focus ? t('svc_focus') : t('svc_break'),
      whenMs: when.millisecondsSinceEpoch,
      down: down,
    );
  }

  // ---- weekly goal --------------------------------------------------------

  int get weeklyGoalMinutes => _prefs.getInt('goalWeek') ?? 600;
  void setWeeklyGoal(int m) {
    _prefs.setInt('goalWeek', m);
    notifyListeners();
  }

  /// Today and this week against the daily and weekly goals.
  GoalProgress get goalProgress => GoalProgress(
        today: todayMinutes,
        week: log.weeklyMinutes(clock.now()).fold<int>(0, (a, b) => a + b),
        dayGoal: dailyGoalMinutes,
        weekGoal: weeklyGoalMinutes,
      );

  // ---- focus guard: block or pause chosen apps ----------------------------
  // Everything stays on the phone; the Android side does the watching.

  Set<String> get guardApps => (_prefs.getStringList('guardApps') ?? const <String>[]).toSet();
  bool get guardSession => _prefs.getBool('guardSession') ?? true;
  bool get guardPause => _prefs.getBool('guardPause') ?? false;
  int get guardPauseSecs => _prefs.getInt('guardPauseSecs') ?? 10;
  bool get examLock => _prefs.getBool('examLock') ?? false;
  int get examLockDays => _prefs.getInt('examLockDays') ?? 30;
  int get lockFrom => _prefs.getInt('lockFrom') ?? 16;
  int get lockTo => _prefs.getInt('lockTo') ?? 21;

  void setGuardApps(Set<String> v) {
    _prefs.setStringList('guardApps', v.toList());
    _pushGuard();
    notifyListeners();
  }

  void setGuard({bool? session, bool? pause, int? pauseSecs, bool? exam, int? days, int? from, int? to}) {
    if (session != null) _prefs.setBool('guardSession', session);
    if (pause != null) _prefs.setBool('guardPause', pause);
    if (pauseSecs != null) _prefs.setInt('guardPauseSecs', pauseSecs);
    if (exam != null) _prefs.setBool('examLock', exam);
    if (days != null) _prefs.setInt('examLockDays', days);
    if (from != null) _prefs.setInt('lockFrom', from);
    if (to != null) _prefs.setInt('lockTo', to);
    _pushGuard();
    notifyListeners();
  }

  void _pushGuard() {
    FocusBridge.guardConfig({
      'apps': guardApps.toList(),
      'pause': guardPause,
      'pauseSecs': guardPauseSecs,
      'session': guardSession,
      'exam': examLock && examDate != null,
      'examAt': examDate?.millisecondsSinceEpoch ?? 0,
      'examDays': examLockDays,
      'from': lockFrom,
      'to': lockTo,
      'tx': {
        for (final k in const [
          'notif_title', 'notif_text', 'block_title', 'block_sub', 'exam_title',
          'exam_sub', 'pause_title', 'pause_sub', 'back', 'cont', 'wait',
        ])
          k: t('g_$k'),
      },
    });
  }

  /// Optional: lock the phone to Stude with Android screen pinning.
  bool get pinLock => _prefs.getBool('pinLock') ?? false;
  void setPinLock(bool v) {
    _prefs.setBool('pinLock', v);
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // ---- focus actions -----------------------------------------------------

  void startFocus({String? topicId, Duration? target, bool stopwatch = false}) {
    engine.start(topicId: topicId, target: target, stopwatch: stopwatch);
    _save();
    notifyListeners();
  }

  void pause() => _act(engine.pause);
  void resume() => _act(engine.resume);
  void stopFocus() => _act(engine.stop);
  void skipBreak() => _act(engine.skipBreak);

  void _act(void Function() f) {
    f();
    _collect();
    _save();
    notifyListeners();
  }

  // ---- derived data ------------------------------------------------------

  String t(String key) => tr(lang, key);

  StudyLog get log => _log ??= StudyLog(sessions);

  int get todayMinutes => log.minutesOn(clock.now());

  int? get daysToExam => examDate == null ? null : daysBetween(clock.now(), examDate!);

  int get topicsTotal =>
      roadmap.subjects.fold(0, (a, s) => a + _topicCount(s, false));

  int get topicsDone =>
      roadmap.subjects.fold(0, (a, s) => a + _topicCount(s, true));

  int _topicCount(Subject s, bool onlyDone) {
    var n = 0;
    for (final c in s.chapters) {
      for (final t in c.topics) {
        if (!onlyDone || t.status.progress >= 1) n++;
      }
    }
    return n;
  }

  /// Study minutes per week for the last [weeks] weeks, oldest first.
  List<int> weeklyTotals(int weeks) {
    final today = dateOnly(clock.now());
    final monday = addDays(today, -(today.weekday - 1));
    final l = log;
    return [
      for (var w = weeks - 1; w >= 0; w--)
        [
          for (var d = 0; d < 7; d++) l.minutesOn(addDays(monday, -7 * w + d)),
        ].fold(0, (a, b) => a + b),
    ];
  }

  /// The next topic worth studying: heaviest unfinished chapter first.
  TopicRef? get suggested {
    TopicRef? best;
    var bestScore = -1.0;
    for (final sub in roadmap.subjects) {
      for (final c in sub.chapters) {
        final remaining =
            c.topics.where((t) => t.status.progress < 1).toList();
        if (remaining.isEmpty) continue;
        final score = chapterWeight(c) * (1 - c.progress);
        if (score > bestScore) {
          bestScore = score;
          best = (subject: sub, chapter: c, topic: remaining.first);
        }
      }
    }
    return best;
  }

  DumpyState get dumpy {
    final now = clock.now();
    final recent = _lastFinishedAt != null &&
        now.difference(_lastFinishedAt!) < const Duration(seconds: 90);
    final exam = examDate;
    return decideDumpy(DumpyContext(
      now: now,
      status: engine.status,
      phase: engine.phase,
      sessionSeconds: engine.phase == FocusPhase.focus
          ? engine.phaseElapsed.inSeconds
          : 0,
      sessionDistractions: engine.distractions,
      todayMinutes: todayMinutes,
      dailyGoalMinutes: dailyGoalMinutes,
      daysSinceLastStudy: log.daysSinceLastStudy(now),
      daysToNextExam: daysToExam,
      progress: roadmap.overallProgress,
      expectedProgress: exam == null
          ? null
          : expectedProgress(
              from: startDate,
              today: now,
              exam: exam,
            ),
      justFinishedSession: recent,
      justSetRecord: recent && _lastWasRecord,
    ));
  }

  String get dumpyLine => t('dm_${dumpy.messageKey}');

  // ---- roadmap edits -----------------------------------------------------

  String _newId() => 'u${clock.now().microsecondsSinceEpoch}';

  void _roadmapChanged(Roadmap r) {
    roadmap = r;
    _save();
    notifyListeners();
  }

  /// Ticks a whole chapter done (every topic) or back to not started. Other
  /// chapters are untouched, so studying in any order keeps the roadmap right.
  void setChapterDone(String chapterId, bool done) {
    final found = roadmap.findChapter(chapterId);
    if (found == null) return;
    var r = roadmap;
    for (final t in found.chapter.topics) {
      r = r.setStatus(t.id, done ? TopicStatus.done : TopicStatus.notStarted);
    }
    _roadmapChanged(r);
  }

  /// A task the student adds to a subject's to-do list.
  void addTodo(String subjectId, String title) {
    final cid = _newId();
    var r = roadmap.addChapter(subjectId, id: cid, name: title);
    r = r.addTopic(cid, id: '$cid-00', title: title);
    _roadmapChanged(r);
  }

  void setTopicStatus(String topicId, TopicStatus s) =>
      _roadmapChanged(roadmap.setStatus(topicId, s));

  void addTopic(String chapterId, String title) =>
      _roadmapChanged(roadmap.addTopic(chapterId, id: _newId(), title: title));

  void removeTopic(String topicId) =>
      _roadmapChanged(roadmap.removeTopic(topicId));

  void moveTopic(String chapterId, int oldIndex, int newIndex) =>
      _roadmapChanged(roadmap.moveTopic(chapterId, oldIndex, newIndex));

  void rateChapter(String chapterId, ChapterRating r) =>
      _roadmapChanged(roadmap.rateChapter(chapterId, r));

  // ---- settings ----------------------------------------------------------

  /// Builds the roadmap for the chosen class and stream from the curriculum
  /// (cached, or fetched when [fetch]). Keeps the student's progress, ratings
  /// and own topics. If no curriculum is available yet, the roadmap is left
  /// as it is.
  Future<void> syncRoadmap({bool fetch = false}) async {
    if (fetch) await content.refreshCurriculum(classLevel);
    final raw = content.curriculum(classLevel);
    if (raw.isEmpty) return;
    final old = <String, Topic>{};
    final oldCh = <String, Chapter>{};
    for (final sub in roadmap.subjects) {
      for (final c in sub.chapters) {
        oldCh[c.id] = c;
        for (final tp in c.topics) {
          old[tp.id] = tp;
        }
      }
    }
    final subjects = <Subject>[];
    for (final sj in raw) {
      final st = sj['stream'] as String?;
      if (classLevel >= 11 && st != null && stream != null && st != stream) continue;
      if (subjectIds != null && !subjectIds!.contains(sj['id'])) continue;
      final chs = [...((sj['chapters'] as List?) ?? const [])]
        ..sort((a, b) => ((a as Map)['ord'] as num).compareTo((b as Map)['ord'] as num));
      final chapters = <Chapter>[];
      for (final cj in chs) {
        final c = Map<String, dynamic>.from(cj as Map);
        final cid = c['id'] as String;
        final subs = [...((c['subtopics'] as List?) ?? const [])]
          ..sort((a, b) => ((a as Map)['ord'] as num).compareTo((b as Map)['ord'] as num));
        final topics = <Topic>[
          if (subs.isEmpty)
            old['$cid-00'] ??
                Topic(id: '$cid-00', title: c['name_en'] as String)
          else
            for (final x in subs)
              old[(x as Map)['id'] as String] ??
                  Topic(id: x['id'] as String, title: x['name_en'] as String),
          // keep the student's own topics
          ...?oldCh[cid]?.topics.where((tp) => tp.isCustom),
        ];
        chapters.add(Chapter(
          id: cid,
          name: lang == 'hi' ? (hindi[cid] ?? c['name_en'] as String) : c['name_en'] as String,
          topics: topics,
          avgMarks: (c['avg_marks'] as num).toDouble(),
          effort: (c['effort'] as num).toInt(),
          rating: oldCh[cid]?.rating ?? ChapterRating.ok,
        ));
      }
      subjects.add(Subject(
          id: sj['id'] as String,
          name: lang == 'hi'
              ? ((sj['name_hi'] as String?) ?? sj['name_en'] as String)
              : sj['name_en'] as String,
          chapters: chapters));
    }
    if (subjects.isEmpty) return;
    roadmap = Roadmap(subjects);
    realContent = true;
    _save();
    notifyListeners();
  }



  // ---- app updates ---------------------------------------------------------

  String appVersion = '';
  int appBuild = 0;
  UpdateInfo? latest;
  bool checkingUpdate = false;
  String? updateError;
  bool updateChecked = false;

  bool get updateAvailable => latest != null && latest!.build > appBuild;

  Future<void> _loadVersion() async {
    try {
      final p = await PackageInfo.fromPlatform();
      appVersion = p.version;
      appBuild = int.tryParse(p.buildNumber) ?? 0;
    } catch (_) {}
  }

  /// Looks for a newer release. The automatic check runs at most twice a day;
  /// the button in Settings always checks.
  Future<void> checkUpdate({bool manual = false}) async {
    if (checkingUpdate) return;
    final last = _prefs.getInt('upd_at') ?? 0;
    final now = clock.now().millisecondsSinceEpoch;
    if (!manual && now - last < 12 * 3600 * 1000) {
      return;
    }
    checkingUpdate = true;
    updateError = null;
    notifyListeners();
    try {
      latest = await fetchLatestRelease();
      updateChecked = true;
      _prefs.setInt('upd_at', now);
    } catch (e) {
      updateError = e.toString();
    }
    checkingUpdate = false;
    notifyListeners();
  }

  double? updateProgress; // null = not downloading, -1 = unknown size
  String? installError;
  bool needsInstallPermission = false;

  /// Downloads the new APK in the app and starts Android's installer.
  Future<void> installUpdate() async {
    final url = latest?.apkUrl;
    if (url == null || updateProgress != null) return;
    installError = null;
    needsInstallPermission = false;
    if (!await ApkInstaller.canInstall()) {
      needsInstallPermission = true;
      notifyListeners();
      await ApkInstaller.openInstallSettings();
      return;
    }
    updateProgress = 0;
    notifyListeners();
    try {
      final f = await ApkInstaller.download(url, (p) {
        updateProgress = p;
        notifyListeners();
      });
      await ApkInstaller.install(f);
    } catch (e) {
      installError = e.toString();
    }
    updateProgress = null;
    notifyListeners();
  }

  // ---- optional leaderboard ------------------------------------------------

  bool get leaderboardPrompted => _prefs.getBool('lb_prompted') ?? false;
  void markLeaderboardPrompted() => _prefs.setBool('lb_prompted', true);

  late final LeaderboardRepo leaderboard = LeaderboardRepo(_prefs);

  /// Sends the last week of study minutes (nothing else) if signed in.
  Future<void> syncLeaderboard() async {
    if (!leaderboard.signedIn || leaderboard.nickname == null) return;
    final now = clock.now();
    final days = <String, int>{};
    for (var i = 0; i < 7; i++) {
      final d = addDays(dateOnly(now), -i);
      final m = log.minutesOn(d);
      days['${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}'] = m;
    }
    try {
      await leaderboard.pushMinutes(days);
    } catch (_) {}
  }

  // ---- Hindi chapter names, my syllabus, paper analysis --------------------

  /// Hindi chapter names keyed by chapter id, bundled with the app.
  Map<String, String> hindi = {};

  Future<void> _loadHindi() async {
    try {
      final raw = await rootBundle.loadString('assets/hindi_names.json');
      hindi = Map<String, String>.from(jsonDecode(raw) as Map);
    } catch (_) {}
  }

  /// Chapters of this class and stream (English names, sub-topics) for matching.
  List<MatchChapter> get matchChapters {
    final out = <MatchChapter>[];
    for (final sj in content.curriculum(classLevel)) {
      final st = sj['stream'] as String?;
      if (classLevel >= 11 && st != null && stream != null && st != stream) continue;
      if (subjectIds != null && !subjectIds!.contains(sj['id'])) continue;
      for (final cj in ((sj['chapters'] as List?) ?? const [])) {
        final c = Map<String, dynamic>.from(cj as Map);
        out.add(MatchChapter(
          id: c['id'] as String,
          subjectId: sj['id'] as String,
          name: c['name_en'] as String,
          topics: [
            for (final t in ((c['subtopics'] as List?) ?? const []))
              (t as Map)['name_en'] as String
          ],
        ));
      }
    }
    return out;
  }

  /// Checked papers, oldest first. They stay on the phone.
  List<TestResult> tests = [];

  /// Saves a checked paper (or replaces it when [id] is given). Returns its id.
  String saveTest({
    String? id,
    required String name,
    required double got,
    required double total,
    required List<String> weakChapters,
    required int wrongCount,
    required int questionCount,
  }) {
    final tid = id ?? _newId();
    final old = tests.indexWhere((t) => t.id == tid);
    final r = TestResult(
      id: tid,
      name: name.trim().isEmpty ? 'Test' : name.trim(),
      date: old >= 0 ? tests[old].date : clock.now(),
      got: got,
      total: total,
      weakChapters: weakChapters,
      wrongCount: wrongCount,
      questionCount: questionCount,
    );
    if (old >= 0) {
      tests[old] = r;
    } else {
      tests = [...tests, r];
    }
    _save();
    notifyListeners();
    return tid;
  }

  void renameTest(String id, String name) {
    for (final t in tests) {
      if (t.id == id && name.trim().isNotEmpty) t.name = name.trim();
    }
    _save();
    notifyListeners();
  }

  void deleteTest(String id) {
    tests = [for (final t in tests) if (t.id != id) t];
    _save();
    notifyListeners();
  }

  List<ExamScope> scopes = [];

  void saveScope(String? id, String name, Set<String> chapterIds) {
    final i = scopes.indexWhere((x) => x.id == id);
    if (i >= 0) {
      scopes[i] = scopes[i].copyWith(name: name, chapterIds: chapterIds);
    } else {
      scopes = [...scopes, ExamScope(id: _newId(), name: name, chapterIds: chapterIds)];
    }
    _save();
    notifyListeners();
  }

  void deleteScope(String id) {
    scopes = [for (final x in scopes) if (x.id != id) x];
    _save();
    notifyListeners();
  }

  /// The roadmap limited to one exam scope (or all of it when [scope] is null).
  Roadmap roadmapFor(ExamScope? scope) {
    if (scope == null) return roadmap;
    return Roadmap([
      for (final sub in roadmap.subjects)
        if (sub.chapters.any((c) => scope.chapterIds.contains(c.id)))
          Subject(
            id: sub.id,
            name: sub.name,
            isCustom: sub.isCustom,
            chapters: [for (final c in sub.chapters) if (scope.chapterIds.contains(c.id)) c],
          ),
    ]);
  }

  /// Marks chapters that cost real marks in a paper as weak in the roadmap.
  /// Returns how many were changed.
  int applyPaperResult(List<WeakChapter> weak, {double minShare = 0.4}) {
    var n = 0;
    for (final w in weak) {
      if (w.lostShare < minShare) continue;
      rateChapter(w.chapterId, ChapterRating.weak);
      n++;
    }
    return n;
  }

  /// True once the roadmap comes from the official curriculum, not the sample.
  bool realContent = false;

  Future<void> refreshContent() async {
    await content.refresh();
    notifyListeners();
  }

  void completeOnboarding({required int classLevel, String? stream, Set<String>? subjects}) {
    if (classLevel != this.classLevel || stream != this.stream) {
      subjectIds = null;
      _prefs.remove('subjects');
    }
    if (subjects != null && subjects.isNotEmpty) {
      subjectIds = subjects;
      _prefs.setStringList('subjects', subjects.toList());
    }
    this.classLevel = classLevel;
    this.stream = classLevel >= 11 ? stream : null;
    onboarded = true;
    _prefs.setInt('class', classLevel);
    if (this.stream == null) {
      _prefs.remove('stream');
    } else {
      _prefs.setString('stream', this.stream!);
    }
    _prefs.setBool('onboarded', true);
    syncRoadmap(fetch: true);
    notifyListeners();
  }

  void setLang(String l) {
    lang = l;
    _prefs.setString('lang', l);
    notifyListeners();
    _pushGuard();
    syncRoadmap();
  }

  void setGoal(int minutes) {
    dailyGoalMinutes = minutes;
    _prefs.setInt('goal', minutes);
    notifyListeners();
  }

  void setExamDate(DateTime? d) {
    examDate = d == null ? null : dateOnly(d);
    if (examDate == null) {
      _prefs.remove('exam');
    } else {
      _prefs.setInt('exam', examDate!.millisecondsSinceEpoch);
    }
    notifyListeners();
    _pushGuard();
  }

  /// Subjects offered for a class (and stream, from class 11), from the
  /// cached curriculum.
  List<({String id, String name})> availableSubjects(int cls, String? st) => [
        for (final sj in content.curriculum(cls))
          if (!(cls >= 11 && st != null && sj['stream'] != null && sj['stream'] != st))
            (
              id: sj['id'] as String,
              name: lang == 'hi'
                  ? ((sj['name_hi'] as String?) ?? sj['name_en'] as String)
                  : sj['name_en'] as String,
            ),
      ];

  SubjectFilter get _filter => SubjectFilter([
        for (final sj in content.curriculum(classLevel))
          if (!(classLevel >= 11 &&
              stream != null &&
              sj['stream'] != null &&
              sj['stream'] != stream))
            (id: sj['id'] as String, name: sj['name_en'] as String),
      ], subjectIds);

  /// Documents of the student's class and chosen subjects.
  List<Doc> get visibleDocs {
    final f = _filter;
    return [
      for (final d in content.docs)
        if (d.classLevel == classLevel && f.shows(d.title,
            subjectId: d.subjectId,
            strict: d.kind == 'sample_paper' || d.kind == 'marking_scheme' || d.kind == 'syllabus')) d,
    ];
  }

  /// Notices of the student's class that are not about a subject they skipped.
  List<Notice> get visibleNotices {
    final f = _filter;
    return [
      for (final n in content.noticesFor(classLevel))
        if (f.shows(n.title)) n,
    ];
  }

  void setSubjects(Set<String>? ids) {
    subjectIds = (ids == null || ids.isEmpty) ? null : ids;
    if (subjectIds == null) {
      _prefs.remove('subjects');
    } else {
      _prefs.setStringList('subjects', subjectIds!.toList());
    }
    syncRoadmap();
    notifyListeners();
  }

  /// Changes timer lengths. Ignored while a session is running.
  void setTimes({int? focus, int? shortBreak, int? longBreak, int? cycle}) {
    if (engine.status != FocusStatus.idle) return;
    final cur = engine.settings;
    engine.settings = FocusSettings(
      focus: focus != null ? Duration(minutes: focus) : cur.focus,
      shortBreak:
          shortBreak != null ? Duration(minutes: shortBreak) : cur.shortBreak,
      longBreak:
          longBreak != null ? Duration(minutes: longBreak) : cur.longBreak,
      sessionsBeforeLongBreak: cycle ?? cur.sessionsBeforeLongBreak,
      awayGrace: Duration.zero,
    );
    final s = engine.settings;
    _prefs.setInt('focusMin', s.focus.inMinutes);
    _prefs.setInt('shortMin', s.shortBreak.inMinutes);
    _prefs.setInt('longMin', s.longBreak.inMinutes);
    _prefs.setInt('cycle', s.sessionsBeforeLongBreak);
    notifyListeners();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  /// Rebuilds the caller whenever the state changes.
  static AppState of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Reads the state without subscribing (for callbacks).
  static AppState read(BuildContext c) =>
      c.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
