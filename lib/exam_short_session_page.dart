import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'buddy.dart';
import 'game_progress.dart';
import 'past_exam_data.dart';
import 'past_exam_question_page.dart';
import 'ui_kit.dart';
import 'voice.dart';

// ───────────── 데이터 ─────────────

/// 세션에 나오는 단답형 기출 한 문항.
class ExamShortItem {
  const ExamShortItem(
    this.question,
    this.answer, {
    this.retry = false,
    this.isNew = false,
  });

  final ExamQuestion question;
  final ExamAnswer answer;

  /// 이번 세션에서 틀려서 다시 나온 문제.
  final bool retry;

  /// 한 번도 푼 적 없는 문제.
  final bool isNew;
}

/// 단답형 기출 진행 상황.
class ExamShortStats {
  const ExamShortStats({
    this.total = 0,
    this.due = 0,
    this.fresh = 0,
    this.learned = 0,
  });

  /// 예시 답안이 있는 단답형 문항 수.
  final int total;

  /// 오늘 복습할 문항 수.
  final int due;

  /// 아직 한 번도 안 푼 문항 수.
  final int fresh;

  /// 마지막으로 풀었을 때 맞힌 문항 수.
  final int learned;
}

class ExamShortSubjectStats {
  const ExamShortSubjectStats(this.subject, this.stats);

  final String subject;
  final ExamShortStats stats;
}

/// 단답형 기출의 복습 기록(기기에 저장)과 세션 만들기.
class ExamShortStore {
  ExamShortStore._();

  /// 한 판에 나오는 문항 수.
  static const sessionSize = 5;

  static const _key = 'exam_short_progress_v1';

  /// 맞힐 때마다 늘어나는 복습 간격(일).
  static const _intervals = <int>[1, 3, 7, 14, 30, 60];

