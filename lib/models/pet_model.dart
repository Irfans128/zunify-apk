import 'package:flutter/material.dart';

/// 4 adorable vector/pixel pet species for Zunify Music Pet.
/// Rendered 100% via CustomPainter (0 KB image asset bloat) and adapts across
/// Liquid Glass, Neo-Brutalism, and Classic iPod (retro pixel) themes.
enum PetSpecies {
  mochi(
    id: 'mochi',
    defaultName: 'Mochi',
    speciesLabel: 'Kucing',
    personality: 'Santai, suka tidur & angguk kepala ikut beat',
    bodyColor: Color(0xFFFFF4E6),
    shadowColor: Color(0xFFE7D3BE),
    accentMarkColor: Color(0xFFFFA94D),
    earInnerColor: Color(0xFFFFB5C2),
    cheekColor: Color(0xFFFF8FA3),
    noseColor: Color(0xFFFF758F),
  ),
  boba(
    id: 'boba',
    defaultName: 'Boba',
    speciesLabel: 'Shiba Inu',
    personality: 'Ceria, lincah, semangat pas denger lagu upbeat',
    bodyColor: Color(0xFFF3B562),
    shadowColor: Color(0xFFD6923B),
    accentMarkColor: Color(0xFFFFF3DC),
    earInnerColor: Color(0xFF9C5A25),
    cheekColor: Color(0xFFFF8A80),
    noseColor: Color(0xFF2B2118),
  ),
  yuki(
    id: 'yuki',
    defaultName: 'Yuki',
    speciesLabel: 'Kelinci',
    personality: 'Lembut, telinga mantul-mantul ikut irama musik',
    bodyColor: Color(0xFFF8F9FC),
    shadowColor: Color(0xFFDCE1EE),
    accentMarkColor: Color(0xFFE9D8FD),
    earInnerColor: Color(0xFFFFB8D0),
    cheekColor: Color(0xFFFF9EBB),
    noseColor: Color(0xFFFF7AA2),
  ),
  pipo(
    id: 'pipo',
    defaultName: 'Pipo',
    speciesLabel: 'Pinguin',
    personality: 'Kocak, kepak sayap & goyang kanan-kiri ikuti nada',
    bodyColor: Color(0xFF334155),
    shadowColor: Color(0xFF1E293B),
    accentMarkColor: Color(0xFFF8FAFC),
    earInnerColor: Color(0xFF60A5FA),
    cheekColor: Color(0xFFFF9EBB),
    noseColor: Color(0xFFFFB703),
  );

  final String id;
  final String defaultName;
  final String speciesLabel;
  final String personality;
  final Color bodyColor;
  final Color shadowColor;
  final Color accentMarkColor;
  final Color earInnerColor;
  final Color cheekColor;
  final Color noseColor;

  const PetSpecies({
    required this.id,
    required this.defaultName,
    required this.speciesLabel,
    required this.personality,
    required this.bodyColor,
    required this.shadowColor,
    required this.accentMarkColor,
    required this.earInnerColor,
    required this.cheekColor,
    required this.noseColor,
  });

  static PetSpecies fromId(String? raw) {
    for (final s in values) {
      if (s.id == raw) return s;
    }
    return PetSpecies.mochi;
  }
}

