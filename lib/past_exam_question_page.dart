import 'package:flutter/material.dart';

import 'past_exam_data.dart';
import 'past_exam_page.dart';
import 'ui_kit.dart';

Color examTypeColor(String type) {
  if (type == '단답형') return C.greenDark;
  if (type == '논술형') return C.purpleDark;
  return C.blueDark;
}

Color examTypeBg(String type) {
  if (type == '단답형') return C.greenSoft;
  if (type == '논술형') return const Color(0xFFEFE6FF);
  return C.blueSoft;
}

/// 문항 목록. 유형으로 걸러 볼 수 있고, 누르면 문항 보기로 간다.
class ExamQuestionListPage extends StatefulWidget {
  const ExamQuestionListPage({
    super.key,
    required this.title,
    required this.questions,
    required this.bank,
  });

  final String title;
  final List<ExamQuestion> questions;
  final ExamBank bank;

  @override
  State<ExamQuestionListPage> createState() => _ExamQuestionListPageState();
}

class _ExamQuestionListPageState extends State<ExamQuestionListPage> {
  static const _all = '전체';

  String _type = _all;

  int _count(String type) {
    if (type == _all) return widget.questions.length;
    return widget.questions.where((q) => q.type == type).length;
  }

  List<String> get _options {
    final present = <String>[
      for (final t in ExamBank.types)
        if (_count(t) > 0) t,
    ];
    if (present.length < 2) return const <String>[];
    return <String>[_all, ...present];
  }

  List<ExamQuestion> get _filtered {
    if (_type == _all) return widget.questions;
    return <ExamQuestion>[
      for (final q in widget.questions)
        if (q.type == _type) q,
    ];
  }

  void _open(List<ExamQuestion> list, int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamQuestionViewPage(
          questions: list,
          initialIndex: index,
          bank: widget.bank,
        ),
      ),
    );
  }

  Widget _chip(String type) {
    final selected = _type == type;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => _type = type),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? C.blueSoft : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? C.blue : C.line, width: 2),
          ),
          child: Text(
            '$type ${_count(type)}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: selected ? C.blueDark : C.sub,
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(List<ExamQuestion> list, int index) {
    final q = list[index];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: RoundCard(
        padding: const EdgeInsets.all(14),
        onTap: () => _open(list, index),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                Pill(text: q.label),
                Pill(
                  text: q.typeLabel,
                  color: examTypeColor(q.type),
                  bg: examTypeBg(q.type),
                ),
                Pill(text: q.subject, emoji: ExamBank.emojiOf(q.subject)),
                if (widget.bank.answerOf(q.id) != null)
                  const Pill(
                    text: '예시 답안',
                    emoji: '💡',
                    color: C.greenDark,
                    bg: C.greenSoft,
                  ),
              ],
            ),
            if (q.topic.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                q.topic,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: C.ink,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              q.stem,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w600,
                color: C.sub,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final options = _options;
    final list = _filtered;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          if (options.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
              child: Row(
                children: [for (final t in options) _chip(t)],
              ),
            ),
          Expanded(
            child: list.isEmpty
                ? const Center(
                    child: Text(
                      '해당하는 문항이 없어.',
                      style: TextStyle(color: C.sub),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: list.length,
                    itemBuilder: (context, i) => _card(list, i),
                  ),
          ),
        ],
      ),
    );
  }
}

/// 문항을 한 개씩 넘겨 보는 화면.
class ExamQuestionViewPage extends StatefulWidget {
  const ExamQuestionViewPage({
    super.key,
    required this.questions,
    required this.initialIndex,
    required this.bank,
  });

  final List<ExamQuestion> questions;
  final int initialIndex;
  final ExamBank bank;

  @override
  State<ExamQuestionViewPage> createState() => _ExamQuestionViewPageState();
}

