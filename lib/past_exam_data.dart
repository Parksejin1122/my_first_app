import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

int _int(Object? v) => v is num ? v.toInt() : 0;
String _str(Object? v) => v is String ? v : '';

List<String> _strList(Object? v) {
  if (v is! List) return const <String>[];
  return <String>[
    for (final e in v)
      if (e is String) e,
  ];
}

/// 시험지 한 부(예: 2026학년도 전공 A).
class ExamPaper {
  const ExamPaper({
    required this.year,
    required this.part,
    required this.questionCount,
    required this.pageCount,
    required this.printedPageTotal,
    required this.pdfAsset,
  });

  factory ExamPaper.fromJson(Map<String, dynamic> j) {
    return ExamPaper(
      year: _int(j['year']),
      part: _str(j['part']),
      questionCount: _int(j['questionCount']),
      pageCount: _int(j['pageCount']),
      printedPageTotal: _int(j['printedPageTotal']),
      pdfAsset: _str(j['pdfAsset']),
    );
  }

  final int year;
  final String part;
  final int questionCount;

  /// 표지를 뺀 문제 쪽 수.
  final int pageCount;

  /// 문제지 아래에 인쇄된 전체 면수(표지 포함).
  final int printedPageTotal;
  final String pdfAsset;

  String get title => '$year학년도 전공 $part';
}

/// 기출 문항 하나.
class ExamQuestion {
  const ExamQuestion({
    required this.id,
    required this.year,
    required this.part,
    required this.no,
    required this.points,
    required this.type,
    required this.subject,
    required this.topic,
    required this.stem,
    required this.text,
    required this.image,
    required this.imageW,
    required this.imageH,
    required this.needsReview,
    required this.textIncomplete,
    required this.paperPage,
    required this.printedPage,
  });

  factory ExamQuestion.fromJson(Map<String, dynamic> j) {
    return ExamQuestion(
      id: _str(j['id']),
      year: _int(j['year']),
      part: _str(j['part']),
      no: _int(j['no']),
      points: _int(j['points']),
      type: _str(j['type']),
      subject: _str(j['subject']),
      topic: _str(j['topic']),
      stem: _str(j['stem']),
      text: _str(j['text']),
      image: _str(j['image']),
      imageW: _int(j['imageW']),
      imageH: _int(j['imageH']),
      needsReview: j['needsReview'] == true,
      textIncomplete: j['textIncomplete'] == true,
      paperPage: _int(j['paperPage']),
      printedPage: _int(j['printedPage']),
    );
  }

  final String id;
  final int year;
  final String part;
  final int no;
  final int points;

  /// 단답형 / 서술형 / 논술형
  final String type;
  final String subject;
  final String topic;

  /// 발문(한 줄로 이은 것).
  final String stem;

  /// PDF에서 뽑은 문제 글자. 밑줄·표·그림은 빠져 있다.
  final String text;

  /// 원본 모양 그대로 잘라 낸 문항 이미지.
  final String image;
  final int imageW;
  final int imageH;
  final bool needsReview;
  final bool textIncomplete;

  /// 표지를 뺀 쪽 순서(1부터).
  final int paperPage;

  /// 문제지에 인쇄된 면 번호.
  final int printedPage;

  String get label => '$year 전공 $part $no번';
  String get typeLabel => '$type · $points점';
  double get aspect =>
      (imageW <= 0 || imageH <= 0) ? 1.0 : imageW / imageH;
}

/// 예시 답안의 한 칸(㉠, ㉡ 등).
class ExamAnswerItem {
  const ExamAnswerItem({
    required this.label,
    required this.answer,
    required this.accept,
    required this.note,
  });

  factory ExamAnswerItem.fromJson(Map<String, dynamic> j) {
    return ExamAnswerItem(
      label: _str(j['label']),
      answer: _str(j['answer']),
      accept: _strList(j['accept']),
      note: _str(j['note']),
    );
  }

  /// ㉠, [A] 같은 칸 이름.
  final String label;

  /// 화면에 보여 줄 답.
  final String answer;

  /// 자동 채점에서 정답으로 인정할 표현들.
  final List<String> accept;
  final String note;
}

/// 문항 하나의 예시 답안. 공식 정답이 아니다.
class ExamAnswer {
  const ExamAnswer({
    required this.items,
    required this.explain,
    required this.check,
    required this.checkNote,
    required this.fromImage,
    required this.anyOrder,
  });

