import 'package:flutter/material.dart';

import 'buddy.dart';
import 'game_progress.dart';
import 'study_models.dart';
import 'study_session_page.dart';
import 'ui_kit.dart';
import 'voice.dart';

/// 과목 → 단원·개념 → 개념 상세. 어느 단계에서든 바로 학습을 시작할 수 있다.
class StudySubjectPage extends StatefulWidget {
  const StudySubjectPage({super.key});

  @override
  State<StudySubjectPage> createState() => _StudySubjectPageState();
}

class _StudySubjectPageState extends State<StudySubjectPage> {
  List<Concept> _all = const [];
  Map<String, ConceptProgress> _prog = const {};

  @override
  void initState() {
    super.initState();
    GameProgress.changes.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    GameProgress.changes.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final all = await StudyRepo.concepts();
    final prog = await ProgressStore.load();
    if (!mounted) return;
    setState(() {
      _all = all;
      _prog = prog;
    });
  }

  Widget _card(SubjectInfo s) {
    final list = _all
        .where((c) => c.subject == s.name && c.questions.isNotEmpty)
        .toList();
    final learned = list.where((c) => (_prog[c.id]?.box ?? 0) > 0).length;
    final empty = list.isEmpty;
    return Opacity(
      opacity: empty ? 0.45 : 1.0,
      child: RoundCard(
        padding: const EdgeInsets.all(12),
        onTap: empty
            ? null
            : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SubjectDetailPage(subject: s),
                  ),
                ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(s.emoji, style: const TextStyle(fontSize: 28)),
            Text(
              s.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: C.ink,
              ),
            ),
            Text(
              empty ? '준비 중' : '$learned / ${list.length} 개념',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: C.sub,
              ),
            ),
            GameBar(
              value: empty ? 0.0 : learned / list.length,
              height: 10,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            const Text(
              '과목별 학습',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: C.ink,
              ),
            ),
            const SizedBox(height: 12),
            const BuddySays(
              text: '약한 과목부터 골라 볼까? 과목을 누르면 단원이 나와.',
              size: 64,
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.05,
              children: [for (final s in subjects) _card(s)],
            ),
          ],
        ),
      ),
    );
  }
}

class SubjectDetailPage extends StatefulWidget {
  const SubjectDetailPage({super.key, required this.subject});

  final SubjectInfo subject;

  @override
  State<SubjectDetailPage> createState() => _SubjectDetailPageState();
}

class _SubjectDetailPageState extends State<SubjectDetailPage> {
  List<Concept> _list = const [];
  Map<String, ConceptProgress> _prog = const {};

  @override
  void initState() {
    super.initState();
    GameProgress.changes.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    GameProgress.changes.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final all = await StudyRepo.concepts();
    final prog = await ProgressStore.load();
    if (!mounted) return;
    setState(() {
      _list = all
          .where((c) =>
              c.subject == widget.subject.name && c.questions.isNotEmpty)
          .toList();
      _prog = prog;
    });
  }

  Widget _level(int box) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < reviewDays.length; i++)
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(left: 3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < box ? C.green : C.line,
            ),
          ),
      ],
    );
  }

  Widget _conceptCard(Concept c) {
    final p = _prog[c.id];
    final box = p?.box ?? 0;
    final sub = box == 0
        ? '새 개념 · 문제 ${c.questions.length}개'
        : '문제 ${c.questions.length}개 · 다음 복습 ${p?.due ?? ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: RoundCard(
        padding: const EdgeInsets.all(14),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ConceptDetailPage(concept: c),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: C.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sub,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: C.sub,
                    ),
                  ),
                ],
              ),
            ),
            _level(box),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, color: C.sub),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.subject;
    final units = <String>[];
    for (final c in _list) {
      if (!units.contains(c.unit)) units.add(c.unit);
    }
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text('${s.emoji} ${s.name}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          ChunkyButton(
            label: '이 과목 학습 시작',
            icon: Icons.play_arrow_rounded,
            onTap: _list.isEmpty
                ? null
                : () => startSession(
                      context,
                      filter: SessionFilter(subject: s.name),
                    ),
          ),
          const SizedBox(height: 18),
          for (final u in units) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    u,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: C.ink,
                    ),
                  ),
                ),
                ChunkyButton(
                  label: '단원 학습',
                  expand: false,
                  height: 36,
                  fontSize: 13,
                  color: C.blue,
                  shade: C.blueDark,
                  onTap: () => startSession(
                    context,
                    filter: SessionFilter(subject: s.name, unit: u),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final c in _list)
              if (c.unit == u) _conceptCard(c),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class ConceptDetailPage extends StatelessWidget {
  const ConceptDetailPage({super.key, required this.concept});

  final Concept concept;

  @override
  Widget build(BuildContext context) {
    final c = concept;
    final counts = <String, int>{};
    for (final q in c.questions) {
      counts[q.label] = (counts[q.label] ?? 0) + 1;
    }
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(c.unit)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const BuddySays(
            text: '소리 내서 읽고, 안 보고 써 보는 게 제일 잘 외워져.',
            size: 64,
          ),
          const SizedBox(height: 16),
          RoundCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.title,
                  style: const TextStyle(
                    fontSize: 21,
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
          const SizedBox(height: 16),
          const Text(
            '이 개념의 문제',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: C.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in counts.entries)
                Pill(
                  text: '${e.key} ${e.value}',
                  color: C.blueDark,
                  bg: C.blueSoft,
                ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: ChunkyButton(
            label: '이 개념만 학습하기',
            icon: Icons.play_arrow_rounded,
            onTap: () => startSession(
              context,
              filter: SessionFilter(conceptIds: [c.id]),
            ),
          ),
        ),
      ),
    );
  }
}
