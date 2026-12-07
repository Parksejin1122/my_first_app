import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import 'buddy.dart';
import 'past_exam_data.dart';
import 'past_exam_question_page.dart';
import 'ui_kit.dart';

class _TypeEntry {
  const _TypeEntry(this.type, this.points, this.emoji, this.desc);

  final String type;
  final int points;
  final String emoji;
  final String desc;
}

const _typeEntries = <_TypeEntry>[
  _TypeEntry('단답형', 2, '✏️', '용어·명칭을 쓰는 문항'),
  _TypeEntry('서술형', 4, '📝', '작성 방법에 따라 서술하는 문항'),
  _TypeEntry('서술형', 5, '🧾', '2016~2019학년도 전공 B'),
  _TypeEntry('논술형', 10, '📜', '2016~2019학년도 전공 B 마지막 문항'),
];

/// 기출문제: 문항을 연도별·과목별·유형별로 보거나 원본 PDF를 연다.
class PastExamPage extends StatefulWidget {
  const PastExamPage({super.key});

  static const years = [
    2026, 2025, 2024, 2023, 2022, 2021, 2020, 2019, 2018, 2017, 2016,
  ];

  @override
  State<PastExamPage> createState() => _PastExamPageState();
}

class _PastExamPageState extends State<PastExamPage> {
  static const _modes = ['연도별', '과목별', '유형별', '원본 PDF'];
  static const _modeEmojis = ['📅', '📚', '✍️', '📄'];

  int _mode = 0;
  late Future<ExamBank> _bank;

  @override
  void initState() {
    super.initState();
    _bank = ExamBank.load();
  }

  void _retry() {
    ExamBank.reset();
    setState(() {
      _bank = ExamBank.load();
    });
  }

