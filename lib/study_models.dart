import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'game_progress.dart';

class SubjectInfo {
  const SubjectInfo(this.name, this.emoji);

  final String name;
  final String emoji;
}

/// 과목 목록. concepts JSON의 subject 값과 글자가 정확히 같아야 한다.
const subjects = <SubjectInfo>[
  SubjectInfo('교육학', '🎓'),
  SubjectInfo('심리학개론', '🧠'),
  SubjectInfo('성격심리', '👤'),
  SubjectInfo('학습심리', '📖'),
  SubjectInfo('상담이론과 실제', '💬'),
  SubjectInfo('가족상담', '👨‍👩‍👧‍👦'),
  SubjectInfo('특수아상담', '🧩'),
  SubjectInfo('이상심리학', '🩺'),
  SubjectInfo('심리검사', '📊'),
  SubjectInfo('진로상담', '🧭'),
  SubjectInfo('집단상담', '👥'),
  SubjectInfo('아동심리학', '👶'),
  SubjectInfo('청소년 심리학', '🧑‍🎓'),
  SubjectInfo('상담실습', '📝'),
];

String subjectEmoji(String name) {
  for (final s in subjects) {
    if (s.name == name) return s.emoji;
  }
  return '📘';
}

List<String> _strList(Object? v) =>
    v is List ? v.map((e) => '$e').toList() : <String>[];

int _int(Object? v) => v is int ? v : (v is num ? v.toInt() : 0);

// ───────────── 채점 도우미 ─────────────

