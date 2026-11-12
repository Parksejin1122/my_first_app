import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import 'buddy.dart';
import 'ui_kit.dart';

/// 기출문제: 연도를 고르고 전공 A / 전공 B / 교육학 PDF를 연다.
class PastExamPage extends StatelessWidget {
  const PastExamPage({super.key});

  static const years = [
    2026, 2025, 2024, 2023, 2022, 2021, 2020, 2019, 2018, 2017, 2016,
  ];

  void _open(BuildContext context, int year, String label, String file) {
    Navigator.of(context).pop();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamPdfPage(
          title: '$year학년도 $label',
          asset: 'assets/exams/$file',
        ),
      ),
    );
  }

  void _pick(BuildContext context, int year) {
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
                onTap: () => _open(
                    sheet, year, '전공 A', '${year}_중등1차_전문상담_전공A.pdf'),
              ),
              const SizedBox(height: 10),
              ChunkyButton(
                label: '전공 B',
                onTap: () => _open(
                    sheet, year, '전공 B', '${year}_중등1차_전문상담_전공B.pdf'),
              ),
              const SizedBox(height: 10),
              ChunkyButton(
                label: '교육학',
                color: C.purple,
                shade: C.purpleDark,
                onTap: () =>
                    _open(sheet, year, '교육학', '${year}_중등1차_교육학.pdf'),
              ),
            ],
          ),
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
              '기출문제',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: C.ink,
              ),
            ),
            const SizedBox(height: 12),
            const BuddySays(
              text: '기출은 풀고 끝이 아니야. 발문 조건에 밑줄 치는 연습부터!',
              size: 64,
            ),
            const SizedBox(height: 16),
            for (final y in years)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: RoundCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  onTap: () => _pick(context, y),
                  child: Row(
                    children: [
                      const Text('📝', style: TextStyle(fontSize: 24)),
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
          ],
        ),
      ),
    );
  }
}

class ExamPdfPage extends StatefulWidget {
  const ExamPdfPage({super.key, required this.title, required this.asset});

  final String title;
  final String asset;

  @override
  State<ExamPdfPage> createState() => _ExamPdfPageState();
}

class _ExamPdfPageState extends State<ExamPdfPage> {
  bool _failed = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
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
              onDocumentLoadFailed: (details) {
                if (mounted) setState(() => _failed = true);
              },
            ),
    );
  }
}
