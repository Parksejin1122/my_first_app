import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ui_kit.dart';
import 'voice.dart';

enum Mood { idle, happy, sad, think, talk }

class Buddy {
  const Buddy({
    required this.id,
    required this.name,
    required this.emoji,
    required this.tagline,
    required this.unlockXp,
    required this.pitch,
  });

  final String id;
  final String name;
  final String emoji;
  final String tagline;
  final int unlockXp;
  final double pitch;

  /// 그림을 바꾸려면 assets/characters/{id}_{표정}.png 를 같은 이름으로 덮어쓴다.
  String asset(Mood mood) => 'assets/characters/${id}_${mood.name}.png';
}

const buddies = <Buddy>[
  Buddy(id: 'momo', name: '모모', emoji: '🐰', tagline: '다정한 응원 담당', unlockXp: 0, pitch: 1.3),
  Buddy(id: 'buri', name: '부엉쌤', emoji: '🦉', tagline: '답안 쓰는 법을 알려 줘', unlockXp: 0, pitch: 0.9),
  Buddy(id: 'coco', name: '코코', emoji: '🐱', tagline: '콤보를 좋아하는 장난꾸러기', unlockXp: 150, pitch: 1.5),
  Buddy(id: 'gomi', name: '고미', emoji: '🐻', tagline: '느긋하지만 꾸준해', unlockXp: 400, pitch: 0.8),
];

class BuddyStore {
  static const _key = 'selected_buddy_v1';
  static final ValueNotifier<String> selected = ValueNotifier<String>('momo');

  static Buddy get current => buddies.firstWhere(
        (b) => b.id == selected.value,
        orElse: () => buddies.first,
      );

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      selected.value = p.getString(_key) ?? 'momo';
    } catch (_) {}
  }

  static Future<void> select(String id) async {
    selected.value = id;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, id);
    } catch (_) {}
  }
}

/// 캐릭터 대사.
class BuddyLines {
  static final math.Random _r = math.Random();

  static String _pick(List<String> l) => l[_r.nextInt(l.length)];

  static String _mine(Map<String, List<String>> m) =>
      _pick(m[BuddyStore.selected.value] ?? m['momo']!);

  static const Map<String, List<String>> _greet = {
    'momo': [
      '오늘도 와 줘서 기뻐! 딱 한 판만 해 볼까?',
      '천천히 해도 괜찮아. 같이 쓰면서 외우자!',
      '어제보다 한 개만 더 외우면 충분해.',
    ],
    'buri': [
      '발문 조건에 밑줄부터. 오늘도 답안 쓰는 연습을 하자.',
      '기출은 같은 이론을 다른 각도로 다시 묻는단다.',
      '용어는 교재 표기 그대로. 오늘도 정확하게 가 보자.',
    ],
    'coco': [
      '왔구나! 오늘은 몇 콤보까지 갈 거야?',
      '한 판 하자, 한 판! 금방 끝나.',
      '콤보 터뜨릴 준비 됐어?',
    ],
    'gomi': [
      '느려도 매일 하면 이겨.',
      '오늘 것만 하면 돼. 같이 가자.',
      '꾸준함이 제일 센 무기야.',
    ],
  };

  static const Map<String, List<String>> _correct = {
    'momo': ['정답! 진짜 잘 썼어.', '우와, 정확해!', '이 느낌 그대로 가자!'],
    'buri': ['정확해. 채점 요소를 다 담았구나.', '좋아, 용어가 정확하다.', '바로 그거야. 그대로 답안에 쓰면 돼.'],
    'coco': ['나이스! 콤보 이어 가자!', '오예, 정답!', '빠르다 빨라!'],
    'gomi': ['좋아, 한 걸음 더 왔어.', '차곡차곡 쌓이고 있어.', '그렇지, 잘하고 있어.'],
  };

  static const Map<String, List<String>> _wrong = {
    'momo': ['괜찮아, 틀려야 기억에 남아.', '아쉽다! 해설 같이 보자.', '조금만 더 하면 돼. 다시 나올 거야!'],
    'buri': ['핵심어가 빠졌어. 해설을 확인하자.', '여기서 틀려 봐야 시험장에서 안 틀려.', '용어를 한 번 더 정확히 보자.'],
    'coco': ['앗, 콤보 끊겼다! 다시 쌓자.', '괜찮아, 복수전이 남았어.', '이건 꼭 다시 맞히자!'],
    'gomi': ['괜찮아, 다시 보면 돼.', '천천히 한 번 더.', '틀린 건 조금 뒤에 또 만나자.'],
  };

