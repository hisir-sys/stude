import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stude_core/stude_core.dart';

import '../data/content_repo.dart';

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
  DateTime examDate = DateTime(2027, 2, 16);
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
    final st = _prefs.getInt('start');
    startDate = st != null
        ? DateTime.fromMillisecondsSinceEpoch(st)
        : dateOnly(clock.now());
    if (st == null) _prefs.setInt('start', startDate.millisecondsSinceEpoch);

    final rj = _prefs.getString('roadmap');
    roadmap = rj != null
        ? Roadmap.fromJson(jsonDecode(rj) as Map<String, dynamic>)
        : sampleRoadmap();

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
    return true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      engine.appForegrounded();
      _collect();
      _save();
      notifyListeners();
    } else if (state == AppLifecycleState.paused) {
      engine.appBackgrounded();
      _save();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // ---- focus actions -----------------------------------------------------

  void startFocus({String? topicId}) {
    engine.start(topicId: topicId);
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

  int get daysToExam => daysBetween(clock.now(), examDate);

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
      expectedProgress: expectedProgress(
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
          name: c['name_en'] as String,
          topics: topics,
          avgMarks: (c['avg_marks'] as num).toDouble(),
          effort: (c['effort'] as num).toInt(),
          rating: oldCh[cid]?.rating ?? ChapterRating.ok,
        ));
      }
      subjects.add(Subject(id: sj['id'] as String, name: sj['name_en'] as String, chapters: chapters));
    }
    if (subjects.isEmpty) return;
    roadmap = Roadmap(subjects);
    realContent = true;
    _save();
    notifyListeners();
  }

  /// True once the roadmap comes from the official curriculum, not the sample.
  bool realContent = false;

  Future<void> refreshContent() async {
    await content.refresh();
    notifyListeners();
  }

  void completeOnboarding({required int classLevel, String? stream}) {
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
  }

  void setGoal(int minutes) {
    dailyGoalMinutes = minutes;
    _prefs.setInt('goal', minutes);
    notifyListeners();
  }

  void setExamDate(DateTime d) {
    examDate = dateOnly(d);
    _prefs.setInt('exam', examDate.millisecondsSinceEpoch);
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