String normAnswer(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[\s.,·~\-()\[\]/→]'), '');

/// "제한(한계화)" → 제한한계화, 제한, 한계화.  "선별|선발" → 선별, 선발.
List<String> answerVariants(String answer) {
  final out = <String>{};
  for (final piece in answer.split('|')) {
    final p = piece.trim();
    if (p.isEmpty) continue;
    out.add(normAnswer(p));
    final m = RegExp(r'^(.*?)\((.*?)\)(.*)$').firstMatch(p);
    if (m != null) {
      out.add(normAnswer('${m.group(1) ?? ''}${m.group(3) ?? ''}'));
      out.add(normAnswer(m.group(2) ?? ''));
    }
  }
  out.remove('');
  return out.toList();
}

bool sameAnswer(String input, String answer, [List<String> accept = const []]) {
  final a = normAnswer(input);
  if (a.isEmpty) return false;
  for (final cand in [answer, ...accept]) {
    if (answerVariants(cand).contains(a)) return true;
  }
  return false;
}

/// 한글 초성만 남긴다(힌트용).
String chosung(String s) {
  const cho = [
    'ㄱ', 'ㄲ', 'ㄴ', 'ㄷ', 'ㄸ', 'ㄹ', 'ㅁ', 'ㅂ', 'ㅃ', 'ㅅ',
    'ㅆ', 'ㅇ', 'ㅈ', 'ㅉ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ',
  ];
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0xAC00 && r <= 0xD7A3) {
      b.write(cho[(r - 0xAC00) ~/ 588]);
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

// ───────────── 문제·개념 ─────────────

class Question {
  Question({
    required this.id,
    required this.type,
    required this.prompt,
    required this.passage,
    required this.explanation,
    required this.correction,
    required this.answer,
    required this.truth,
    required this.parts,
    required this.answers,
    required this.keyPoints,
    required this.items,
    required this.accept,
    required this.options,
    required this.pairs,
  });

  final String id;
  final String type;
  final String prompt;
  final String passage;
  final String explanation;
  final String correction;
  final String answer;
  final bool truth;
  final List<String> parts;
  final List<String> answers;
  final List<String> keyPoints;
  final List<String> items;
  final List<String> accept;
  final List<List<String>> options;
  final List<List<String>> pairs;

  static const types = {
    'blank_choice',
    'blank_input',
    'name_recall',
    'definition_recall',
    'components',
    'distinguish',
    'ox',
    'order',
    'match',
    'case_apply',
  };

  /// 형식이 맞지 않는 문제는 null을 돌려주고 건너뛴다(앱이 멈추지 않게).
  static Question? parse(Map<String, dynamic> j, String fallbackId) {
    final type = '${j['type'] ?? ''}';
    if (!types.contains(type)) return null;
    final rawOptions = j['options'];
    final rawPairs = j['pairs'];
    final rawAnswer = j['answer'];
    final q = Question(
      id: '${j['id'] ?? fallbackId}',
      type: type,
      prompt: '${j['prompt'] ?? j['statement'] ?? ''}',
      passage: '${j['passage'] ?? j['case'] ?? ''}',
      explanation: '${j['explanation'] ?? ''}',
      correction: '${j['correction'] ?? ''}',
      answer: rawAnswer is bool ? '' : '${rawAnswer ?? ''}',
      truth: rawAnswer == true,
      parts: _strList(j['parts']),
      answers: _strList(j['answers']),
      keyPoints: _strList(j['keyPoints']),
      items: _strList(j['items']),
      accept: _strList(j['accept']),
      options: [
        if (rawOptions is List)
          for (final o in rawOptions) _strList(o),
      ],
      pairs: [
        if (rawPairs is List)
          for (final o in rawPairs)
            if (o is List && o.length >= 2) ['${o[0]}', '${o[1]}'],
      ],
    );
    return q.valid ? q : null;
  }

  bool get valid {
    if (type == 'blank_choice') {
      return answers.isNotEmpty &&
          parts.length == answers.length + 1 &&
          options.length == answers.length;
    }
    if (type == 'blank_input') {
      return answers.isNotEmpty && parts.length == answers.length + 1;
    }
    if (type == 'name_recall') return prompt.isNotEmpty && answer.isNotEmpty;
    if (type == 'definition_recall' || type == 'distinguish') {
      return prompt.isNotEmpty && keyPoints.isNotEmpty;
    }
    if (type == 'components') return prompt.isNotEmpty && answers.isNotEmpty;
    if (type == 'ox') return prompt.isNotEmpty;
    if (type == 'order') return items.length >= 2;
    if (type == 'match') return pairs.length >= 2;
    if (type == 'case_apply') {
      return prompt.isNotEmpty && (answer.isNotEmpty || keyPoints.isNotEmpty);
    }
    return false;
  }

  /// 직접 문장으로 쓰고 채점 요소를 스스로 체크하는 유형.
  bool get selfGraded =>
      type == 'definition_recall' ||
      type == 'distinguish' ||
      type == 'case_apply';

  /// 서술형의 채점 요소. 요소 하나를 1점으로 본다.
  List<String> get checklist => [
        if (type == 'case_apply' && answer.isNotEmpty) '명칭: $answer',
        ...keyPoints,
      ];

  String get label {
    const names = {
      'blank_choice': '빈칸 고르기',
      'blank_input': '빈칸 쓰기',
      'name_recall': '용어 쓰기',
      'definition_recall': '개념 서술',
      'components': '모두 쓰기',
      'distinguish': '차이 서술',
      'ox': 'OX',
      'order': '순서 맞추기',
      'match': '짝 맞추기',
      'case_apply': '사례 적용',
    };
    return names[type] ?? '문제';
  }

  /// 화면 맨 위에 크게 보여 줄 지시문.
  String get instruction {
    if (type == 'ox') return '맞으면 O, 틀리면 X!';
    if (prompt.isNotEmpty) return prompt;
    if (type == 'blank_choice') return '알맞은 말을 골라 빈칸을 채워 봐';
    if (type == 'blank_input') return '빈칸에 들어갈 말을 직접 써 봐';
    if (type == 'order') return '순서대로 눌러 봐';
    if (type == 'match') return '짝을 맞춰 봐';
    return '';
  }

  /// 해설 패널과 음성에 쓰는 정답 문장.
  String get answerText {
    if (type == 'blank_choice' || type == 'blank_input') {
      final b = StringBuffer();
      for (var i = 0; i < parts.length; i++) {
        b.write(parts[i]);
        if (i < answers.length) b.write('[${answers[i].split('|').first}]');
      }
      return b.toString();
    }
    if (type == 'name_recall') return answer.split('|').first;
    if (type == 'components') {
      return answers.map((a) => a.split('|').first).join(', ');
    }
    if (type == 'ox') {
      if (truth) return 'O (맞는 설명)';
      return correction.isEmpty ? 'X (틀린 설명)' : 'X → $correction';
    }
    if (type == 'order') return items.join(' → ');
    if (type == 'match') {
      return pairs.map((p) => '${p[0]} = ${p[1]}').join('\n');
    }
    return checklist.map((k) => '• $k').join('\n');
  }
}

class Concept {
  Concept({
    required this.id,
    required this.subject,
    required this.unit,
    required this.title,
    required this.explanation,
    required this.questions,
  });

  final String id;
  final String subject;
  final String unit;
  final String title;
  final String explanation;
  final List<Question> questions;

  static Concept? parse(Map<String, dynamic> j) {
    final id = '${j['id'] ?? ''}';
    if (id.isEmpty) return null;
    final qs = <Question>[];
    final raw = j['questions'];
    if (raw is List) {
      for (var i = 0; i < raw.length; i++) {
        final e = raw[i];
        if (e is Map) {
          final q = Question.parse(Map<String, dynamic>.from(e), '${id}_q$i');
          if (q != null) qs.add(q);
        }
      }
    }
    return Concept(
      id: id,
      subject: '${j['subject'] ?? ''}',
      unit: '${j['unit'] ?? ''}',
      title: '${j['title'] ?? ''}',
      explanation: '${j['explanation'] ?? ''}',
      questions: qs,
    );
  }
}

// ───────────── 복습 기록 ─────────────

/// 맞힐수록 복습 간격이 늘어난다(1 → 3 → 7 → 14 → 30 → 60일).
const reviewDays = [1, 3, 7, 14, 30, 60];

class ConceptProgress {
  ConceptProgress({this.box = 0, this.due = '', this.cursor = 0, this.seen = 0});

  int box;
  String due;
  int cursor;
  int seen;

  Map<String, dynamic> toJson() =>
      {'box': box, 'due': due, 'cursor': cursor, 'seen': seen};
}

class ProgressStore {
  static const _key = 'concept_progress_v2';
  static const _oldKey = 'concept_review_dates_v1';

  static Future<Map<String, ConceptProgress>> load() async {
    final out = <String, ConceptProgress>{};
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw != null) {
        final j = jsonDecode(raw);
        if (j is Map) {
          j.forEach((k, v) {
            if (v is Map) {
              out['$k'] = ConceptProgress(
                box: _int(v['box']),
                due: '${v['due'] ?? ''}',
                cursor: _int(v['cursor']),
                seen: _int(v['seen']),
              );
            }
          });
        }
        return out;
      }
      // 예전 버전의 복습일 기록이 있으면 1단계로 옮겨 온다.
      final old = p.getString(_oldKey);
      if (old != null) {
        final j = jsonDecode(old);
        if (j is Map) {
          j.forEach((k, v) {
            if (v is String && v.length >= 10) {
              out['$k'] = ConceptProgress(
                box: 1,
                due: v.substring(0, 10),
                seen: 1,
              );
            }
          });
        }
      }
    } catch (_) {}
    return out;
  }

  static Future<void> save(Map<String, ConceptProgress> m) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
        _key,
        jsonEncode(m.map((k, v) => MapEntry(k, v.toJson()))),
      );
    } catch (_) {}
  }

  /// 세션 결과 반영. [correct]는 개념별로 한 번도 안 틀렸는지, [asked]는 푼 문제 수.
  static Future<void> apply(
    Map<String, bool> correct,
    Map<String, int> asked,
  ) async {
    final m = await load();
    final t = DateTime.now();
    correct.forEach((id, ok) {
      final c = m.putIfAbsent(id, () => ConceptProgress());
      c.seen += 1;
      c.cursor += asked[id] ?? 1;
      c.box = ok ? math.min(c.box + 1, reviewDays.length) : 1;
      final d = reviewDays[c.box - 1];
      c.due = dayKey(DateTime(t.year, t.month, t.day + d));
    });
    await save(m);
  }
}