  void _openList(String title, List<ExamQuestion> list, ExamBank bank) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamQuestionListPage(
          title: title,
          questions: list,
          bank: bank,
        ),
      ),
    );
  }

  void _openPdf(BuildContext sheet, int year, String label, String file) {
    Navigator.of(sheet).pop();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamPdfPage(
          title: '$year학년도 $label',
          asset: 'assets/exams/$file',
        ),
      ),
    );
  }

  void _pickPdf(int year) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$year학년도 기출',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: C.ink,
                ),
              ),
              const SizedBox(height: 16),
              ChunkyButton(
                label: '전공 A',
                color: C.blue,
                shade: C.blueDark,
                onTap: () => _openPdf(
                    sheet, year, '전공 A', '${year}_중등1차_전문상담_전공A.pdf'),
              ),
              const SizedBox(height: 10),
              ChunkyButton(
                label: '전공 B',
                onTap: () => _openPdf(
                    sheet, year, '전공 B', '${year}_중등1차_전문상담_전공B.pdf'),
              ),
              const SizedBox(height: 10),
              ChunkyButton(
                label: '교육학',
                color: C.purple,
                shade: C.purpleDark,
                onTap: () =>
                    _openPdf(sheet, year, '교육학', '${year}_중등1차_교육학.pdf'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeBar() {
    return Row(
      children: [
        for (var i = 0; i < _modes.length; i++)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _mode = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: _mode == i ? C.blueSoft : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _mode == i ? C.blue : C.line,
                    width: 2,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_modeEmojis[i], style: const TextStyle(fontSize: 20)),
                    const SizedBox(height: 2),
                    Text(
                      _modes[i],
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: _mode == i ? C.blueDark : C.sub,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _yearSection(ExamBank bank) {
    final widgets = <Widget>[];
    for (final y in bank.years) {
      final a = bank.ofPaper(y, 'A');
      final b = bank.ofPaper(y, 'B');
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: RoundCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('📝', style: TextStyle(fontSize: 22)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '$y학년도',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: C.ink,
                        ),
                      ),
                    ),
                    Text(
                      '${a.length + b.length}문항',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: C.sub,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ChunkyButton(
                        label: '전공 A · ${a.length}문항',
                        color: C.blue,
                        shade: C.blueDark,
                        height: 44,
                        fontSize: 14,
                        onTap: a.isEmpty
                            ? null
                            : () => _openList('$y학년도 전공 A', a, bank),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ChunkyButton(
                        label: '전공 B · ${b.length}문항',
                        height: 44,
                        fontSize: 14,
                        onTap: b.isEmpty
                            ? null
                            : () => _openList('$y학년도 전공 B', b, bank),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }
    return widgets;
  }

  List<Widget> _subjectSection(ExamBank bank) {
    final lists = <String, List<ExamQuestion>>{
      for (final s in ExamBank.subjects) s: bank.ofSubject(s),
    };
    final names = ExamBank.subjects.toList()
      ..sort((a, b) => lists[b]!.length.compareTo(lists[a]!.length));
    var maxCount = 1;
    for (final s in names) {
      if (lists[s]!.length > maxCount) maxCount = lists[s]!.length;
    }
    final widgets = <Widget>[];
    for (final s in names) {
      final list = lists[s]!;
      if (list.isEmpty) continue;
      final parts = <String>[];
      for (final t in ExamBank.types) {
        final n = list.where((q) => q.type == t).length;
        if (n > 0) parts.add('$t $n');
      }
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: RoundCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            onTap: () => _openList(s, list, bank),
            child: Row(
              children: [
                Text(ExamBank.emojiOf(s), style: const TextStyle(fontSize: 24)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: C.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        parts.join(' · '),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: C.sub,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GameBar(
                        value: list.length / maxCount,
                        color: C.blue,
                        height: 8,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${list.length}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: C.blueDark,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: C.sub),
              ],
            ),
          ),
        ),
      );
    }
    return widgets;
  }

  List<Widget> _typeSection(ExamBank bank) {
    final widgets = <Widget>[];
    for (final e in _typeEntries) {
      final list = bank.ofType(e.type, points: e.points);
      if (list.isEmpty) continue;
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: RoundCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            onTap: () =>
                _openList('${e.type} · ${e.points}점', list, bank),
            child: Row(
              children: [
                Text(e.emoji, style: const TextStyle(fontSize: 24)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${e.type} · ${e.points}점',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: C.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        e.desc,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: C.sub,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${list.length}문항',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: examTypeColor(e.type),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: C.sub),
              ],
            ),
          ),
        ),
      );
    }
    return widgets;
  }

  List<Widget> _bankSection(ExamBank bank) {
    final List<Widget> body;
    if (_mode == 1) {
      body = _subjectSection(bank);
    } else if (_mode == 2) {
      body = _typeSection(bank);
    } else {
      body = _yearSection(bank);
    }
    return [
      Align(
        alignment: Alignment.centerLeft,
        child: Pill(
          emoji: '🗂️',
          text: '전공 기출 ${bank.questions.length}문항',
        ),
      ),
      const SizedBox(height: 12),
      ...body,
    ];
  }

  List<Widget> _pdfSection() {
    return [
      for (final y in PastExamPage.years)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: RoundCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            onTap: () => _pickPdf(y),
            child: Row(
              children: [
                const Text('📄', style: TextStyle(fontSize: 24)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '$y학년도',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: C.ink,
                    ),
                  ),
                ),
                const Text(
                  '전공 A · B · 교육학',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: C.sub,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: C.sub),
              ],
            ),
          ),
        ),
    ];
  }

  Widget _errorCard() {
    return RoundCard(
      child: Column(
        children: [
          const Text(
            '문항 데이터를 불러오지 못했어.\n'
            'assets/exam_questions 폴더와 pubspec.yaml 등록을 확인해 줘.',
            textAlign: TextAlign.center,
            style: TextStyle(color: C.sub, height: 1.5),
          ),
          const SizedBox(height: 12),
          ChunkyButton(label: '다시 불러오기', onTap: _retry),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: FutureBuilder<ExamBank>(
          future: _bank,
          builder: (context, snap) {
            final bank = snap.data;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                const Text(
                  '기출문제',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: C.ink,
                  ),
                ),
                const SizedBox(height: 12),
                const BuddySays(
                  text: '문항을 하나씩 넘겨 보면서 발문 조건에 밑줄 치는 연습부터!',
                  size: 64,
                ),
                const SizedBox(height: 16),
                _modeBar(),
                const SizedBox(height: 16),
                if (_mode == 3)
                  ..._pdfSection()
                else if (bank != null)
                  ..._bankSection(bank)
                else if (snap.hasError)
                  _errorCard()
                else
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 원본 PDF 보기. paperPage를 주면 그 문항이 있는 쪽으로 이동한다.
class ExamPdfPage extends StatefulWidget {
  const ExamPdfPage({
    super.key,
    required this.title,
    required this.asset,
    this.paperPage = 0,
    this.printedPage = 0,
    this.printedPageTotal = 0,
  });

  final String title;
  final String asset;

  /// 표지를 뺀 쪽 순서(1부터). 0이면 이동하지 않는다.
  final int paperPage;

  /// 문제지에 인쇄된 면 번호(표지가 1면).
  final int printedPage;

  /// 문제지에 인쇄된 전체 면수.
  final int printedPageTotal;

  @override
  State<ExamPdfPage> createState() => _ExamPdfPageState();
}

class _ExamPdfPageState extends State<ExamPdfPage> {
  final PdfViewerController _controller = PdfViewerController();
  bool _failed = false;
  int _target = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onLoaded(PdfDocumentLoadedDetails details) {
    if (widget.paperPage <= 0) return;
    final count = details.document.pages.count;
    // PDF에 표지가 들어 있으면 인쇄된 면 번호가 곧 PDF 쪽 번호다.
    var target = widget.paperPage;
    if (widget.printedPage > 0 &&
        widget.printedPageTotal > 0 &&
        count >= widget.printedPageTotal) {
      target = widget.printedPage;
    }
    if (target > count) target = count;
    if (target < 1 || !mounted) return;
    setState(() => _target = target);
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _controller.jumpToPage(target);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (_target > 0)
            TextButton.icon(
              onPressed: () => _controller.jumpToPage(_target),
              icon: const Icon(Icons.find_in_page_rounded, size: 20),
              label: Text('$_target쪽'),
            ),
        ],
      ),
      body: _failed
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'PDF를 열 수 없어.\n${widget.asset} 파일이 있는지 확인해 줘.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: C.sub, height: 1.5),
                ),
              ),
            )
          : SfPdfViewer.asset(
              widget.asset,
              controller: _controller,
              onDocumentLoaded: _onLoaded,
              onDocumentLoadFailed: (details) {
                if (mounted) setState(() => _failed = true);
              },
            ),
    );
  }
}