class _ExamQuestionViewPageState extends State<ExamQuestionViewPage> {
  late final PageController _pages;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _pages = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int delta) {
    final target = _index + delta;
    if (target < 0 || target >= widget.questions.length) return;
    _pages.animateToPage(
      target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _openPdf(ExamQuestion q) {
    final paper = widget.bank.paper(q.year, q.part);
    if (paper == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamPdfPage(
          title: paper.title,
          asset: paper.pdfAsset,
          paperPage: q.paperPage,
          printedPage: q.printedPage,
          printedPageTotal: paper.printedPageTotal,
        ),
      ),
    );
  }

  void _zoom(ExamQuestion q) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamImageZoomPage(question: q),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.questions.length;
    final q = widget.questions[_index];
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(q.label),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${_index + 1} / $total',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: C.sub,
                ),
              ),
            ),
          ),
        ],
      ),
      body: PageView.builder(
        controller: _pages,
        itemCount: total,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (context, i) {
          final item = widget.questions[i];
          return _QuestionBody(
            key: ValueKey<String>(item.id),
            question: item,
            answer: widget.bank.answerOf(item.id),
            onZoom: () => _zoom(item),
          );
        },
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: C.line, width: 2)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: ChunkyButton(
                    label: '이전',
                    color: Colors.white,
                    shade: C.line,
                    textColor: C.ink,
                    border: C.line,
                    height: 48,
                    fontSize: 15,
                    onTap: _index > 0 ? () => _go(-1) : null,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChunkyButton(
                    label: '원본 PDF',
                    color: C.purple,
                    shade: C.purpleDark,
                    height: 48,
                    fontSize: 15,
                    onTap: () => _openPdf(q),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChunkyButton(
                    label: '다음',
                    height: 48,
                    fontSize: 15,
                    onTap: _index < total - 1 ? () => _go(1) : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuestionBody extends StatefulWidget {
  const _QuestionBody({
    super.key,
    required this.question,
    required this.answer,
    required this.onZoom,
  });

  final ExamQuestion question;

  /// 예시 답안. 아직 없으면 null.
  final ExamAnswer? answer;
  final VoidCallback onZoom;

  @override
  State<_QuestionBody> createState() => _QuestionBodyState();
}

class _QuestionBodyState extends State<_QuestionBody> {
  bool _showText = false;
  bool _showAnswer = false;

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    final answer = widget.answer;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Pill(
                    text: q.typeLabel,
                    color: examTypeColor(q.type),
                    bg: examTypeBg(q.type),
                  ),
                  Pill(text: q.subject, emoji: ExamBank.emojiOf(q.subject)),
                  if (q.needsReview)
                    const Pill(
                      text: '과목 확인 필요',
                      emoji: '🔎',
                      color: C.orangeDark,
                      bg: Color(0xFFFFF1D6),
                    ),
                ],
              ),
              if (q.topic.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  q.topic,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: C.ink,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              GestureDetector(
                onTap: widget.onZoom,
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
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
                            '문항 이미지를 불러오지 못했어.\n아래 "글자로 보기"를 눌러 줘.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: C.sub, height: 1.5),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Row(
                children: [
                  Icon(Icons.zoom_in_rounded, size: 18, color: C.sub),
                  SizedBox(width: 4),
                  Text(
                    '문제를 누르면 크게 볼 수 있어',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: C.sub,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ChunkyButton(
                label: answer == null
                    ? '예시 답안 준비 중'
                    : (_showAnswer ? '예시 답안 접기' : '예시 답안 보기'),
                icon: Icons.lightbulb_rounded,
                height: 48,
                fontSize: 15,
                onTap: answer == null
                    ? null
                    : () => setState(() => _showAnswer = !_showAnswer),
              ),
              if (answer != null && _showAnswer) ...[
                const SizedBox(height: 10),
                _AnswerPanel(answer: answer),
              ],
              const SizedBox(height: 10),
              ChunkyButton(
                label: _showText ? '글자 접기' : '글자로 보기',
                icon: Icons.notes_rounded,
                color: Colors.white,
                shade: C.line,
                textColor: C.ink,
                border: C.line,
                height: 44,
                fontSize: 14,
                onTap: () => setState(() => _showText = !_showText),
              ),
              if (_showText) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: C.soft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        q.textIncomplete
                            ? '그림으로 된 제시문은 글자로 옮겨지지 않았어. 밑줄과 표 선도 빠져 있어.'
                            : '밑줄과 표 선은 글자로 옮겨지지 않았어.',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: C.orangeDark,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        q.text,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.6,
                          color: C.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 예시 답안 상자. 공식 정답이 아니라는 안내를 항상 맨 위에 보여 준다.
class _AnswerPanel extends StatelessWidget {
  const _AnswerPanel({required this.answer});

  final ExamAnswer answer;

  Widget _notice(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('⚠️ ', style: TextStyle(fontSize: 12)),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                height: 1.45,
                fontWeight: FontWeight.w800,
                color: C.orangeDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF4FFE9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: C.green, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '공식 정답이 아니야. AI가 쓴 예시 답안이라 틀릴 수 있어.',
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              fontWeight: FontWeight.w800,
              color: C.sub,
            ),
          ),
          if (answer.check)
            _notice(
              answer.checkNote.isEmpty
                  ? '교재로 확인이 필요한 답이야.'
                  : '교재 확인 필요: ${answer.checkNote}',
            ),
          if (answer.fromImage) _notice('그림을 읽어서 쓴 답이라 잘못 읽었을 수 있어.'),
          for (final item in answer.items) ...[
            const SizedBox(height: 14),
            Text(
              item.label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: C.greenDark,
              ),
            ),
            const SizedBox(height: 2),
            SelectableText(
              item.answer,
              style: const TextStyle(
                fontSize: 18,
                height: 1.35,
                fontWeight: FontWeight.w900,
                color: C.ink,
              ),
            ),
            if (item.note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  item.note,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: C.sub,
                  ),
                ),
              ),
          ],
          if (answer.explain.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              '풀이',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: C.sub,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              answer.explain,
              style: const TextStyle(
                fontSize: 14,
                height: 1.6,
                color: C.ink,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 문항 이미지를 크게 보는 화면(두 손가락으로 확대, 끌어서 이동).
class ExamImageZoomPage extends StatelessWidget {
  const ExamImageZoomPage({super.key, required this.question});

  final ExamQuestion question;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.soft,
      appBar: AppBar(title: Text(question.label)),
      body: LayoutBuilder(
        builder: (context, box) {
          return InteractiveViewer(
            constrained: false,
            minScale: 0.5,
            maxScale: 5,
            boundaryMargin: const EdgeInsets.all(80),
            child: Container(
              color: Colors.white,
              width: box.maxWidth,
              child: Image.asset(
                question.image,
                width: box.maxWidth,
                fit: BoxFit.fitWidth,
                filterQuality: FilterQuality.medium,
              ),
            ),
          );
        },
      ),
    );
  }
}
