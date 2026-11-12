import 'package:flutter/material.dart';

import 'buddy.dart';
import 'game_progress.dart';
import 'question_views.dart';
import 'study_models.dart';
import 'study_reward_page.dart';
import 'ui_kit.dart';
import 'voice.dart';

/// 조건에 맞는 세션을 만들어 연다. [replace]가 true면 현재 화면을 대신한다.
Future<void> startSession(
  BuildContext context, {
  SessionFilter filter = const SessionFilter(),
  bool replace = false,
}) async {
  final items = await StudyRepo.buildSession(filter);
  if (!context.mounted) return;
  if (items.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('풀 수 있는 문제가 아직 없어. 개념 JSON을 확인해 줘.')),
    );
    return;
  }
  final route = MaterialPageRoute<void>(
    builder: (_) => StudySessionPage(items: items, filter: filter),
  );
  if (replace) {
    await Navigator.of(context).pushReplacement(route);
  } else {
    await Navigator.of(context).push(route);
  }
}

enum _Phase { reading, answer, selfCheck, feedback }

class StudySessionPage extends StatefulWidget {
  const StudySessionPage({super.key, required this.items, required this.filter});

  final List<SessionItem> items;
  final SessionFilter filter;

  @override
  State<StudySessionPage> createState() => _StudySessionPageState();
}

class _StudySessionPageState extends State<StudySessionPage> {
  final String _sessionId = DateTime.now().microsecondsSinceEpoch.toString();
  final List<SessionItem> _queue = [];
  final Map<String, int> _asked = {};
  final Map<String, int> _wrong = {};
  final Set<String> _introduced = {};

  int _total = 0;
  int _index = 0;
  int _cleared = 0;
  int _combo = 0;
  int _bestCombo = 0;
  int _firstCorrect = 0;
  int _retryCorrect = 0;
  int _burst = 0;
  bool _lastCorrect = false;
  bool _finishing = false;
  _Phase _phase = _Phase.answer;
  QAnswer _answer = const QAnswer();
  List<bool> _checks = [];
  String _bubble = '';
  Mood _mood = Mood.think;

  SessionItem get _item => _queue[_index];

  @override
  void initState() {
    super.initState();
    _queue.addAll(widget.items);
    _total = widget.items.length;
    _enter();
  }

  @override
  void dispose() {
    Voice.stop();
    super.dispose();
  }

  /// 현재 문제에 들어갈 때 상태를 초기화한다.
  void _enter() {
    final it = _item;
    _answer = const QAnswer();
    _checks = [];
    if (it.isNew && !it.retry && _introduced.add(it.concept.id)) {
      _phase = _Phase.reading;
      _mood = Mood.talk;
      _bubble = '새 개념이야! 소리 내서 한 번 읽고 문제로 가자.';
    } else {
      _phase = _Phase.answer;
      _mood = Mood.think;
      _bubble = it.retry
          ? '아까 틀린 문제야. 이번엔 맞혀 보자!'
          : BuddyLines.tipFor(it.question.type);
    }
  }

  void _startAnswer() {
    Voice.stop();
    setState(() {
      _phase = _Phase.answer;
      _mood = Mood.think;
      _bubble = BuddyLines.tipFor(_item.question.type);
    });
  }

  void _check({bool skip = false}) {
    FocusManager.instance.primaryFocus?.unfocus();
    final q = _item.question;
    if (!skip && q.selfGraded) {
      setState(() {
        _phase = _Phase.selfCheck;
        _checks = List<bool>.filled(q.checklist.length, false);
        _mood = Mood.think;
        _bubble = '모범 답안이랑 비교해서, 네가 쓴 요소만 체크해 줘.';
      });
      return;
    }
    _grade(!skip && (_answer.correct ?? false));
  }

  void _grade(bool ok) {
    final it = _item;
    final id = it.concept.id;
    setState(() {
      _lastCorrect = ok;
      _phase = _Phase.feedback;
      if (!it.retry) _asked[id] = (_asked[id] ?? 0) + 1;
      if (ok) {
        _combo++;
        if (_combo > _bestCombo) _bestCombo = _combo;
        if (it.retry) {
          _retryCorrect++;
        } else {
          _firstCorrect++;
        }
        _cleared++;
        _mood = Mood.happy;
        _bubble = BuddyLines.correct();
        if (_combo == 3 || _combo == 5 || _combo == 8) _burst++;
      } else {
        _combo = 0;
        _mood = Mood.sad;
        _bubble = BuddyLines.wrong();
        if (it.retry) {
          _cleared++;
        } else {
          _wrong[id] = (_wrong[id] ?? 0) + 1;
          _queue.add(SessionItem(it.concept, it.question, retry: true));
        }
      }
    });
    _speakFeedback(ok);
  }

