import 'package:flutter/material.dart';

import 'buddy.dart';
import 'game_progress.dart';
import 'ui_kit.dart';
import 'voice.dart';

/// 캐릭터 고르기, 목소리 켜고 끄기, 내 기록.
class BuddyPage extends StatefulWidget {
  const BuddyPage({super.key});

  @override
  State<BuddyPage> createState() => _BuddyPageState();
}

class _BuddyPageState extends State<BuddyPage> {
  GameProgress? _g;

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
    final g = await GameProgress.load();
    if (mounted) setState(() => _g = g);
  }

  Future<void> _select(Buddy b, bool unlocked) async {
    if (!unlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${b.name}는 ${b.unlockXp} XP를 모으면 만날 수 있어.')),
      );
      return;
    }
    await BuddyStore.select(b.id);
    Voice.speak('안녕! 나는 ${b.name}야. ${BuddyLines.greet()}', pitch: b.pitch);
  }

  Widget _buddyCard(Buddy b, int xp, String selected) {
    final unlocked = xp >= b.unlockXp;
    final isSelected = selected == b.id;
    return RoundCard(
      padding: const EdgeInsets.all(10),
      border: isSelected ? C.green : C.line,
      color: isSelected ? const Color(0xFFF1FFE3) : Colors.white,
      onTap: () => _select(b, unlocked),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Opacity(
            opacity: unlocked ? 1.0 : 0.3,
            child: BuddyView(buddy: b, size: 76),
          ),
          const SizedBox(height: 4),
          Text(
            b.name,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: C.ink,
            ),
          ),
          Text(
            unlocked ? b.tagline : '🔒 ${b.unlockXp} XP',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: C.sub,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String emoji, String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 24)),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: C.ink,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: C.sub,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = _g;
    final xp = g?.totalXp ?? 0;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ValueListenableBuilder<String>(
          valueListenable: BuddyStore.selected,
          builder: (context, selected, _) {
            final current = BuddyStore.current;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                const Text(
                  '내 캐릭터',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: C.ink,
                  ),
                ),
                const SizedBox(height: 12),
                Center(child: BuddyView(mood: Mood.happy, size: 150)),
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    '${current.name} · ${current.tagline}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: C.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.95,
                  children: [
                    for (final b in buddies) _buddyCard(b, xp, selected),
                  ],
                ),
                const SizedBox(height: 18),
                RoundCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: ValueListenableBuilder<bool>(
                    valueListenable: Voice.enabled,
                    builder: (context, on, _) => Row(
                      children: [
                        const Text('🔊', style: TextStyle(fontSize: 22)),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            '캐릭터 목소리',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: C.ink,
                            ),
                          ),
                        ),
                        Switch(
                          value: on,
                          onChanged: (v) => Voice.setEnabled(v),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  '목소리는 기기·브라우저에 들어 있는 한국어 음성을 써. 한국어 음성이 없으면 소리가 안 날 수 있어.',
                  style: TextStyle(fontSize: 12, color: C.sub, height: 1.4),
                ),
                const SizedBox(height: 18),
                RoundCard(
                  child: Row(
                    children: [
                      _stat('⚡', '총 XP', '$xp'),
                      _stat('🔥', '최고 연속', '${g?.bestStreak ?? 0}일'),
                      _stat('🎯', '완료 세션', '${g?.sessions ?? 0}'),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