  /// 기록이 바뀔 때마다 값이 올라간다.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static int _dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  static Future<Map<String, Map<String, int>>> _load() async {
    final out = <String, Map<String, int>>{};
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return out;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        for (final e in decoded.entries) {
          final v = e.value;
          if (v is Map<String, dynamic>) {
            final one = <String, int>{};
            for (final f in v.entries) {
              final n = f.value;
              if (n is num) one[f.key] = n.toInt();
            }
            out[e.key] = one;
          }
        }
      }
    } catch (_) {
      // 기록이 깨져 있으면 처음부터 다시 쌓는다.
    }
    return out;
  }

  static Future<List<ExamShortItem>> _pool(String? subject) async {
    final bank = await ExamBank.load();
    final list = <ExamShortItem>[];
    for (final q in bank.ofType('단답형')) {
      if (subject != null && q.subject != subject) continue;
      final a = bank.answerOf(q.id);
      if (a == null || a.items.isEmpty) continue;
      list.add(ExamShortItem(q, a));
    }
    return list;
  }

  static ExamShortStats _statsOf(
    List<ExamShortItem> pool,
    Map<String, Map<String, int>> rec,
    int today,
  ) {
    var due = 0;
    var fresh = 0;
    var learned = 0;
    for (final it in pool) {
      final r = rec[it.question.id];
      if (r == null) {
        fresh++;
        continue;
      }
      if ((r['due'] ?? 0) <= today) due++;
      if ((r['level'] ?? 0) > 0) learned++;
    }
    return ExamShortStats(
      total: pool.length,
      due: due,
      fresh: fresh,
      learned: learned,
    );
  }

  static Future<ExamShortStats> stats({String? subject}) async {
    final pool = await _pool(subject);
    final rec = await _load();
    return _statsOf(pool, rec, _dayKey(DateTime.now()));
  }

  /// 단답형 기출이 있는 과목별 진행 상황.
  static Future<List<ExamShortSubjectStats>> subjectStats() async {
    final pool = await _pool(null);
    final rec = await _load();
    final today = _dayKey(DateTime.now());
    final out = <ExamShortSubjectStats>[];
    for (final s in ExamBank.subjects) {
      final part = <ExamShortItem>[
        for (final it in pool)
          if (it.question.subject == s) it,
      ];
      if (part.isEmpty) continue;
      out.add(ExamShortSubjectStats(s, _statsOf(part, rec, today)));
    }
    return out;
  }

  /// 복습할 문항 → 안 푼 문항 → 나머지 순으로 한 판을 채운다.
  static Future<List<ExamShortItem>> buildSession({String? subject}) async {
    final pool = await _pool(subject);
    final rec = await _load();
    final today = _dayKey(DateTime.now());
    final rnd = math.Random();
    int dueOf(ExamShortItem it) => rec[it.question.id]?['due'] ?? 0;

    final due = <ExamShortItem>[];
    final fresh = <ExamShortItem>[];
    final later = <ExamShortItem>[];
    for (final it in pool) {
      if (!rec.containsKey(it.question.id)) {
        fresh.add(ExamShortItem(it.question, it.answer, isNew: true));
      } else if (dueOf(it) <= today) {
        due.add(it);
      } else {
        later.add(it);
      }
    }
    due.shuffle(rnd);
    due.sort((a, b) => dueOf(a).compareTo(dueOf(b)));
    fresh.shuffle(rnd);
    later.shuffle(rnd);
    later.sort((a, b) => dueOf(a).compareTo(dueOf(b)));

    // 안 푼 문항이 남아 있으면 복습은 3개까지만 먼저 넣는다.
    final dueFirst = fresh.isEmpty ? sessionSize : 3;
    final picked = <ExamShortItem>[...due.take(dueFirst)];
    for (final group in [fresh, due.skip(dueFirst), later]) {
      for (final it in group) {
        if (picked.length >= sessionSize) break;
        picked.add(it);
      }
    }
    picked.shuffle(rnd);
    return picked;
  }

  /// 첫 시도 결과(문항 id → 맞힘 여부)로 복습일을 다시 잡는다.
  static Future<void> apply(Map<String, bool> results) async {
    if (results.isEmpty) return;
    final rec = await _load();
    final now = DateTime.now();
    for (final e in results.entries) {
      final old = rec[e.key] ?? const <String, int>{};
      var level = old['level'] ?? 0;
      if (level < 0) level = 0;
      var days = 1;
      if (e.value) {
        final i = level >= _intervals.length ? _intervals.length - 1 : level;
        days = _intervals[i];
        level = level + 1;
      } else {
        level = 0;
      }
      rec[e.key] = <String, int>{
        'level': level,
        'due': _dayKey(DateTime(now.year, now.month, now.day + days)),
        'seen': (old['seen'] ?? 0) + 1,
        'wrong': (old['wrong'] ?? 0) + (e.value ? 0 : 1),
      };
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(rec));
    changes.value = changes.value + 1;
  }
}

// ───────────── 채점 ─────────────

final RegExp _junk = RegExp(r'''[\s·ㆍ,./\-_()\[\]{}'"‘’“”~:;!?]''');
final RegExp _paren = RegExp(r'\([^)]*\)');

String _norm(String s) => s.toLowerCase().replaceAll(_junk, '');

/// 띄어쓰기·문장부호·대소문자를 무시하고 인정 답안과 같은지 본다.
bool _matches(ExamAnswerItem item, String input) {
  final typed = <String>{
    _norm(input),
    _norm(input.replaceAll(_paren, '')),
  }..remove('');
  if (typed.isEmpty) return false;
  final keys = <String>{
    _norm(item.answer),
    _norm(item.answer.replaceAll(_paren, '')),
    for (final a in item.accept) _norm(a),
  }..remove('');
  return typed.any(keys.contains);
}

List<List<int>> _perms(int n) {
  final out = <List<int>>[];
  final cur = <int>[];
  final used = List<bool>.filled(n, false);
  void go() {
    if (cur.length == n) {
      out.add(List<int>.of(cur));
      return;
    }
    for (var i = 0; i < n; i++) {
      if (used[i]) continue;
      used[i] = true;
      cur.add(i);
      go();
      cur.removeLast();
      used[i] = false;
    }
  }

  go();
  return out;
}

class _Grade {
  const _Grade(this.marks, this.order);

  /// 입력 칸마다 맞았는지.
  final List<bool> marks;

  /// 입력 칸 i가 견주어진 답안 칸 번호.
  final List<int> order;

  bool get allCorrect => marks.isNotEmpty && marks.every((m) => m);
}

