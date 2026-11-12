import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'study_models.dart';
import 'ui_kit.dart';

/// 문제 화면이 세션에 알려 주는 현재 답 상태.
class QAnswer {
  const QAnswer({this.ready = false, this.correct, this.mine = ''});

  /// 확인 버튼을 눌러도 되는지.
  final bool ready;

  /// 자동 채점 결과. 서술형은 null(스스로 채점).
  final bool? correct;

  /// 내가 쓴 답(표시용).
  final String mine;
}

typedef OnAnswer = void Function(QAnswer answer);

InputDecoration fieldDeco(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: C.sub, fontWeight: FontWeight.w500),
      filled: true,
      fillColor: C.soft,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: C.line, width: 2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: C.blue, width: 2),
      ),
    );

/// 문장 사이에 빈칸 위젯을 끼워 넣는다.
Widget sentence(List<String> parts, Widget Function(int index) blank) {
  return Text.rich(
    TextSpan(
      style: const TextStyle(
        fontSize: 19,
        height: 2.0,
        fontWeight: FontWeight.w600,
        color: C.ink,
      ),
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          TextSpan(text: parts[i]),
          if (i < parts.length - 1)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: blank(i),
            ),
        ],
      ],
    ),
  );
}

Widget blankChip({
  required String? text,
  required String placeholder,
  bool active = false,
  VoidCallback? onTap,
}) {
  final shown = text ?? '';
  final filled = shown.isNotEmpty;
  return GestureDetector(
    onTap: onTap,
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      constraints: const BoxConstraints(minWidth: 66),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: filled ? Colors.white : (active ? C.blueSoft : C.soft),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: active || filled ? C.blue : C.line, width: 2),
      ),
      child: Text(
        filled ? shown : placeholder,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 17,
          height: 1.4,
          fontWeight: FontWeight.w800,
          color: filled ? C.blueDark : C.sub,
        ),
      ),
    ),
  );
}

/// 유형에 맞는 문제 화면을 고른다.
class QuestionView extends StatelessWidget {
  const QuestionView({
    super.key,
    required this.q,
    required this.onAnswer,
    this.easy = false,
  });

  final Question q;
  final OnAnswer onAnswer;

  /// true면 용어 쓰기를 글자 타일 조립으로 낸다(처음 배우는 개념).
  final bool easy;

  @override
  Widget build(BuildContext context) {
    if (q.type == 'blank_choice') return _BlankChoice(q: q, onAnswer: onAnswer);
    if (q.type == 'blank_input') return _BlankInput(q: q, onAnswer: onAnswer);
    if (q.type == 'name_recall') {
      return _NameRecall(q: q, onAnswer: onAnswer, easy: easy);
    }
    if (q.type == 'components') return _Components(q: q, onAnswer: onAnswer);
    if (q.type == 'ox') return _Ox(q: q, onAnswer: onAnswer);
    if (q.type == 'order') return _Order(q: q, onAnswer: onAnswer);
    if (q.type == 'match') return _Match(q: q, onAnswer: onAnswer);
    return _Essay(q: q, onAnswer: onAnswer);
  }
}

// ───────────── 빈칸 고르기 ─────────────

class _BlankChoice extends StatefulWidget {
  const _BlankChoice({required this.q, required this.onAnswer});

  final Question q;
  final OnAnswer onAnswer;

  @override
  State<_BlankChoice> createState() => _BlankChoiceState();
}

class _BlankChoiceState extends State<_BlankChoice> {
  late final List<String?> _picked;
  late final List<List<String>> _opts;
  int _active = 0;

  @override
  void initState() {
    super.initState();
    final q = widget.q;
    _picked = List<String?>.filled(q.answers.length, null);
    _opts = [
      for (var i = 0; i < q.answers.length; i++) _mix(q.options[i], q.answers[i]),
    ];
  }

  static List<String> _mix(List<String> options, String answer) {
    final l = List<String>.of(options);
    if (!l.contains(answer)) l.add(answer);
    l.shuffle();
    return l;
  }

  void _emit() {
    final q = widget.q;
    final ready = !_picked.contains(null);
    var ok = ready;
    for (var i = 0; ok && i < q.answers.length; i++) {
      ok = _picked[i] == q.answers[i];
    }
    widget.onAnswer(QAnswer(
      ready: ready,
      correct: ok,
      mine: _picked.map((e) => e ?? '?').join(', '),
    ));
  }

  void _pick(String option) {
    setState(() {
      _picked[_active] = option;
      final next = _picked.indexOf(null);
      _active = next < 0 ? _picked.length : next;
    });
    _emit();
  }

