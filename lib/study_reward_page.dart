import 'package:flutter/material.dart';

import 'buddy.dart';
import 'game_progress.dart';
import 'study_models.dart';
import 'study_session_page.dart';
import 'ui_kit.dart';
import 'voice.dart';

/// 세션이 끝난 뒤: 결과 요약 → 보너스 상자 → 연속 학습(이번 주) → 한 판 더.
class StudyRewardPage extends StatefulWidget {
  const StudyRewardPage({
    super.key,
    required this.sessionId,
    required this.previousXp,
    required this.earnedXp,
    required this.correct,
    required this.total,
    required this.bestCombo,
    required this.filter,
  });

  final String sessionId;
  final int previousXp;
  final int earnedXp;
  final int correct;
  final int total;
  final int bestCombo;
  final SessionFilter filter;

  @override
  State<StudyRewardPage> createState() => _StudyRewardPageState();
}

class _StudyRewardPageState extends State<StudyRewardPage> {
  static const _numStyle = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w900,
    color: C.ink,
  );

  int _step = 0;
  int? _bonus;
  bool _opening = false;
  bool _busy = false;
  GameProgress? _g;

  bool get _perfect => widget.total > 0 && widget.correct == widget.total;

  @override
  void initState() {
    super.initState();
    _load();
    Voice.speak(
      _perfect ? '완벽해! 전부 맞혔어!' : '세션 완료! 수고했어!',
      pitch: BuddyStore.current.pitch,
    );
  }

  Future<void> _load() async {
    final g = await GameProgress.load();
    if (mounted) setState(() => _g = g);
  }

  Future<void> _openChest() async {
    if (_bonus != null || _opening) return;
    setState(() => _opening = true);
    final bonus = GameProgress.rollBonus();
    await Future<void>.delayed(const Duration(milliseconds: 900));
    final g = await GameProgress.addBonus(widget.sessionId, bonus);
    if (!mounted) return;
    setState(() {
      _bonus = bonus;
      _g = g;
      _opening = false;
    });
    Voice.speak('보너스 경험치 $bonus!', pitch: BuddyStore.current.pitch);
  }

  Future<void> _again() async {
    setState(() => _busy = true);
    await startSession(context, filter: widget.filter, replace: true);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final confetti = _step == 0 || (_step == 1 && _bonus != null);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: SizedBox(
                            key: ValueKey(_step),
                            width: double.infinity,
                            child: _body(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ..._buttons(),
                ],
              ),
            ),
            if (confetti)
              Positioned.fill(
                child: ConfettiBurst(key: ValueKey('c$_step-${_bonus ?? 0}')),
              ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_step == 0) return _summary();
    if (_step == 1) return _chest();
    return _streak();
  }

  List<Widget> _buttons() {
    if (_step == 0) {
      return [
        ChunkyButton(label: '계속하기', onTap: () => setState(() => _step = 1)),
      ];
    }
    if (_step == 1) {
      if (_bonus == null) {
        return [
          ChunkyButton(
            label: _opening ? '여는 중...' : '상자 열기',
            color: C.purple,
            shade: C.purpleDark,
            onTap: _opening ? null : _openChest,
          ),
        ];
      }
      return [
        ChunkyButton(label: '계속하기', onTap: () => setState(() => _step = 2)),
      ];
    }
    return [
      ChunkyButton(
        label: '한 판 더!',
        icon: Icons.bolt_rounded,
        onTap: _busy ? null : _again,
      ),
      const SizedBox(height: 10),
      ChunkyButton(
        label: '홈으로',
        color: Colors.white,
        shade: C.line,
        border: C.line,
        textColor: C.blue,
        onTap: () => Navigator.of(context).pop(),
      ),
    ];
  }

  // ───────────── 1단계: 결과 요약 ─────────────

  Widget _summary() {
    final rate = widget.total == 0
        ? 0
        : (widget.correct * 100 / widget.total).round();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const PopIn(child: BuddyView(mood: Mood.happy, size: 150)),
        const SizedBox(height: 8),
        Text(
          _perfect ? '완벽해!' : '세션 완료!',
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w900,
            color: C.orange,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _perfect ? '한 번도 안 틀렸어. 이 기세로 한 판 더?' : '틀린 개념은 내일 복습에 다시 나와.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: C.sub, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: PopIn(
                delayMs: 150,
                child: _stat(
                  '획득 XP',
                  C.yellow,
                  CountUp(value: widget.earnedXp, prefix: '+', style: _numStyle),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PopIn(
                delayMs: 300,
                child: _stat(
                  '첫 시도 정답',
                  C.green,
                  CountUp(value: rate, suffix: '%', style: _numStyle),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PopIn(
                delayMs: 450,
                child: _stat(
                  '최고 콤보',
                  C.orange,
                  CountUp(value: widget.bestCombo, style: _numStyle),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _stat(String label, Color color, Widget value) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
            ),
            child: value,
          ),
        ],
      ),
    );
  }

  // ───────────── 2단계: 보너스 상자 ─────────────

  Widget _chest() {
    final b = _bonus;
    final big = (b ?? 0) >= 20;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          b == null ? '보너스 상자 도착!' : '보너스 획득!',
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            color: C.purple,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          b == null ? '오늘은 뭐가 들었을까? 눌러서 열어 봐.' : '상자는 세션을 끝낼 때마다 하나씩 나와.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: C.sub, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 26),
        if (b == null)
          GestureDetector(
            onTap: _openChest,
            child: _Wobble(
              fast: _opening,
              child: const Text('🎁', style: TextStyle(fontSize: 120)),
            ),
          )
        else
          PopIn(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('✨', style: TextStyle(fontSize: 60)),
                Text(
                  '+$b XP',
                  style: const TextStyle(
                    fontSize: 54,
                    fontWeight: FontWeight.w900,
                    color: C.yellowDark,
                  ),
                ),
                if (big)
                  const Text(
                    '대박! 큰 게 나왔어!',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: C.orange,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  // ───────────── 3단계: 연속 학습 ─────────────

  Widget _streak() {
    final g = _g;
    if (g == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final left = dailyGoalXp - g.todayXp;
    final message = left <= 0
        ? '오늘 목표 달성! 내일도 오면 ${g.streak + 1}일 연속이야.'
        : '오늘 목표까지 $left XP 남았어. 한 판 더 하면 금방이야!';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const PopIn(child: Text('🔥', style: TextStyle(fontSize: 92))),
        CountUp(
          value: g.streak,
          style: const TextStyle(
            fontSize: 72,
            height: 1.05,
            fontWeight: FontWeight.w900,
            color: C.orange,
          ),
        ),
        const Text(
          '일 연속 학습',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: C.orange,
          ),
        ),
        const SizedBox(height: 20),
        RoundCard(
          child: Column(
            children: [
              WeekStrip(checks: g.weekChecks(), today: g.todayIndex),
              const Divider(height: 28, color: C.line),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: C.sub,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: GameBar(value: g.todayXp / dailyGoalXp, color: C.yellow),
            ),
            const SizedBox(width: 10),
            Text(
              '${g.todayXp} / $dailyGoalXp XP',
              style: const TextStyle(fontWeight: FontWeight.w900, color: C.ink),
            ),
          ],
        ),
      ],
    );
  }
}

/// 좌우로 흔들리는 효과(보너스 상자).
class _Wobble extends StatefulWidget {
  const _Wobble({required this.child, this.fast = false});

  final Widget child;
  final bool fast;

  @override
  State<_Wobble> createState() => _WobbleState();
}

class _WobbleState extends State<_Wobble> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Transform.rotate(
        angle: (_c.value - 0.5) * (widget.fast ? 0.6 : 0.16),
        child: child,
      ),
      child: widget.child,
    );
  }
}