_Grade _gradeInputs(ExamAnswer a, List<String> inputs) {
  final n = a.items.length;
  List<bool> marksFor(List<int> order) => <bool>[
        for (var i = 0; i < n; i++) _matches(a.items[order[i]], inputs[i]),
      ];
  int score(List<bool> m) => m.where((x) => x).length;

  var best = List<int>.generate(n, (i) => i);
  var bestMarks = marksFor(best);
  if (a.anyOrder && n >= 2 && n <= 4) {
    for (final p in _perms(n)) {
      final m = marksFor(p);
      if (score(m) > score(bestMarks)) {
        best = p;
        bestMarks = m;
      }
    }
  }
  return _Grade(bestMarks, best);
}

// ───────────── 세션 열기 ─────────────

/// 단답형 기출 한 판을 연다. [subject]를 주면 그 과목만 나온다.
Future<void> startExamShortSession(
  BuildContext context, {
  String? subject,
  bool replace = false,
}) async {
  var items = const <ExamShortItem>[];
  try {
    items = await ExamShortStore.buildSession(subject: subject);
  } catch (_) {
    // 문항 파일을 못 읽으면 아래 안내가 나온다.
  }
  if (!context.mounted) return;
  if (items.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('풀 수 있는 단답형 기출이 없어. answers.json을 확인해 줘.'),
      ),
    );
    return;
  }
  final route = MaterialPageRoute<void>(
    builder: (_) => ExamShortSessionPage(items: items, subject: subject),
  );
  if (replace) {
    await Navigator.of(context).pushReplacement(route);
  } else {
    await Navigator.of(context).push(route);
  }
}

// ───────────── 세션 화면 ─────────────

enum _Phase { answer, feedback, done }

class ExamShortSessionPage extends StatefulWidget {
  const ExamShortSessionPage({super.key, required this.items, this.subject});

  final List<ExamShortItem> items;
  final String? subject;

  @override
  State<ExamShortSessionPage> createState() => _ExamShortSessionPageState();
}

class _ExamShortSessionPageState extends State<ExamShortSessionPage> {
  static const _tips = <String>[
    '기출 단답형이야. 빈칸에 들어갈 말을 정확히 써 보자.',
    '제시문에서 단서가 되는 말부터 찾아봐.',
    '용어는 교재에 나온 표기 그대로 쓰는 게 안전해.',
    '누구의 이론인지 먼저 떠올리면 답이 좁혀져.',
  ];

  final String _sessionId = DateTime.now().microsecondsSinceEpoch.toString();
  final List<ExamShortItem> _queue = [];
  final Map<String, bool> _results = {};
  final List<TextEditingController> _allFields = [];
  final ScrollController _scroll = ScrollController();

  List<TextEditingController> _fields = [];
  List<bool> _marks = [];
  List<int> _order = [];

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
  String _earnedText = '0';
  _Phase _phase = _Phase.answer;
  String _bubble = '';
  Mood _mood = Mood.think;

  ExamShortItem get _item => _queue[_index];

  bool get _ready => _fields.any((c) => c.text.trim().isNotEmpty);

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
    for (final c in _allFields) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  /// 현재 문제에 들어갈 때 상태를 초기화한다.
  void _enter() {
    final it = _item;
    final n = it.answer.items.length;
    _fields = List<TextEditingController>.generate(
      n,
      (_) => TextEditingController(),
    );
    _allFields.addAll(_fields);
    _marks = List<bool>.filled(n, false);
    _order = List<int>.generate(n, (i) => i);
    _phase = _Phase.answer;
    _mood = Mood.think;
    if (it.retry) {
      _bubble = '아까 틀린 문제야. 이번엔 맞혀 보자!';
    } else if (it.answer.anyOrder) {
      _bubble = '이 문제는 답을 쓰는 순서가 상관없어.';
    } else {
      _bubble = _tips[_index % _tips.length];
    }
  }