/// 8 wearable accessories unlocked purely with Music Notes (♪) earned by listening.
enum PetAccessory {
  none(
    id: 'none',
    label: 'Polos',
    costNotes: 0,
    description: 'Tampilan natural menggemaskan',
    icon: Icons.block_rounded,
  ),
  headphones(
    id: 'headphones',
    label: 'Headphone',
    costNotes: 20,
    description: 'Headphone studio ikut warna aksen',
    icon: Icons.headphones_rounded,
  ),
  sunglasses(
    id: 'sunglasses',
    label: 'Kacamata',
    costNotes: 35,
    description: 'Shades gelap gaya rockstar cool',
    icon: Icons.visibility_rounded,
  ),
  beanie(
    id: 'beanie',
    label: 'Beanie',
    costNotes: 45,
    description: 'Topi rajut cozy buat lagu senja',
    icon: Icons.checkroom_rounded,
  ),
  scarf(
    id: 'scarf',
    label: 'Syal Hangat',
    costNotes: 55,
    description: 'Syal lembut teman lagu hujan',
    icon: Icons.waves_rounded,
  ),
  starBow(
    id: 'star_bow',
    label: 'Pita Bintang',
    costNotes: 65,
    description: 'Pita lucu dengan kilau bintang',
    icon: Icons.auto_awesome_rounded,
  ),
  crown(
    id: 'crown',
    label: 'Mahkota',
    costNotes: 120,
    description: 'Mahkota emas raja/ratu playlist',
    icon: Icons.workspace_premium_rounded,
  ),
  musicAura(
    id: 'music_aura',
    label: 'Aura Nada',
    costNotes: 150,
    description: 'Lingkaran cahaya & nada melayang',
    icon: Icons.music_note_rounded,
  );

  final String id;
  final String label;
  final int costNotes;
  final String description;
  final IconData icon;

  const PetAccessory({
    required this.id,
    required this.label,
    required this.costNotes,
    required this.description,
    required this.icon,
  });

  static PetAccessory fromId(String? raw) {
    for (final a in values) {
      if (a.id == raw) return a;
    }
    return PetAccessory.none;
  }
}

class PetSnack {
  final String id;
  final String label;
  final String subtitle;
  final int costNotes;
  final double hungerGain;
  final double moodGain;
  final int expGain;
  final IconData icon;
  final Color tint;

  const PetSnack({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.costNotes,
    required this.hungerGain,
    required this.moodGain,
    required this.expGain,
    required this.icon,
    required this.tint,
  });

  static const List<PetSnack> menu = [
    PetSnack(
      id: 'biscuit',
      label: 'Biskuit Nada',
      subtitle: '+22 Kenyang • +8 Mood',
      costNotes: 6,
      hungerGain: 22,
      moodGain: 8,
      expGain: 8,
      icon: Icons.cookie_rounded,
      tint: Color(0xFFF59E0B),
    ),
    PetSnack(
      id: 'boba_tea',
      label: 'Boba Susu',
      subtitle: '+38 Kenyang • +18 Mood',
      costNotes: 12,
      hungerGain: 38,
      moodGain: 18,
      expGain: 16,
      icon: Icons.local_cafe_rounded,
      tint: Color(0xFFA78BFA),
    ),
    PetSnack(
      id: 'melody_cake',
      label: 'Kue Melodi',
      subtitle: '+65 Kenyang • +32 Mood',
      costNotes: 22,
      hungerGain: 65,
      moodGain: 32,
      expGain: 30,
      icon: Icons.cake_rounded,
      tint: Color(0xFFF472B6),
    ),
  ];
}

enum PetVisualMood {
  vibing, // Actively grooving to music
  ecstatic, // Just patted / fed / leveled up
  happy, // Well-fed and cheerful
  cozy, // Calm idle
  sleepy, // Low mood or late night & paused (anti-death!)
  hungry, // Needs a snack (still alive & cute!)
}

enum PetReaction {
  none,
  pat,
  feed,
  levelUp,
  equip,
}

class ZunifyPetState {
  /// Safe anti-death floor: pet never dies even if untouched for months!
  static const double minSafeStat = 15.0;

  final PetSpecies species;
  final String name;
  final int level;
  final int exp;
  final int notes; // Music Notes (♪) currency
  final double hunger; // 15..100
  final double mood; // 15..100
  final int totalListenedSeconds;
  final int pendingRewardSeconds;
  final int totalPats;
  final int totalFeeds;
  final int streakDays;
  final String lastActiveDateKey; // YYYY-MM-DD
  final int lastDecayMs;
  final Set<String> unlockedAccessories;
  final PetAccessory equippedAccessory;
  final bool showOnHome;
  final bool showOnDock;