  void _clear(int i) {
    setState(() {
      _picked[i] = null;
      _active = i;
    });
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.q;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        sentence(
          q.parts,
          (i) => blankChip(
            text: _picked[i],
            placeholder: '${i + 1}',
            active: i == _active,
            onTap: () => _clear(i),
          ),
        ),
        const SizedBox(height: 22),
        if (_active < _picked.length)
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final o in _opts[_active])
                OptionTile(text: o, dense: true, onTap: () => _pick(o)),
            ],
          )
        else
          const Text(
            '빈칸을 누르면 다시 고를 수 있어.',
            style: TextStyle(color: C.sub, fontSize: 13),
          ),
      ],
    );
  }
}

// ───────────── 빈칸 직접 쓰기 ─────────────

class _BlankInput extends StatefulWidget {
  const _BlankInput({required this.q, required this.onAnswer});

  final Question q;
  final OnAnswer onAnswer;

  @override
  State<_BlankInput> createState() => _BlankInputState();
}

class _BlankInputState extends State<_BlankInput> {
  late final List<TextEditingController> _c;

  @override
  void initState() {
    super.initState();
    _c = List.generate(widget.q.answers.length, (_) => TextEditingController());
  }

  @override
  void dispose() {
    for (final c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  void _changed() {
    final q = widget.q;
    var ready = true;
    var ok = true;
    for (var i = 0; i < _c.length; i++) {
      final t = _c[i].text.trim();
      if (t.isEmpty) ready = false;
      if (!sameAnswer(t, q.answers[i])) ok = false;
    }
    setState(() {});
    widget.onAnswer(QAnswer(
      ready: ready,
      correct: ok,
      mine: _c.map((c) => c.text.trim()).join(', '),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.q;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        sentence(
          q.parts,
          (i) => blankChip(text: _c[i].text.trim(), placeholder: '${i + 1}'),
        ),
        const SizedBox(height: 18),
        for (var i = 0; i < _c.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextField(
              controller: _c[i],
              onChanged: (_) => _changed(),
              textInputAction: i < _c.length - 1
                  ? TextInputAction.next
                  : TextInputAction.done,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              decoration: fieldDeco('빈칸 ${i + 1}'),
            ),
          ),
      ],
    );
  }
}

// ───────────── 용어 쓰기 (글자 타일 / 직접 입력) ─────────────

class _NameRecall extends StatefulWidget {
  const _NameRecall({
    required this.q,
    required this.onAnswer,
    required this.easy,
  });

  final Question q;
  final OnAnswer onAnswer;
  final bool easy;

  @override
  State<_NameRecall> createState() => _NameRecallState();
}

class _NameRecallState extends State<_NameRecall> {
  final TextEditingController _ctrl = TextEditingController();
  final List<int> _order = [];
  late final String _target;
  late final List<String> _pool;
  bool _tiles = false;
  bool _hint = false;

  @override
  void initState() {
    super.initState();
    _target = widget.q.answer
        .split('|')
        .first
        .replaceAll(RegExp(r'\(.*?\)'), '')
        .replaceAll(RegExp(r'[\s~]'), '');
    final chars = _target.runes.map((r) => String.fromCharCode(r)).toList();
    final extra = '성인적화형기동정상리'.split('')..shuffle();
    _pool = [...chars, ...extra.where((e) => !chars.contains(e)).take(3)]
      ..shuffle(math.Random());
    _tiles = widget.easy && chars.length >= 2 && chars.length <= 8;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _emitTiles() {
    final s = _order.map((i) => _pool[i]).join();
    widget.onAnswer(
      QAnswer(ready: _order.isNotEmpty, correct: s == _target, mine: s),
    );
  }

  void _emitText() {
    final t = _ctrl.text.trim();
    widget.onAnswer(QAnswer(
      ready: t.isNotEmpty,
      correct: sameAnswer(t, widget.q.answer, widget.q.accept),
      mine: t,
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (!_tiles) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _ctrl,
            onChanged: (_) => _emitText(),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            decoration: fieldDeco('용어를 정확히 써 봐'),
          ),
          TextButton.icon(
            onPressed: () => setState(() => _hint = !_hint),
            icon: const Icon(Icons.lightbulb_outline, size: 18),
            label: Text(_hint ? '초성: ${chosung(_target)}' : '초성 힌트 보기'),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 66),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: C.line, width: 2)),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final i in _order)
                OptionTile(
                  text: _pool[i],
                  dense: true,
                  state: TileState.selected,
                  onTap: () {
                    setState(() => _order.remove(i));
                    _emitTiles();
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 10,
          children: [
            for (var i = 0; i < _pool.length; i++)
              OptionTile(
                text: _pool[i],
                dense: true,
                state: _order.contains(i) ? TileState.disabled : TileState.normal,
                onTap: () {
                  setState(() => _order.add(i));
                  _emitTiles();
                },
              ),
          ],
        ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: () {
            setState(() => _tiles = false);
            widget.onAnswer(const QAnswer());
          },
          child: const Text('타일 없이 직접 쓸래'),
        ),
      ],
    );
  }
}

