import 'package:flutter/material.dart';

import 'buddy.dart';
import 'exam_short_session_page.dart';
import 'game_progress.dart';
import 'study_models.dart';
import 'study_session_page.dart';
import 'ui_kit.dart';

/// 홈: 캐릭터, 오늘 목표, 이번 주 기록, 일일 퀘스트, 학습 길.
class StudyHomePage extends StatefulWidget {
  const StudyHomePage({super.key});

  @override
  State<StudyHomePage> createState() => _StudyHomePageState();
}

class _StudyHomePageState extends State<StudyHomePage> {
  static final DateTime _examDay = DateTime(2027, 11, 28);

  GameProgress? _g;
  StudyStats? _stats;
  List<UnitInfo> _units = const [];
  String _line = BuddyLines.greet();
  bool _showTip = true;

  @override
  void initState() {
    super.initState();
    GameProgress.changes.addListener(_reload);
    BuddyStore.selected.addListener(_newLine);
    _reload();
  }

  @override
  void dispose() {
    GameProgress.changes.removeListener(_reload);
    BuddyStore.selected.removeListener(_newLine);
    super.dispose();
  }

  Future<void> _reload() async {
    final g = await GameProgress.load();
    final s = await StudyRepo.stats();
    final u = await StudyRepo.units();
    if (!mounted) return;
    setState(() {
      _g = g;
      _stats = s;
      _units = u;
    });
  }

  /// 캐릭터를 누르면 인사말과 시험 팁을 번갈아 보여 준다.
  void _newLine() {
    if (!mounted) return;
    setState(() {
      _line = _showTip ? BuddyLines.tip() : BuddyLines.greet();
      _showTip = !_showTip;
    });
  }

  int get _dday {
    final n = DateTime.now();
    return _examDay.difference(DateTime(n.year, n.month, n.day)).inDays;
  }

  @override
  Widget build(BuildContext context) {
    final g = _g;
    final s = _stats;
    if (g == null || s == null) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
            children: [
              _statsRow(g),
              const SizedBox(height: 18),
              BuddySays(
                text: _line,
                mood: g.todaySessions > 0 ? Mood.happy : Mood.talk,
                size: 104,
                onBuddyTap: _newLine,
              ),
              const SizedBox(height: 18),
              _startCard(g, s),
              const SizedBox(height: 14),
              const ExamShortHomeCard(),
              const SizedBox(height: 22),
              _title('이번 주 연속 학습'),
              RoundCard(
                child: Column(
                  children: [
                    WeekStrip(checks: g.weekChecks(), today: g.todayIndex),
                    const SizedBox(height: 12),
                    Text(
                      g.streak == 0
                          ? '오늘 한 판 하면 연속 학습 1일이 시작돼!'
                          : '🔥 ${g.streak}일 연속 · 최고 ${g.bestStreak}일',
                      style: const TextStyle(
                        color: C.sub,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              _title('오늘의 퀘스트'),
              for (final q in g.quests)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _questCard(q),
                ),
              const SizedBox(height: 12),
              _title('학습 길'),
              if (_units.isEmpty)
                const Text(
                  '아직 단원이 없어. assets/concepts 폴더의 JSON에 개념을 넣어 줘.',
                  style: TextStyle(color: C.sub),
                )
              else
                _path(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _title(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w900,
          color: C.ink,
        ),
      ),
    );
  }

  Widget _statsRow(GameProgress g) {
    final d = _dday;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Pill(
          emoji: '🔥',
          text: '${g.streak}일',
          color: C.orangeDark,
          bg: const Color(0xFFFFF0D6),
        ),
        Pill(
          emoji: '⚡',
          text: '${g.totalXp} XP',
          color: C.yellowDark,
          bg: const Color(0xFFFFF7D6),
        ),
        Pill(
          emoji: '🏅',
          text: 'Lv.${g.level}',
          color: C.purpleDark,
          bg: const Color(0xFFEFE7FF),
        ),
        Pill(
          emoji: '🎯',
          text: d >= 0 ? 'D-$d' : 'D+${-d}',
          color: C.blueDark,
          bg: C.blueSoft,
        ),
      ],
    );
  }

  Widget _startCard(GameProgress g, StudyStats s) {
    final done = g.todayXp >= dailyGoalXp;
    final label = s.total == 0
        ? '개념을 먼저 넣어 줘'
        : (done ? '한 판 더!' : (g.todaySessions == 0 ? '오늘 학습 시작' : '이어서 학습'));
    return Container(
      padding: const EdgeInsets.all(18),
      margin: const EdgeInsets.only(bottom: 5),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF7B5CFF), Color(0xFF4CA8FF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(color: Color(0xFF5A45C9), offset: Offset(0, 5)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                done ? '오늘 목표 달성! 🎉' : '오늘의 목표',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              Text(
                '${g.todayXp} / $dailyGoalXp XP',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GameBar(
            value: g.todayXp / dailyGoalXp,
            color: C.yellow,
            track: Colors.white24,
          ),
          const SizedBox(height: 12),
          Text(
            '복습할 개념 ${s.due}개 · 새 개념 ${s.fresh}개 · 문제 ${s.questions}개',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          ChunkyButton(
            label: label,
            icon: Icons.play_arrow_rounded,
            color: C.yellow,
            shade: C.yellowDark,
            textColor: C.ink,
            onTap: s.total == 0 ? null : () => startSession(context),
          ),
        ],
      ),
    );
  }

  Widget _questCard(Quest q) {
    return RoundCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Text(q.emoji, style: const TextStyle(fontSize: 26)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  q.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: C.ink,
                  ),
                ),
                const SizedBox(height: 6),
                GameBar(
                  value: q.ratio,
                  color: q.done ? C.green : C.blue,
                  height: 12,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            q.done ? '완료!' : '${q.now}/${q.goal}',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: q.done ? C.greenDark : C.sub,
            ),
          ),
        ],
      ),
    );
  }

  /// 단원을 지그재그 길로 보여 준다. 누르면 그 단원만 학습한다.
  Widget _path() {
    const xs = [0.0, 0.45, 0.7, 0.45, 0.0, -0.45, -0.7, -0.45];
    return Column(
      children: [
        for (var i = 0; i < _units.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Align(
              alignment: Alignment(xs[i % xs.length], 0),
              child: _node(_units[i]),
            ),
          ),
      ],
    );
  }

  Widget _node(UnitInfo u) {
    final done = u.total > 0 && u.learned >= u.total;
    final started = u.learned > 0;
    final color = done ? C.yellow : (started ? C.green : C.blue);
    final shade = done ? C.yellowDark : (started ? C.greenDark : C.blueDark);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => startSession(
        context,
        filter: SessionFilter(subject: u.subject, unit: u.unit),
      ),
      child: SizedBox(
        width: 150,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 78,
                  height: 70,
                  margin: const EdgeInsets.only(bottom: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: const BorderRadius.all(
                      Radius.elliptical(39, 35),
                    ),
                    boxShadow: [
                      BoxShadow(color: shade, offset: const Offset(0, 6)),
                    ],
                  ),
                  child: Text(
                    done ? '⭐' : subjectEmoji(u.subject),
                    style: const TextStyle(fontSize: 30),
                  ),
                ),
                if (u.due > 0)
                  Positioned(
                    right: -8,
                    top: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: C.red,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Text(
                        '${u.due}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              u.unit,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: C.ink,
              ),
            ),
            Text(
              '${u.subject} · ${u.learned}/${u.total}',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: C.sub,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