  const ZunifyPetState({
    this.species = PetSpecies.mochi,
    this.name = 'Mochi',
    this.level = 1,
    this.exp = 0,
    this.notes = 25, // Welcome gift so user can immediately buy snacks or Headphone!
    this.hunger = 86.0,
    this.mood = 90.0,
    this.totalListenedSeconds = 0,
    this.pendingRewardSeconds = 0,
    this.totalPats = 0,
    this.totalFeeds = 0,
    this.streakDays = 1,
    this.lastActiveDateKey = '',
    this.lastDecayMs = 0,
    this.unlockedAccessories = const {'none'},
    this.equippedAccessory = PetAccessory.none,
    this.showOnHome = true,
    this.showOnDock = true,
  });

  int get expForNextLevel => (60 + (level - 1) * 35).clamp(60, 1200);

  double get expProgress =>
      expForNextLevel <= 0 ? 0.0 : (exp / expForNextLevel).clamp(0.0, 1.0);

  int get totalListenedMinutes => totalListenedSeconds ~/ 60;

  String get rankTitle {
    if (level >= 30) return 'Legenda Nada';
    if (level >= 20) return 'Maestro Audio';
    if (level >= 14) return 'Kawan Audiophile';
    if (level >= 9) return 'Penjelajah Melodi';
    if (level >= 5) return 'Sahabat Beat';
    if (level >= 3) return 'Teman Playlist';
    return 'Pendengar Pemula';
  }

  String get statusLabel {
    if (hunger <= 25 && mood <= 25) return 'Kangen musik & ngantuk';
    if (hunger <= 28) return 'Lagi lapar ringan';
    if (mood <= 28) return 'Ngantuk • butuh lagu';
    if (mood >= 82 && hunger >= 72) return 'Super ceria!';
    if (mood >= 60 && hunger >= 50) return 'Nyaman & senang';
    return 'Santai nunggu lagu';
  }

  PetVisualMood resolveVisualMood({
    required bool isPlaying,
    required PetReaction activeReaction,
    int? hourOfDay,
  }) {
    if (activeReaction == PetReaction.pat ||
        activeReaction == PetReaction.feed ||
        activeReaction == PetReaction.levelUp) {
      return PetVisualMood.ecstatic;
    }
    if (isPlaying) return PetVisualMood.vibing;
    final h = hourOfDay ?? DateTime.now().hour;
    if (mood <= 30 || (h >= 23 || h < 5)) return PetVisualMood.sleepy;
    if (hunger <= 30) return PetVisualMood.hungry;
    if (mood >= 72) return PetVisualMood.happy;
    return PetVisualMood.cozy;
  }

  bool isAccessoryUnlocked(PetAccessory acc) =>
      acc == PetAccessory.none || unlockedAccessories.contains(acc.id);

  ZunifyPetState copyWith({
    PetSpecies? species,
    String? name,
    int? level,
    int? exp,
    int? notes,
    double? hunger,
    double? mood,
    int? totalListenedSeconds,
    int? pendingRewardSeconds,
    int? totalPats,
    int? totalFeeds,
    int? streakDays,
    String? lastActiveDateKey,
    int? lastDecayMs,
    Set<String>? unlockedAccessories,
    PetAccessory? equippedAccessory,
    bool? showOnHome,
    bool? showOnDock,
  }) {
    return ZunifyPetState(
      species: species ?? this.species,
      name: name ?? this.name,
      level: (level ?? this.level).clamp(1, 999),
      exp: (exp ?? this.exp).clamp(0, 999999),
      notes: (notes ?? this.notes).clamp(0, 999999),
      hunger: (hunger ?? this.hunger).clamp(minSafeStat, 100.0),
      mood: (mood ?? this.mood).clamp(minSafeStat, 100.0),
      totalListenedSeconds:
          (totalListenedSeconds ?? this.totalListenedSeconds).clamp(0, 1 << 30),
      pendingRewardSeconds:
          (pendingRewardSeconds ?? this.pendingRewardSeconds).clamp(0, 3600),
      totalPats: (totalPats ?? this.totalPats).clamp(0, 1 << 28),
      totalFeeds: (totalFeeds ?? this.totalFeeds).clamp(0, 1 << 28),
      streakDays: (streakDays ?? this.streakDays).clamp(1, 99999),
      lastActiveDateKey: lastActiveDateKey ?? this.lastActiveDateKey,
      lastDecayMs: lastDecayMs ?? this.lastDecayMs,
      unlockedAccessories: unlockedAccessories ?? this.unlockedAccessories,
      equippedAccessory: equippedAccessory ?? this.equippedAccessory,
      showOnHome: showOnHome ?? this.showOnHome,
      showOnDock: showOnDock ?? this.showOnDock,
    );
  }