// ───────────── 모두 쓰기 ─────────────

class _Components extends StatefulWidget {
  const _Components({required this.q, required this.onAnswer});

  final Question q;
  final OnAnswer onAnswer;

  @override
  State<_Components> createState() => _ComponentsState();
}

class _ComponentsState extends State<_Components> {
  late final List<TextEditingController> _c;

  @override
  void initState() {
    super.initState();
    _c = List.generate(widget.q.answers.length, (_) => TextEditingController());
  }

  @override
  void dispose() {
    for (final c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  void _changed() {
    final remaining = List<String>.of(widget.q.answers);
    final mine = <String>[];
    var matched = 0;
    for (final c in _c) {
      final t = c.text.trim();
      if (t.isEmpty) continue;
      mine.add(t);
      final idx = remaining.indexWhere((a) => sameAnswer(t, a));
      if (idx >= 0) {
        remaining.removeAt(idx);
        matched++;
      }
    }
    widget.onAnswer(QAnswer(
      ready: mine.isNotEmpty,
      correct: matched == widget.q.answers.length,
      mine: mine.join(', '),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_c.length}개를 모두 써야 정답이야. 순서는 상관없어.',
          style: const TextStyle(color: C.sub, fontSize: 13),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < _c.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextField(
              controller: _c[i],
              onChanged: (_) => _changed(),
              textInputAction: i < _c.length - 1
                  ? TextInputAction.next
                  : TextInputAction.done,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              decoration: fieldDeco('${i + 1}번째'),
            ),
          ),
      ],
    );
  }
}

// ───────────── OX ─────────────

class _Ox extends StatefulWidget {
  const _Ox({required this.q, required this.onAnswer});

  final Question q;
  final OnAnswer onAnswer;

  @override
  State<_Ox> createState() => _OxState();
}

class _OxState extends State<_Ox> {
  bool? _pick;

  void _set(bool v) {
    setState(() => _pick = v);
    widget.onAnswer(
      QAnswer(ready: true, correct: v == widget.q.truth, mine: v ? 'O' : 'X'),
    );
  }

  Widget _button(bool v) {
    final selected = _pick == v;
    final color = v ? C.blue : C.red;
    return GestureDetector(
      onTap: () => _set(v),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 118,
        margin: const EdgeInsets.only(bottom: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.14) : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: selected ? color : C.line, width: selected ? 3 : 2),
          boxShadow: [
            BoxShadow(color: selected ? color : C.line, offset: const Offset(0, 4)),
          ],
        ),
        child: Text(
          v ? 'O' : 'X',
          style: TextStyle(fontSize: 56, fontWeight: FontWeight.w900, color: color),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RoundCard(
          color: C.soft,
          child: Text(
            widget.q.prompt,
            style: const TextStyle(
              fontSize: 19,
              height: 1.55,
              fontWeight: FontWeight.w700,
              color: C.ink,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: _button(true)),
            const SizedBox(width: 14),
            Expanded(child: _button(false)),
          ],
        ),
      ],
    );
  }
}

// ───────────── 순서 맞추기 ─────────────

class _Order extends StatefulWidget {
  const _Order({required this.q, required this.onAnswer});

  final Question q;
  final OnAnswer onAnswer;

  @override
  State<_Order> createState() => _OrderState();
}

class _OrderState extends State<_Order> {
  late final List<int> _pool;
  final List<int> _seq = [];

  @override
  void initState() {
    super.initState();
    final n = widget.q.items.length;
    final l = List<int>.generate(n, (i) => i);
    for (var tries = 0; tries < 6; tries++) {
      l.shuffle();
      var same = true;
      for (var i = 0; i < n; i++) {
        if (l[i] != i) same = false;
      }
      if (!same) break;
    }
    _pool = l;
  }

  void _emit() {
    final items = widget.q.items;
    final ready = _seq.length == items.length;
    var ok = ready;
    for (var i = 0; ok && i < _seq.length; i++) {
      ok = _seq[i] == i;
    }
    widget.onAnswer(QAnswer(
      ready: ready,
      correct: ok,
      mine: _seq.map((i) => items[i]).join(' → '),
    ));
  }