// ───────────── 세션 만들기 ─────────────

class SessionFilter {
  const SessionFilter({this.subject, this.unit, this.conceptIds});

  final String? subject;
  final String? unit;
  final List<String>? conceptIds;

  bool match(Concept c) {
    final ids = conceptIds;
    return (subject == null || c.subject == subject) &&
        (unit == null || c.unit == unit) &&
        (ids == null || ids.contains(c.id));
  }
}

class SessionItem {
  SessionItem(this.concept, this.question, {this.isNew = false, this.retry = false});

  final Concept concept;
  final Question question;
  final bool isNew;
  final bool retry;
}

class StudyStats {
  const StudyStats({
    required this.total,
    required this.due,
    required this.fresh,
    required this.questions,
  });

  final int total;
  final int due;
  final int fresh;
  final int questions;
}

class UnitInfo {
  UnitInfo(this.subject, this.unit);

  final String subject;
  final String unit;
  int total = 0;
  int learned = 0;
  int due = 0;
}

class StudyRepo {
  /// 여기에 적힌 파일을 차례로 읽어 합친다. 없는 파일은 건너뛴다.
  static const files = [
    'assets/concepts/concepts.json',
    'assets/concepts/starter_pack.json',
  ];

  static List<Concept>? _cache;

  static Future<List<Concept>> concepts() async {
    final cached = _cache;
    if (cached != null) return cached;
    final out = <Concept>[];
    final seen = <String>{};
    for (final f in files) {
      try {
        final data = jsonDecode(await rootBundle.loadString(f));
        if (data is! List) continue;
        for (final e in data) {
          if (e is! Map) continue;
          final c = Concept.parse(Map<String, dynamic>.from(e));
          if (c == null || !seen.add(c.id)) continue;
          out.add(c);
        }
      } catch (_) {}
    }
    _cache = out;
    return out;
  }

