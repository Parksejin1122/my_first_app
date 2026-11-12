import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const dailyGoalXp = 50;

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

class Quest {
  const Quest(this.emoji, this.title, this.now, this.goal);

  final String emoji;
  final String title;
  final int now;
  final int goal;

  bool get done => now >= goal;
  double get ratio => goal == 0 ? 0.0 : (now / goal).clamp(0.0, 1.0).toDouble();
}

class SessionReward {
  const SessionReward({
    required this.previousXp,
    required this.earnedXp,
    required this.progress,
  });

  final int previousXp;
  final int earnedXp;
  final GameProgress progress;
}

/// XP, 연속 학습, 이번 주 기록, 일일 퀘스트.
class GameProgress {
  GameProgress();

  static const _key = 'study_game_progress_v1';

  /// 값이 저장될 때마다 1씩 늘어난다. 화면들이 이걸 듣고 새로 고친다.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  int totalXp = 0;
  int todayXp = 0;
  int streak = 0;
  int bestStreak = 0;
  int sessions = 0;
  int todaySessions = 0;
  int todayCorrect = 0;
  int todayCombo = 0;
  String lastStudyDate = '';
  String todayDate = '';
  String lastSessionId = '';
  String lastBonusId = '';
  List<String> days = [];

  int get level => totalXp ~/ 100 + 1;
  int get levelXp => totalXp % 100;
  int get todayIndex => _today().weekday - 1;

  List<Quest> get quests => [
        Quest('🎯', '세션 2번 끝내기', todaySessions, 2),
        Quest('✅', '정답 12개 맞히기', todayCorrect, 12),
        Quest('🔥', '5연속 정답 만들기', todayCombo, 5),
      ];

  /// 이번 주 월~일에 학습했는지.
  List<bool> weekChecks() {
    final t = _today();
    final mon = DateTime(t.year, t.month, t.day - (t.weekday - 1));
    return [
      for (var i = 0; i < 7; i++)
        days.contains(dayKey(DateTime(mon.year, mon.month, mon.day + i))),
    ];
  }

  static int _i(Object? v) => v is int ? v : (v is num ? v.toInt() : 0);
  static String _s(Object? v) => v is String ? v : '';

  static GameProgress _decode(String? raw) {
    final g = GameProgress();
    if (raw == null) return g;
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return g;
      g.totalXp = _i(j['totalXp']);
      g.todayXp = _i(j['todayXp']);
      g.streak = _i(j['streak']);
      g.bestStreak = _i(j['bestStreak']);
      g.sessions = _i(j['completedSessions'] ?? j['sessions']);
      g.todaySessions = _i(j['todaySessions']);
      g.todayCorrect = _i(j['todayCorrect']);
      g.todayCombo = _i(j['todayCombo']);
      g.lastStudyDate = _s(j['lastStudyDate']);
      g.todayDate = _s(j['todayDate']);
      g.lastSessionId = _s(j['lastSessionId']);
      g.lastBonusId = _s(j['lastBonusId']);
      final d = j['days'];
      if (d is List) g.days = d.whereType<String>().toList();
    } catch (_) {}
    return g;
  }

  String _encode() => jsonEncode({
        'totalXp': totalXp,
        'todayXp': todayXp,
        'streak': streak,
        'bestStreak': bestStreak,
        'completedSessions': sessions,
        'todaySessions': todaySessions,
        'todayCorrect': todayCorrect,
        'todayCombo': todayCombo,
        'lastStudyDate': lastStudyDate,
        'todayDate': todayDate,
        'lastSessionId': lastSessionId,
        'lastBonusId': lastBonusId,
        'days': days,
      });

  /// 날짜가 바뀌었으면 오늘 기록을 비우고, 하루를 건너뛰었으면 연속을 끊는다.
  void _roll() {
    final t = _today();
    final today = dayKey(t);
    if (todayDate != today) {
      todayDate = today;
      todayXp = 0;
      todaySessions = 0;
      todayCorrect = 0;
      todayCombo = 0;
    }
    final yesterday = dayKey(DateTime(t.year, t.month, t.day - 1));
    if (lastStudyDate != today && lastStudyDate != yesterday) streak = 0;
    if (lastStudyDate.isNotEmpty && !days.contains(lastStudyDate)) {
      days.add(lastStudyDate);
    }
    if (bestStreak < streak) bestStreak = streak;
  }

  static Future<GameProgress> load() async {
    String? raw;
    try {
      final p = await SharedPreferences.getInstance();
      raw = p.getString(_key);
    } catch (_) {}
    final g = _decode(raw);
    g._roll();
    return g;
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, _encode());
    } catch (_) {}
    changes.value = changes.value + 1;
  }

  /// 세션 완료 기록. 같은 sessionId로는 한 번만 지급한다.
  static Future<SessionReward> recordSession({
    required String sessionId,
    required int xp,
    required int correct,
    required int bestCombo,
  }) async {
    final g = await load();
    final before = g.totalXp;
    if (g.lastSessionId == sessionId) {
      return SessionReward(previousXp: before, earnedXp: 0, progress: g);
    }
    final today = dayKey(_today());
    if (g.lastStudyDate != today) g.streak = g.streak + 1;
    g.lastStudyDate = today;
    if (g.streak > g.bestStreak) g.bestStreak = g.streak;
    if (!g.days.contains(today)) g.days.add(today);
    if (g.days.length > 120) g.days = g.days.sublist(g.days.length - 120);
    g.totalXp += xp;
    g.todayXp += xp;
    g.sessions += 1;
    g.todaySessions += 1;
    g.todayCorrect += correct;
    if (bestCombo > g.todayCombo) g.todayCombo = bestCombo;
    g.lastSessionId = sessionId;
    await g._save();
    return SessionReward(previousXp: before, earnedXp: xp, progress: g);
  }

  /// 보너스 상자 XP. 세션당 한 번만 지급한다.
  static Future<GameProgress> addBonus(String sessionId, int xp) async {
    final g = await load();
    if (g.lastBonusId == sessionId) return g;
    g.lastBonusId = sessionId;
    g.totalXp += xp;
    g.todayXp += xp;
    await g._save();
    return g;
  }

  /// 상자에서 나올 XP를 뽑는다. 작은 값이 자주, 큰 값이 가끔 나온다.
  static int rollBonus() {
    const table = [5, 5, 5, 5, 10, 10, 10, 15, 15, 20, 40];
    return table[math.Random().nextInt(table.length)];
  }
}