  Widget _placed(int k) {
    final items = widget.q.items;
    return GestureDetector(
      onTap: () {
        setState(() => _seq.removeAt(k));
        _emit();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: C.blueSoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: C.blue, width: 2),
        ),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: C.blue, shape: BoxShape.circle),
              child: Text(
                '${k + 1}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                items[_seq[k]],
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: C.blueDark,
                ),
              ),
            ),
            const Icon(Icons.close_rounded, size: 18, color: C.blueDark),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.q.items;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var k = 0; k < _seq.length; k++) _placed(k),
        if (_seq.length < items.length)
          Container(
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: C.soft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.line, width: 2),
            ),
            child: Text(
              '${_seq.length + 1}번째를 골라 봐',
              style: const TextStyle(color: C.sub, fontWeight: FontWeight.w700),
            ),
          ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 10,
          children: [
            for (final i in _pool)
              if (!_seq.contains(i))
                OptionTile(
                  text: items[i],
                  dense: true,
                  onTap: () {
                    setState(() => _seq.add(i));
                    _emit();
                  },
                ),
          ],
        ),
      ],
    );
  }
}

// ───────────── 짝 맞추기 ─────────────

class _Match extends StatefulWidget {
  const _Match({required this.q, required this.onAnswer});

  final Question q;
  final OnAnswer onAnswer;

  @override
  State<_Match> createState() => _MatchState();
}

class _MatchState extends State<_Match> {
  late final List<int> _left;
  late final List<int> _right;
  final Set<int> _done = {};
  int? _sel;
  int? _badL;
  int? _badR;
  int _miss = 0;

  @override
  void initState() {
    super.initState();
    final n = widget.q.pairs.length;
    _left = List<int>.generate(n, (i) => i)..shuffle();
    _right = List<int>.generate(n, (i) => i)..shuffle();
  }

  void _tapLeft(int i) {
    if (_done.contains(i)) return;
    setState(() => _sel = i);
  }

  void _tapRight(int j) {
    final s = _sel;
    if (s == null || _done.contains(j)) return;
    if (s == j) {
      setState(() {
        _done.add(j);
        _sel = null;
      });
      if (_done.length == widget.q.pairs.length) {
        widget.onAnswer(QAnswer(
          ready: true,
          correct: _miss == 0,
          mine: _miss == 0 ? '한 번에 모두 연결' : '잘못 연결 $_miss번',
        ));
      }
      return;
    }
    setState(() {
      _miss++;
      _badL = s;
      _badR = j;
      _sel = null;
    });
    Future<void>.delayed(const Duration(milliseconds: 550), () {
      if (!mounted) return;
      setState(() {
        _badL = null;
        _badR = null;
      });
    });
  }

  TileState _leftState(int i) {
    if (_done.contains(i)) return TileState.correct;
    if (_badL == i) return TileState.wrong;
    if (_sel == i) return TileState.selected;
    return TileState.normal;
  }

  TileState _rightState(int j) {
    if (_done.contains(j)) return TileState.correct;
    if (_badR == j) return TileState.wrong;
    return TileState.normal;
  }

  @override
  Widget build(BuildContext context) {
    final pairs = widget.q.pairs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '왼쪽을 먼저 누르고, 맞는 설명을 눌러 봐.',
          style: TextStyle(color: C.sub, fontSize: 13),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final i in _left)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: OptionTile(
                        text: pairs[i][0],
                        state: _leftState(i),
                        fontSize: 15,
                        onTap: () => _tapLeft(i),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final j in _right)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: OptionTile(
                        text: pairs[j][1],
                        state: _rightState(j),
                        fontSize: 14,
                        onTap: () => _tapRight(j),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ───────────── 서술형 (개념 서술 / 차이 서술 / 사례 적용) ─────────────

class _Essay extends StatefulWidget {
  const _Essay({required this.q, required this.onAnswer});

  final Question q;
  final OnAnswer onAnswer;

  @override
  State<_Essay> createState() => _EssayState();
}

class _EssayState extends State<_Essay> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.q.checklist.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _ctrl,
          minLines: 4,
          maxLines: 8,
          onChanged: (_) {
            final t = _ctrl.text.trim();
            widget.onAnswer(QAnswer(ready: t.isNotEmpty, mine: t));
          },
          style: const TextStyle(fontSize: 16, height: 1.5),
          decoration: fieldDeco('시험 답안처럼 문장으로 써 봐'),
        ),
        const SizedBox(height: 8),
        Text(
          '채점 요소 $n개 · 다 쓰고 나서 모범 답안과 비교해.',
          style: const TextStyle(color: C.sub, fontSize: 13),
        ),
      ],
    );
  }
}