  static Future<StudyStats> stats([
    SessionFilter f = const SessionFilter(),
  ]) async {
    final all = await concepts();
    final prog = await ProgressStore.load();
    final today = dayKey(DateTime.now());
    var total = 0;
    var due = 0;
    var fresh = 0;
    var questions = 0;
    for (final c in all) {
      if (c.questions.isEmpty || !f.match(c)) continue;
      total++;
      questions += c.questions.length;
      final p = prog[c.id];
      if (p == null || p.box == 0) {
        fresh++;
      } else if (p.due.compareTo(today) <= 0) {
        due++;
      }
    }
    return StudyStats(total: total, due: due, fresh: fresh, questions: questions);
  }

  static Future<List<UnitInfo>> units([String? subject]) async {
    final all = await concepts();
    final prog = await ProgressStore.load();
    final today = dayKey(DateTime.now());
    final map = <String, UnitInfo>{};
    for (final c in all) {
      if (c.questions.isEmpty) continue;
      if (subject != null && c.subject != subject) continue;
      final u = map.putIfAbsent(
        '${c.subject}|${c.unit}',
        () => UnitInfo(c.subject, c.unit),
      );
      u.total++;
      final p = prog[c.id];
      if (p != null && p.box > 0) {
        u.learned++;
        if (p.due.compareTo(today) <= 0) u.due++;
      }
    }
    return map.values.toList();
  }

  /// 복습할 개념 → 새 개념 → 이미 배운 개념 순으로 골라, 문제를 번갈아 섞는다.
  static Future<List<SessionItem>> buildSession(
    SessionFilter f, {
    int size = 7,
    int maxConcepts = 5,
  }) async {
    final all = await concepts();
    final prog = await ProgressStore.load();
    final today = dayKey(DateTime.now());
    final due = <Concept>[];
    final fresh = <Concept>[];
    final rest = <Concept>[];
    for (final c in all) {
      if (c.questions.isEmpty || !f.match(c)) continue;
      final p = prog[c.id];
      if (p == null || p.box == 0) {
        fresh.add(c);
      } else if (p.due.compareTo(today) <= 0) {
        due.add(c);
      } else {
        rest.add(c);
      }
    }
    int byDue(Concept a, Concept b) =>
        (prog[a.id]?.due ?? '').compareTo(prog[b.id]?.due ?? '');
    due.sort(byDue);
    rest.sort(byDue);
    final chosen = [...due, ...fresh, ...rest].take(maxConcepts).toList();
    final items = <SessionItem>[];
    var round = 0;
    while (items.length < size) {
      var added = false;
      for (final c in chosen) {
        if (items.length >= size) break;
        if (round >= c.questions.length) continue;
        final start = prog[c.id]?.cursor ?? 0;
        final q = c.questions[(start + round) % c.questions.length];
        items.add(SessionItem(c, q, isNew: fresh.contains(c)));
        added = true;
      }
      if (!added) break;
      round++;
    }
    return items;
  }
}