  Map<String, dynamic> toJson() => {
        'species': species.id,
        'name': name,
        'level': level,
        'exp': exp,
        'notes': notes,
        'hunger': hunger,
        'mood': mood,
        'totalListenedSeconds': totalListenedSeconds,
        'pendingRewardSeconds': pendingRewardSeconds,
        'totalPats': totalPats,
        'totalFeeds': totalFeeds,
        'streakDays': streakDays,
        'lastActiveDateKey': lastActiveDateKey,
        'lastDecayMs': lastDecayMs,
        'unlockedAccessories': unlockedAccessories.toList(),
        'equippedAccessory': equippedAccessory.id,
        'showOnHome': showOnHome,
        'showOnDock': showOnDock,
      };

  factory ZunifyPetState.fromJson(Map<String, dynamic> m) {
    final species = PetSpecies.fromId(m['species']?.toString());
    final rawName = (m['name'] ?? '').toString().trim();
    final rawUnlocked = m['unlockedAccessories'];
    final unlocked = <String>{'none'};
    if (rawUnlocked is List) {
      for (final item in rawUnlocked) {
        final s = item?.toString() ?? '';
        if (s.isNotEmpty) unlocked.add(s);
      }
    }
    final equipped = PetAccessory.fromId(m['equippedAccessory']?.toString());
    return ZunifyPetState(
      species: species,
      name: rawName.isEmpty ? species.defaultName : rawName.substring(0, rawName.length.clamp(1, 18)),
      level: ((m['level'] as num?)?.toInt() ?? 1).clamp(1, 999),
      exp: ((m['exp'] as num?)?.toInt() ?? 0).clamp(0, 999999),
      notes: ((m['notes'] as num?)?.toInt() ?? 25).clamp(0, 999999),
      hunger: ((m['hunger'] as num?)?.toDouble() ?? 86.0)
          .clamp(minSafeStat, 100.0),
      mood: ((m['mood'] as num?)?.toDouble() ?? 90.0)
          .clamp(minSafeStat, 100.0),
      totalListenedSeconds:
          ((m['totalListenedSeconds'] as num?)?.toInt() ?? 0).clamp(0, 1 << 30),
      pendingRewardSeconds:
          ((m['pendingRewardSeconds'] as num?)?.toInt() ?? 0).clamp(0, 3600),
      totalPats: ((m['totalPats'] as num?)?.toInt() ?? 0).clamp(0, 1 << 28),
      totalFeeds: ((m['totalFeeds'] as num?)?.toInt() ?? 0).clamp(0, 1 << 28),
      streakDays: ((m['streakDays'] as num?)?.toInt() ?? 1).clamp(1, 99999),
      lastActiveDateKey: (m['lastActiveDateKey'] ?? '').toString(),
      lastDecayMs: (m['lastDecayMs'] as num?)?.toInt() ?? 0,
      unlockedAccessories: unlocked,
      equippedAccessory:
          unlocked.contains(equipped.id) ? equipped : PetAccessory.none,
      showOnHome: m['showOnHome'] is bool ? m['showOnHome'] as bool : true,
      showOnDock: m['showOnDock'] is bool ? m['showOnDock'] as bool : true,
    );
  }
}