  static const List<String> _tips = [
    '4점 문항은 "개념 한 문장 + 사례 한 문장"이 기본이야.',
    '"~를 제외하고" 같은 조건을 놓치면 점수가 없어. 발문에 밑줄!',
    '단계 이론은 번호와 명칭을 같이 써야 안전해.',
    '진단기준은 기간과 빈도 숫자까지 외우자.',
    '차이점은 "A는 ~인 반면 B는 ~" 문형으로 쓰면 깔끔해.',
    '기출된 개념은 그 이론의 나머지 개념까지 묶어서 보자.',
    '눈으로 보는 것보다 안 보고 써 보는 게 훨씬 오래 남아.',
  ];

  static String greet() => _mine(_greet);
  static String correct() => _mine(_correct);
  static String wrong() => _mine(_wrong);
  static String tip() => _pick(_tips);

  static String tipFor(String type) {
    switch (type) {
      case 'blank_choice':
      case 'blank_input':
        return '핵심어는 글자 하나까지 정확하게!';
      case 'name_recall':
        return '용어는 교재 표기 그대로 쓰는 게 안전해.';
      case 'components':
        return '요구한 개수를 다 채웠는지 세어 봐.';
      case 'definition_recall':
        return '정의는 한 문장으로, 핵심어를 빼먹지 마.';
      case 'distinguish':
        return '"A는 ~인 반면 B는 ~" 문형으로 써 봐.';
      case 'case_apply':
        return '개념 한 문장 + 지문 근거 한 문장! 둘 다 써야 해.';
      case 'ox':
        return '틀렸다면 어디가 틀렸는지도 떠올려 봐.';
      case 'order':
        return '단계는 번호랑 이름을 같이 외우면 안 헷갈려.';
      case 'match':
        return '비슷한 개념끼리 구분하는 게 포인트야.';
    }
    return tip();
  }
}

/// 캐릭터 그림. 위아래로 살짝 움직인다.
class BuddyView extends StatefulWidget {
  const BuddyView({super.key, this.mood = Mood.idle, this.size = 96, this.buddy});

  final Mood mood;
  final double size;
  final Buddy? buddy;

  @override
  State<BuddyView> createState() => _BuddyViewState();
}

class _BuddyViewState extends State<BuddyView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return ValueListenableBuilder<String>(
      valueListenable: BuddyStore.selected,
      builder: (context, _, __) {
        final b = widget.buddy ?? BuddyStore.current;
        final image = Image.asset(
          b.asset(widget.mood),
          key: ValueKey('${b.id}_${widget.mood.name}'),
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stack) => SizedBox(
            width: size,
            height: size,
            child: Center(
              child: Text(b.emoji, style: TextStyle(fontSize: size * 0.6)),
            ),
          ),
        );
        return AnimatedBuilder(
          animation: _c,
          builder: (context, child) {
            final t = Curves.easeInOut.transform(_c.value);
            final amp = widget.mood == Mood.happy ? 10.0 : 4.0;
            return Transform.translate(
              offset: Offset(0, -amp * t),
              child: child,
            );
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: image,
          ),
        );
      },
    );
  }
}

class SpeechBubble extends StatelessWidget {
  const SpeechBubble({super.key, required this.text, this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bubble = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.line, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (onTap != null) ...[
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Icons.volume_up_rounded, color: C.blue, size: 19),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 15,
                height: 1.4,
                fontWeight: FontWeight.w700,
                color: C.ink,
              ),
            ),
          ),
        ],
      ),
    );
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          bubble,
          Positioned(
            left: -6,
            top: 16,
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: 12,
                height: 12,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    left: BorderSide(color: C.line, width: 2),
                    bottom: BorderSide(color: C.line, width: 2),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 캐릭터 + 말풍선. 말풍선을 누르면 캐릭터 목소리로 읽어 준다.
class BuddySays extends StatelessWidget {
  const BuddySays({
    super.key,
    required this.text,
    this.mood = Mood.talk,
    this.size = 72,
    this.onBuddyTap,
  });

  final String text;
  final Mood mood;
  final double size;
  final VoidCallback? onBuddyTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: onBuddyTap,
          child: BuddyView(mood: mood, size: size),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: SpeechBubble(
            text: text,
            onTap: () => Voice.speak(
              text,
              pitch: BuddyStore.current.pitch,
              force: true,
            ),
          ),
        ),
      ],
    );
  }
}