  factory ExamAnswer.fromJson(Map<String, dynamic> j) {
    final raw = j['items'];
    final items = <ExamAnswerItem>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map<String, dynamic>) {
          items.add(ExamAnswerItem.fromJson(e));
        }
      }
    }
    return ExamAnswer(
      items: items,
      explain: _str(j['explain']),
      check: j['check'] == true,
      checkNote: _str(j['checkNote']),
      fromImage: j['fromImage'] == true,
      anyOrder: j['anyOrder'] == true,
    );
  }

  final List<ExamAnswerItem> items;
  final String explain;

  /// 교재로 확인이 필요한 답.
  final bool check;
  final String checkNote;

  /// 그림을 읽어서 쓴 답.
  final bool fromImage;

  /// 답을 쓰는 순서가 상관없는 문항.
  final bool anyOrder;
}

/// 기출 문항 전체.
class ExamBank {
  ExamBank._(this.papers, this.questions, this.answers);

  static const jsonAsset = 'assets/exam_questions/questions.json';
  static const answersAsset = 'assets/exam_questions/answers.json';

  static const subjects = <String>[
    '심리학개론',
    '성격심리',
    '학습심리',
    '상담이론과 실제',
    '가족상담',
    '특수아상담',
    '이상심리학',
    '심리검사',
    '진로상담',
    '집단상담',
    '아동심리학',
    '청소년 심리학',
    '상담실습',
  ];

  static const subjectEmoji = <String, String>{
    '심리학개론': '🧠',
    '성격심리': '👤',
    '학습심리': '📖',
    '상담이론과 실제': '💬',
    '가족상담': '👨‍👩‍👧‍👦',
    '특수아상담': '🧩',
    '이상심리학': '🩺',
    '심리검사': '📊',
    '진로상담': '🧭',
    '집단상담': '👥',
    '아동심리학': '👶',
    '청소년 심리학': '🧑‍🎓',
    '상담실습': '📝',
  };

  static const types = <String>['단답형', '서술형', '논술형'];

  static String emojiOf(String subject) => subjectEmoji[subject] ?? '📘';

  static Future<ExamBank>? _cache;

  static Future<ExamBank> load() => _cache ??= _read();

  /// 불러오기에 실패했을 때 다시 읽게 한다.
  static void reset() => _cache = null;

  static Future<ExamBank> _read() async {
    final raw = await rootBundle.loadString(jsonAsset);
    final root = jsonDecode(raw) as Map<String, dynamic>;
    final papers = <ExamPaper>[
      for (final p in root['papers'] as List<dynamic>)
        ExamPaper.fromJson(p as Map<String, dynamic>),
    ];
    final questions = <ExamQuestion>[
      for (final q in root['questions'] as List<dynamic>)
        ExamQuestion.fromJson(q as Map<String, dynamic>),
    ];
    final answers = <String, ExamAnswer>{};
    try {
      final rawAnswers = await rootBundle.loadString(answersAsset);
      final answerRoot = jsonDecode(rawAnswers);
      if (answerRoot is Map<String, dynamic>) {
        final map = answerRoot['answers'];
        if (map is Map<String, dynamic>) {
          for (final entry in map.entries) {
            final value = entry.value;
            if (value is Map<String, dynamic>) {
              answers[entry.key] = ExamAnswer.fromJson(value);
            }
          }
        }
      }
    } catch (_) {
      // 답안 파일이 없거나 깨져 있어도 문항은 볼 수 있게 한다.
    }
    return ExamBank._(papers, questions, answers);
  }

  final List<ExamPaper> papers;
  final List<ExamQuestion> questions;

  /// 문항 id -> 예시 답안.
  final Map<String, ExamAnswer> answers;

  /// 예시 답안이 없으면 null.
  ExamAnswer? answerOf(String id) => answers[id];

  /// 최신 연도부터.
  List<int> get years {
    final list = <int>{for (final q in questions) q.year}.toList();
    list.sort((a, b) => b.compareTo(a));
    return list;
  }

  ExamPaper? paper(int year, String part) {
    for (final p in papers) {
      if (p.year == year && p.part == part) return p;
    }
    return null;
  }

  List<ExamQuestion> ofPaper(int year, String part) {
    final list = <ExamQuestion>[
      for (final q in questions)
        if (q.year == year && q.part == part) q,
    ];
    list.sort((a, b) => a.no.compareTo(b.no));
    return list;
  }

  List<ExamQuestion> ofSubject(String subject) {
    return _newestFirst(<ExamQuestion>[
      for (final q in questions)
        if (q.subject == subject) q,
    ]);
  }

  List<ExamQuestion> ofType(String type, {int? points}) {
    return _newestFirst(<ExamQuestion>[
      for (final q in questions)
        if (q.type == type && (points == null || q.points == points)) q,
    ]);
  }

  static List<ExamQuestion> _newestFirst(List<ExamQuestion> list) {
    list.sort((a, b) {
      if (a.year != b.year) return b.year.compareTo(a.year);
      final p = a.part.compareTo(b.part);
      if (p != 0) return p;
      return a.no.compareTo(b.no);
    });
    return list;
  }
}