  /// 표현만 다른 답을 직접 정답으로 바꾼다.
  void _override() {
    final it = _item;
    final id = it.concept.id;
    setState(() {
      _lastCorrect = true;
      _combo = 1;
      if (_bestCombo < 1) _bestCombo = 1;
      _mood = Mood.happy;
      _bubble = '오케이, 정답으로 인정!';
      if (it.retry) {
        _retryCorrect++;
      } else {
        _firstCorrect++;
        _cleared++;
        _wrong[id] = (_wrong[id] ?? 1) - 1;
        if (_queue.isNotEmpty &&
            _queue.last.retry &&
            identical(_queue.last.question, it.question)) {
          _queue.removeLast();
        }
      }
    });
  }

  void _speakFeedback(bool ok, {bool force = false}) {
    final q = _item.question;
    final pitch = BuddyStore.current.pitch;
    if (ok && !force) {
      Voice.speak(_bubble, pitch: pitch);
      return;
    }
    Voice.speak(
      '${ok ? '' : _bubble} 정답은, ${q.answerText}. ${q.explanation}',
      pitch: pitch,
      force: force,
    );
  }

  void _next() {
    Voice.stop();
    if (_index + 1 >= _queue.length) {
      _finish();
      return;
    }
    setState(() {
      _index++;
      _enter();
    });
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    final ok = <String, bool>{
      for (final id in _asked.keys) id: (_wrong[id] ?? 0) == 0,
    };
    await ProgressStore.apply(ok, _asked);
    final perfect = _firstCorrect == _total;
    final xp = 5 + _firstCorrect * 3 + _retryCorrect + (perfect ? 5 : 0);
    final reward = await GameProgress.recordSession(
      sessionId: _sessionId,
      xp: xp,
      correct: _firstCorrect,
      bestCombo: _bestCombo,
    );
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => StudyRewardPage(
          sessionId: _sessionId,
          previousXp: reward.previousXp,
          earnedXp: reward.earnedXp,
          correct: _firstCorrect,
          total: _total,
          bestCombo: _bestCombo,
          filter: widget.filter,
        ),
      ),
    );
  }

  Future<void> _close() async {
    final quit = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('정말 나갈 거야?',
            style: TextStyle(fontWeight: FontWeight.w900)),
        content: const Text('지금 나가면 이번 세션 기록은 저장되지 않아.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('나가기', style: TextStyle(color: C.sub)),
          ),
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('계속 풀기',
                style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
    if (quit == true && mounted) {
      Voice.stop();
      Navigator.of(context).pop();
    }
  }

  // ───────────── 화면 ─────────────

  @override
  Widget build(BuildContext context) {
    final it = _item;
    final reading = _phase == _Phase.reading;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _topBar(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.12, 0),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      child: SizedBox(
                        key: ValueKey('$_index-$reading'),
                        width: double.infinity,
                        child: reading ? _readingView(it) : _questionView(it),
                      ),
                    ),
                  ),
                ),
                _bottom(it.question),
              ],
            ),
            if (_burst > 0)
              Positioned.fill(
                child: ConfettiBurst(key: ValueKey(_burst), count: 45),
              ),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: _close,
            icon: const Icon(Icons.close_rounded, color: C.sub, size: 28),
          ),
          Expanded(
            child: GameBar(
              value: _total == 0 ? 0.0 : _cleared / _total,
              color: _combo >= 3 ? C.orange : C.green,
            ),
          ),
          const SizedBox(width: 8),
          if (_combo >= 2)
            PopIn(
              key: ValueKey(_combo),
              child: Pill(
                emoji: '🔥',
                text: '$_combo',
                color: C.orangeDark,
                bg: const Color(0xFFFFF0D6),
              ),
            ),
          ValueListenableBuilder<bool>(
            valueListenable: Voice.enabled,
            builder: (context, on, _) => IconButton(
              onPressed: () => Voice.setEnabled(!on),
              icon: Icon(
                on ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                color: C.sub,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _readingView(SessionItem it) {
    final c = it.concept;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BuddySays(text: _bubble, mood: _mood, size: 72),
        const SizedBox(height: 16),
        RoundCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Pill(text: '새 개념', color: Colors.white, bg: C.purple),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${c.subject} · ${c.unit}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: C.sub,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                c.title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: C.ink,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                c.explanation,
                style: const TextStyle(fontSize: 16, height: 1.7, color: C.ink),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => Voice.speak(
                    '${c.title}. ${c.explanation}',
                    pitch: BuddyStore.current.pitch,
                    force: true,
                  ),
                  icon: const Icon(Icons.volume_up_rounded, size: 20),
                  label: const Text('읽어 줘'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _questionView(SessionItem it) {
    final q = it.question;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Pill(text: q.label, color: Colors.white, bg: C.blue),
            const SizedBox(width: 6),
            if (it.retry) ...[
              const Pill(text: '다시 도전', color: Colors.white, bg: C.orange),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                '${it.concept.subject} · ${it.concept.title}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: C.sub,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        BuddySays(text: _bubble, mood: _mood, size: 64),
        const SizedBox(height: 16),
        if (q.passage.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: C.soft,
              borderRadius: BorderRadius.circular(14),
              border: const Border(left: BorderSide(color: C.blue, width: 5)),
            ),
            child: Text(
              q.passage,
              style: const TextStyle(fontSize: 15, height: 1.6, color: C.ink),
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (q.instruction.isNotEmpty) ...[
          Text(
            q.instruction,
            style: const TextStyle(
              fontSize: 20,
              height: 1.4,
              fontWeight: FontWeight.w900,
              color: C.ink,
            ),
          ),
          const SizedBox(height: 16),
        ],
        IgnorePointer(
          ignoring: _phase != _Phase.answer,
          child: QuestionView(
            q: q,
            easy: it.isNew,
            onAnswer: (a) => setState(() => _answer = a),
          ),
        ),
      ],
    );
  }

  Widget _bottom(Question q) {
    if (_phase == _Phase.selfCheck) {
      return SlideUp(key: ValueKey('s$_index'), child: _selfCheckPanel(q));
    }
    if (_phase == _Phase.feedback) {
      return SlideUp(key: ValueKey('f$_index'), child: _feedbackPanel(q));
    }
    final Widget child;
    if (_phase == _Phase.reading) {
      child = ChunkyButton(label: '읽었어! 문제 풀기', onTap: _startAnswer);
    } else {
      child = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ChunkyButton(
            label: '확인',
            onTap: _answer.ready ? () => _check() : null,
          ),
          TextButton(
            onPressed: () => _check(skip: true),
            child: const Text(
              '모르겠어',
              style: TextStyle(color: C.sub, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: C.line, width: 2)),
      ),
      child: child,
    );
  }

  Widget _selfCheckPanel(Question q) {
    final list = q.checklist;
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.6,
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      color: C.blueSoft,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '내가 쓴 요소만 체크해 줘',
            style: TextStyle(
              color: C.blueDark,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            '요소 하나가 1점이야. 전부 체크돼야 정답으로 쳐.',
            style: TextStyle(color: C.blueDark, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (var i = 0; i < list.length; i++)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _checks[i] = !_checks[i]),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              _checks[i]
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked,
                              color: _checks[i] ? C.green : C.sub,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                list[i],
                                style: const TextStyle(
                                  fontSize: 15,
                                  height: 1.45,
                                  fontWeight: FontWeight.w700,
                                  color: C.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          ChunkyButton(
            label: '채점 완료',
            color: C.blue,
            shade: C.blueDark,
            onTap: () => _grade(_checks.isNotEmpty && _checks.every((c) => c)),
          ),
        ],
      ),
    );
  }

  Widget _feedbackPanel(Question q) {
    final ok = _lastCorrect;
    final fg = ok ? C.greenDark : C.redDark;
    final canOverride = !ok &&
        (q.type == 'blank_input' ||
            q.type == 'name_recall' ||
            q.type == 'components');
    final showAnswer = !ok || q.selfGraded || q.type == 'ox';
    final title = ok
        ? (_combo >= 2 ? '${_combo}연속 정답!' : '정답이야!')
        : '아쉬워, 다시 보자';
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.55,
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      color: ok ? C.greenSoft : C.redSoft,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PopIn(
                child: Icon(
                  ok ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  color: fg,
                  size: 30,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: fg,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _speakFeedback(ok, force: true),
                icon: Icon(Icons.volume_up_rounded, color: fg),
              ),
            ],
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showAnswer) ...[
                    Text(
                      q.selfGraded ? '채점 요소' : '정답',
                      style: TextStyle(color: fg, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      q.answerText,
                      style: TextStyle(
                        color: fg,
                        fontSize: 16,
                        height: 1.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if (q.explanation.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      q.explanation,
                      style: TextStyle(color: fg, fontSize: 14, height: 1.5),
                    ),
                  ],
                  if (canOverride)
                    TextButton(
                      onPressed: _override,
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      child: Text(
                        '표현만 달랐어 → 내 답도 정답으로',
                        style: TextStyle(
                          color: fg,
                          fontWeight: FontWeight.w800,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          ChunkyButton(
            label: _finishing ? '저장 중...' : '계속하기',
            color: ok ? C.green : C.red,
            shade: ok ? C.greenDark : C.redDark,
            onTap: _finishing ? null : _next,
          ),
        ],
      ),
    );
  }
}