  void _check({bool skip = false}) {
    FocusManager.instance.primaryFocus?.unfocus();
    final it = _item;
    final g = _gradeInputs(
      it.answer,
      <String>[for (final c in _fields) c.text],
    );
    final ok = !skip && g.allCorrect;
    final id = it.question.id;
    setState(() {
      _marks = g.marks;
      _order = g.order;
      _lastCorrect = ok;
      _phase = _Phase.feedback;
      if (!it.retry) _results[id] = ok;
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
          _queue.add(ExamShortItem(it.question, it.answer, retry: true));
        }
      }
    });
    _speak(ok);
  }

  /// 표기만 다른 답을 직접 정답으로 바꾼다.
  void _override() {
    final it = _item;
    setState(() {
      _lastCorrect = true;
      _marks = List<bool>.filled(_marks.length, true);
      _combo = 1;
      if (_bestCombo < 1) _bestCombo = 1;
      _mood = Mood.happy;
      _bubble = '오케이, 정답으로 인정!';
      if (it.retry) {
        _retryCorrect++;
      } else {
        _firstCorrect++;
        _cleared++;
        _results[it.question.id] = true;
        if (_queue.isNotEmpty &&
            _queue.last.retry &&
            identical(_queue.last.question, it.question)) {
          _queue.removeLast();
        }
      }
    });
  }

  void _speak(bool ok, {bool force = false}) {
    final a = _item.answer;
    final pitch = BuddyStore.current.pitch;
    if (ok && !force) {
      Voice.speak(_bubble, pitch: pitch);
      return;
    }
    final answers = <String>[for (final it in a.items) it.answer].join(', ');
    final explain = force
        ? a.explain
            .replaceAll('㉠', '기역')
            .replaceAll('㉡', '니은')
            .replaceAll('㉢', '디귿')
        : '';
    Voice.speak(
      '${ok ? '' : _bubble} 정답은, $answers. $explain',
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
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    await ExamShortStore.apply(_results);
    final perfect = _firstCorrect == _total;
    final xp = 5 + _firstCorrect * 3 + _retryCorrect + (perfect ? 5 : 0);
    var earned = '$xp';
    try {
      final reward = await GameProgress.recordSession(
        sessionId: _sessionId,
        xp: xp,
        correct: _firstCorrect,
        bestCombo: _bestCombo,
      );
      earned = '${reward.earnedXp}';
    } catch (_) {
      // XP 저장에 실패해도 결과 화면은 보여 준다.
    }
    if (!mounted) return;
    setState(() {
      _earnedText = earned;
      _phase = _Phase.done;
      _mood = Mood.happy;
      _bubble = perfect
          ? '완벽해! 기출 감 제대로 잡았네.'
          : '수고했어! 틀린 문제는 내일 다시 나올 거야.';
    });
    Voice.speak(_bubble, pitch: BuddyStore.current.pitch);
  }

  Future<void> _close() async {
    final quit = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          '정말 나갈 거야?',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: const Text('지금 나가면 이번 판 기록은 저장되지 않아.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('나가기', style: TextStyle(color: C.sub)),
          ),
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text(
              '계속 풀기',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
    if (quit == true && mounted) {
      Voice.stop();
      Navigator.of(context).pop();
    }
  }

  Future<void> _openReview(List<ExamQuestion> list, int index) async {
    final bank = await ExamBank.load();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamQuestionViewPage(
          questions: list,
          initialIndex: index,
          bank: bank,
        ),
      ),
    );
  }

  // ───────────── 화면 ─────────────

  @override
  Widget build(BuildContext context) {
    if (_phase == _Phase.done) return _doneView();
    final it = _item;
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
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: KeyedSubtree(
                      key: ValueKey('q$_index'),
                      child: _questionView(it),
                    ),
                  ),
                ),
                _bottom(it),
              ],
            ),
            if (_burst > 0)
              Positioned.fill(child: _Confetti(key: ValueKey(_burst))),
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
            _Pop(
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

  Widget _questionView(ExamShortItem it) {
    final q = it.question;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            const Pill(text: '기출 단답형', color: Colors.white, bg: C.green),
            if (it.retry)
              const Pill(text: '다시 도전', color: Colors.white, bg: C.orange)
            else if (it.isNew)
              const Pill(text: '처음 푸는 문제', color: Colors.white, bg: C.purple),
            Pill(text: q.label),
            Pill(text: q.subject, color: C.blueDark, bg: C.blueSoft),
          ],
        ),
        const SizedBox(height: 14),
        BuddySays(text: _bubble, mood: _mood, size: 64),
        const SizedBox(height: 14),
        _imageCard(q),
        const SizedBox(height: 6),
        const Text(
          '문제를 누르면 크게 볼 수 있어.',
          style: TextStyle(
            color: C.sub,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < _fields.length; i++) _field(it, i),
      ],
    );
  }

  Widget _imageCard(ExamQuestion q) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ExamImageZoomPage(question: q),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.line, width: 2),
          ),
          child: AspectRatio(
            aspectRatio: q.aspect,
            child: Image.asset(
              q.image,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              errorBuilder: (context, error, stack) => const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    '문항 이미지를 불러오지 못했어.\n기출 탭에서 이 문항을 확인해 줘.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: C.sub, height: 1.5),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(ExamShortItem it, int i) {
    final label = it.answer.items[i].label;
    final locked = _phase != _Phase.answer;
    final last = i == _fields.length - 1;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: 2),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: C.ink,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _fields[i],
            readOnly: locked,
            textInputAction:
                last ? TextInputAction.done : TextInputAction.next,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (last && !locked && _ready) _check();
            },
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: C.ink,
            ),
            decoration: InputDecoration(
              hintText: '답을 써 줘',
              hintStyle: const TextStyle(
                color: C.sub,
                fontWeight: FontWeight.w600,
              ),
              filled: true,
              fillColor: C.soft,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              border: border(C.line),
              enabledBorder: border(C.line),
              focusedBorder: border(locked ? C.line : C.blue),
              suffixIcon: locked
                  ? Icon(
                      _marks[i]
                          ? Icons.check_circle_rounded
                          : Icons.cancel_rounded,
                      color: _marks[i] ? C.green : C.red,
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottom(ExamShortItem it) {
    if (_phase == _Phase.feedback) {
      return _Rise(key: ValueKey('f$_index'), child: _feedbackPanel(it));
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: C.line, width: 2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ChunkyButton(
            label: '확인',
            onTap: _ready ? () => _check() : null,
          ),
          TextButton(
            onPressed: () => _check(skip: true),
            child: const Text(
              '모르겠어',
              style: TextStyle(color: C.sub, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _feedbackPanel(ExamShortItem it) {
    final ok = _lastCorrect;
    final a = it.answer;
    final fg = ok ? C.greenDark : C.redDark;
    final lastOne = _index + 1 >= _queue.length;
    final title = ok
        ? (_combo >= 2 ? '${_combo}연속 정답!' : '정답이야!')
        : '아쉬워, 다시 보자';
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.6,
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      color: ok ? C.greenSoft : C.redSoft,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Pop(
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
                onPressed: () => _speak(ok, force: true),
                icon: Icon(Icons.volume_up_rounded, color: fg),
              ),
            ],
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < a.items.length; i++) _answerRow(a, i),
                  if (a.explain.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      a.explain,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.55,
                        color: C.ink,
                      ),
                    ),
                  ],
                  if (a.check) ...[
                    const SizedBox(height: 8),
                    _notice(
                      a.checkNote.isEmpty
                          ? '교재 확인 필요'
                          : '교재 확인 필요: ${a.checkNote}',
                    ),
                  ],
                  if (a.fromImage) ...[
                    const SizedBox(height: 6),
                    _notice('그림을 읽어서 쓴 답이라 잘못 읽었을 수 있어.'),
                  ],
                  const SizedBox(height: 8),
                  const Text(
                    '공식 정답이 아니라 AI가 쓴 예시 답안이야.',
                    style: TextStyle(
                      color: C.sub,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (!ok)
            Center(
              child: TextButton(
                onPressed: _override,
                child: Text(
                  '표기만 달라, 내 답도 맞아',
                  style: TextStyle(color: fg, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ChunkyButton(
            label: _finishing ? '기록 저장 중…' : (lastOne ? '결과 보기' : '다음'),
            color: ok ? C.green : C.red,
            shade: ok ? C.greenDark : C.redDark,
            onTap: _finishing ? null : _next,
          ),
        ],
      ),
    );
  }

  Widget _answerRow(ExamAnswer a, int i) {
    final item = a.items[_order[i]];
    final good = _marks[i];
    final typed = _fields[i].text.trim();
    final head = item.label == '답' ? item.answer : '${item.label}  ${item.answer}';
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              good ? Icons.check_circle_rounded : Icons.cancel_rounded,
              size: 20,
              color: good ? C.green : C.red,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  head,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.4,
                    fontWeight: FontWeight.w900,
                    color: C.ink,
                  ),
                ),
                if (!good)
                  Text(
                    typed.isEmpty ? '내 답: (안 씀)' : '내 답: $typed',
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                      color: C.sub,
                    ),
                  ),
                if (item.note.isNotEmpty)
                  Text(
                    item.note,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: C.sub,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _notice(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0D6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          height: 1.45,
          fontWeight: FontWeight.w700,
          color: C.orangeDark,
        ),
      ),
    );
  }

  Widget _doneView() {
    final wrongs = <ExamQuestion>[
      for (final it in widget.items)
        if (_results[it.question.id] == false) it.question,
    ];
    final perfect = wrongs.isEmpty;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              children: [
                BuddySays(text: _bubble, mood: _mood, size: 96),
                const SizedBox(height: 20),
                _Pop(
                  child: Text(
                    perfect ? '전부 맞혔어! 🎉' : '기출 한 판 끝!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: C.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _stat(
                        '정답',
                        '$_firstCorrect / $_total',
                        C.greenDark,
                        C.greenSoft,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _stat(
                        '최고 콤보',
                        '$_bestCombo',
                        C.orangeDark,
                        const Color(0xFFFFF0D6),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _stat(
                        '획득',
                        '+$_earnedText XP',
                        C.yellowDark,
                        const Color(0xFFFFF7D6),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  '맞힌 문제는 1일 → 3일 → 7일 → 14일 → 30일 → 60일 간격으로, '
                  '틀린 문제는 내일 다시 나와.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: C.sub,
                    fontSize: 13,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (wrongs.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  const Text(
                    '틀린 문제 다시 보기',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: C.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < wrongs.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _openReview(wrongs, i),
                        child: RoundCard(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              const Icon(Icons.cancel_rounded, color: C.red),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      wrongs[i].label,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        color: C.ink,
                                      ),
                                    ),
                                    Text(
                                      wrongs[i].topic.isEmpty
                                          ? wrongs[i].subject
                                          : '${wrongs[i].subject} · '
                                              '${wrongs[i].topic}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: C.sub,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: C.sub,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 22),
                ChunkyButton(
                  label: '한 판 더',
                  icon: Icons.replay_rounded,
                  onTap: () => startExamShortSession(
                    context,
                    subject: widget.subject,
                    replace: true,
                  ),
                ),
                const SizedBox(height: 10),
                ChunkyButton(
                  label: '홈으로',
                  color: C.blue,
                  shade: C.blueDark,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            if (perfect) const Positioned.fill(child: _Confetti()),
          ],
        ),
      ),
    );
  }

  Widget _stat(String name, String value, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Text(
            name,
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                color: fg,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────── 홈 카드 ─────────────

/// 홈에 놓는 "기출 단답형" 카드. 진행 상황을 스스로 불러온다.
class ExamShortHomeCard extends StatefulWidget {
  const ExamShortHomeCard({super.key});

  @override
  State<ExamShortHomeCard> createState() => _ExamShortHomeCardState();
}

class _ExamShortHomeCardState extends State<ExamShortHomeCard> {
  ExamShortStats? _stats;

  @override
  void initState() {
    super.initState();
    ExamShortStore.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    ExamShortStore.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    var s = const ExamShortStats();
    try {
      s = await ExamShortStore.stats();
    } catch (_) {
      // 문항 파일을 못 읽으면 0개로 보여 준다.
    }
    if (!mounted) return;
    setState(() => _stats = s);
  }

  Future<void> _pickSubject() async {
    var rows = const <ExamShortSubjectStats>[];
    try {
      rows = await ExamShortStore.subjectStats();
    } catch (_) {
      // 아래에서 빈 목록으로 처리한다.
    }
    if (!mounted || rows.isEmpty) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheet).size.height * 0.75,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 18, 8, 12),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: Text(
                  '어느 과목 기출을 풀까?',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: C.ink,
                  ),
                ),
              ),
              for (final r in rows)
                ListTile(
                  leading: Text(
                    ExamBank.emojiOf(r.subject),
                    style: const TextStyle(fontSize: 24),
                  ),
                  title: Text(
                    r.subject,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: C.ink,
                    ),
                  ),
                  subtitle: Text(
                    '단답형 ${r.stats.total}문제 · 복습 ${r.stats.due} · '
                    '안 푼 문제 ${r.stats.fresh}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: C.sub,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: C.sub,
                  ),
                  onTap: () => Navigator.of(sheet).pop(r.subject),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    await startExamShortSession(context, subject: picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    final total = s?.total ?? 0;
    final learned = s?.learned ?? 0;
    final String line;
    if (s == null) {
      line = '불러오는 중…';
    } else if (total == 0) {
      line = '단답형 기출 답안이 아직 없어. answers.json을 넣어 줘.';
    } else {
      line = '복습할 문제 ${s.due}개 · 안 푼 문제 ${s.fresh}개';
    }
    return RoundCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('📝', style: TextStyle(fontSize: 26)),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  '기출 단답형',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: C.ink,
                  ),
                ),
              ),
              Pill(
                text: '맞힘 $learned / $total',
                color: C.greenDark,
                bg: C.greenSoft,
              ),
            ],
          ),
          const SizedBox(height: 10),
          GameBar(
            value: total == 0 ? 0.0 : learned / total,
            color: C.green,
            height: 12,
          ),
          const SizedBox(height: 10),
          Text(
            line,
            style: const TextStyle(
              color: C.sub,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          ChunkyButton(
            label: '기출 한 판 (${ExamShortStore.sessionSize}문제)',
            icon: Icons.edit_rounded,
            color: C.blue,
            shade: C.blueDark,
            onTap: total == 0 ? null : () => startExamShortSession(context),
          ),
          Center(
            child: TextButton(
              onPressed: total == 0 ? null : _pickSubject,
              child: const Text(
                '과목 골라서 풀기',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────── 효과 ─────────────

/// 톡 튀어나오는 등장 효과.
class _Pop extends StatelessWidget {
  const _Pop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.4, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.elasticOut,
      builder: (context, v, c) => Transform.scale(scale: v, child: c),
      child: child,
    );
  }
}

/// 아래에서 올라오는 등장 효과.
class _Rise extends StatelessWidget {
  const _Rise({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 1, end: 0),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, v, c) => FractionalTranslation(
        translation: Offset(0, v),
        child: c,
      ),
      child: child,
    );
  }
}

final _confettiColors = <Color>[
  C.green,
  C.blue,
  C.yellow,
  C.orange,
  C.purple,
  C.red,
];

class _Bit {
  _Bit(math.Random r)
      : x = r.nextDouble(),
        delay = r.nextDouble() * 0.35,
        speed = 1.05 + r.nextDouble() * 0.55,
        drift = (r.nextDouble() - 0.5) * 0.25,
        spin = (r.nextDouble() - 0.5) * 16,
        size = 8 + r.nextDouble() * 8,
        color = _confettiColors[r.nextInt(_confettiColors.length)];

  final double x;
  final double delay;
  final double speed;
  final double drift;
  final double spin;
  final double size;
  final Color color;
}

/// 위에서 떨어지는 색종이. 한 번 떨어지고 끝난다.
class _Confetti extends StatefulWidget {
  const _Confetti({super.key});

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final List<_Bit> _bits;

  @override
  void initState() {
    super.initState();
    final r = math.Random();
    _bits = List<_Bit>.generate(46, (_) => _Bit(r));
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    )..forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(_bits, _c.value),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.bits, this.t);

  final List<_Bit> bits;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final b in bits) {
      final p = (t - b.delay) / (1 - b.delay);
      if (p <= 0) continue;
      final x = (b.x + b.drift * p) * size.width;
      final y = -20 + p * b.speed * (size.height + 60);
      paint.color = b.color;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(b.spin * p);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: b.size,
            height: b.size * 0.6,
          ),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) => oldDelegate.t != t;
}
