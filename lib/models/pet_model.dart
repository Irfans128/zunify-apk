import 'package:flutter/material.dart';

/// 4 adorable, deeply expressive animal pets for Zunify Music Pet (Pou Edition).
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

/// 8 wearable head/face accessories unlocked with Music Notes (♪).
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

/// 6 wearable body outfits / clothes (Pou closet style!).
enum PetOutfit {
  none(
    id: 'none',
    label: 'Polos',
    costNotes: 0,
    primaryColor: Color(0xFF94A3B8),
    secondaryColor: Color(0xFFE2E8F0),
    icon: Icons.check_circle_outline_rounded,
  ),
  hoodie(
    id: 'hoodie',
    label: 'Hoodie Musik',
    costNotes: 40,
    primaryColor: Color(0xFF38BDF8),
    secondaryColor: Color(0xFF0284C7),
    icon: Icons.checkroom_rounded,
  ),
  varsity(
    id: 'varsity',
    label: 'Jaket Varsity',
    costNotes: 65,
    primaryColor: Color(0xFFEF4444),
    secondaryColor: Color(0xFFFFFBEB),
    icon: Icons.sports_baseball_rounded,
  ),
  stripes(
    id: 'stripes',
    label: 'Kaos Strip',
    costNotes: 35,
    primaryColor: Color(0xFF1E293B),
    secondaryColor: Color(0xFFF8FAFC),
    icon: Icons.view_headline_rounded,
  ),
  sweater(
    id: 'sweater',
    label: 'Sweater Cozy',
    costNotes: 55,
    primaryColor: Color(0xFFA78BFA),
    secondaryColor: Color(0xFFDDD6FE),
    icon: Icons.dry_cleaning_rounded,
  ),
  royalCape(
    id: 'royal_cape',
    label: 'Jubah Raja',
    costNotes: 130,
    primaryColor: Color(0xFF991B1B),
    secondaryColor: Color(0xFFFACC15),
    icon: Icons.shield_rounded,
  );

  final String id;
  final String label;
  final int costNotes;
  final Color primaryColor;
  final Color secondaryColor;
  final IconData icon;

  const PetOutfit({
    required this.id,
    required this.label,
    required this.costNotes,
    required this.primaryColor,
    required this.secondaryColor,
    required this.icon,
  });

  static PetOutfit fromId(String? raw) {
    for (final o in values) {
      if (o.id == raw) return o;
    }
    return PetOutfit.none;
  }
}

/// 6 custom room wallpapers for the 5-room Pet House!
enum PetWallpaper {
  cozy(
    id: 'cozy',
    label: 'Kamar Cozy',
    costNotes: 0,
    wallTop: Color(0xFFFFF4DC),
    wallBottom: Color(0xFFFDE3B4),
    floorColor: Color(0xFFC9966B),
    trimColor: Color(0xFF8C5E3C),
    isDark: false,
    icon: Icons.home_rounded,
  ),
  pastelSky(
    id: 'pastel_sky',
    label: 'Langit Pastel',
    costNotes: 45,
    wallTop: Color(0xFFBAE6FD),
    wallBottom: Color(0xFFE0F2FE),
    floorColor: Color(0xFF7DD3FC),
    trimColor: Color(0xFF0284C7),
    isDark: false,
    icon: Icons.cloud_rounded,
  ),
  neonStudio(
    id: 'neon_studio',
    label: 'Studio Neon',
    costNotes: 75,
    wallTop: Color(0xFF15142B),
    wallBottom: Color(0xFF251A48),
    floorColor: Color(0xFF121526),
    trimColor: Color(0xFF38BDF8),
    isDark: true,
    icon: Icons.graphic_eq_rounded,
  ),
  warmCafe(
    id: 'warm_cafe',
    label: 'Kafe Hangat',
    costNotes: 60,
    wallTop: Color(0xFF452C1E),
    wallBottom: Color(0xFF6B4226),
    floorColor: Color(0xFF3B2214),
    trimColor: Color(0xFFD97706),
    isDark: true,
    icon: Icons.local_cafe_rounded,
  ),
  starryNight(
    id: 'starry_night',
    label: 'Malam Bintang',
    costNotes: 90,
    wallTop: Color(0xFF090D1F),
    wallBottom: Color(0xFF1A254B),
    floorColor: Color(0xFF0F172A),
    trimColor: Color(0xFFA78BFA),
    isDark: true,
    icon: Icons.nights_stay_rounded,
  ),
  retroPixel(
    id: 'retro_pixel',
    label: 'Retro LCD',
    costNotes: 50,
    wallTop: Color(0xFFE5ECF4),
    wallBottom: Color(0xFFD2DCE8),
    floorColor: Color(0xFF94A3B8),
    trimColor: Color(0xFF2563EB),
    isDark: false,
    icon: Icons.grid_4x4_rounded,
  );

  final String id;
  final String label;
  final int costNotes;
  final Color wallTop;
  final Color wallBottom;
  final Color floorColor;
  final Color trimColor;
  final bool isDark;
  final IconData icon;

  const PetWallpaper({
    required this.id,
    required this.label,
    required this.costNotes,
    required this.wallTop,
    required this.wallBottom,
    required this.floorColor,
    required this.trimColor,
    required this.isDark,
    required this.icon,
  });

  static PetWallpaper fromId(String? raw) {
    for (final w in values) {
      if (w.id == raw) return w;
    }
    return PetWallpaper.cozy;
  }
}

/// 9 foods stored inside the Kitchen Fridge & draggable directly into the pet's mouth!
class PetFoodItem {
  final String id;
  final String label;
  final String emoji;
  final String category;
  final int costNotes;
  final double hungerGain;
  final double moodGain;
  final double healthGain;
  final int expGain;
  final Color tint;

  const PetFoodItem({
    required this.id,
    required this.label,
    required this.emoji,
    required this.category,
    required this.costNotes,
    required this.hungerGain,
    required this.moodGain,
    required this.healthGain,
    required this.expGain,
    required this.tint,
  });

  static const List<PetFoodItem> catalog = [
    PetFoodItem(
      id: 'apple',
      label: 'Apel Segar',
      emoji: '🍎',
      category: 'Buah',
      costNotes: 4,
      hungerGain: 16,
      moodGain: 5,
      healthGain: 8,
      expGain: 6,
      tint: Color(0xFFEF4444),
    ),
    PetFoodItem(
      id: 'donut',
      label: 'Donat Glaze',
      emoji: '🍩',
      category: 'Snack',
      costNotes: 6,
      hungerGain: 22,
      moodGain: 12,
      healthGain: 0,
      expGain: 8,
      tint: Color(0xFFF472B6),
    ),
    PetFoodItem(
      id: 'icecream',
      label: 'Es Krim',
      emoji: '🍦',
      category: 'Dessert',
      costNotes: 7,
      hungerGain: 15,
      moodGain: 20,
      healthGain: 0,
      expGain: 9,
      tint: Color(0xFF38BDF8),
    ),
    PetFoodItem(
      id: 'boba',
      label: 'Boba Susu',
      emoji: '🧋',
      category: 'Minum',
      costNotes: 8,
      hungerGain: 18,
      moodGain: 19,
      healthGain: 2,
      expGain: 10,
      tint: Color(0xFFA78BFA),
    ),
    PetFoodItem(
      id: 'pizza',
      label: 'Pizza Slice',
      emoji: '🍕',
      category: 'Utama',
      costNotes: 11,
      hungerGain: 34,
      moodGain: 16,
      healthGain: 0,
      expGain: 12,
      tint: Color(0xFFF59E0B),
    ),
    PetFoodItem(
      id: 'burger',
      label: 'Burger Keju',
      emoji: '🍔',
      category: 'Utama',
      costNotes: 12,
      hungerGain: 38,
      moodGain: 15,
      healthGain: 0,
      expGain: 13,
      tint: Color(0xFFD97706),
    ),
    PetFoodItem(
      id: 'sushi',
      label: 'Sushi Salmon',
      emoji: '🍣',
      category: 'Sehat',
      costNotes: 14,
      hungerGain: 35,
      moodGain: 16,
      healthGain: 12,
      expGain: 15,
      tint: Color(0xFFFB7185),
    ),
    PetFoodItem(
      id: 'ramen',
      label: 'Ramen Hangat',
      emoji: '🍜',
      category: 'Utama',
      costNotes: 16,
      hungerGain: 48,
      moodGain: 22,
      healthGain: 8,
      expGain: 18,
      tint: Color(0xFFF97316),
    ),
    PetFoodItem(
      id: 'cake',
      label: 'Kue Melodi',
      emoji: '🍰',
      category: 'Spesial',
      costNotes: 20,
      hungerGain: 55,
      moodGain: 32,
      healthGain: 5,
      expGain: 25,
      tint: Color(0xFFEC4899),
    ),
    PetFoodItem(
      id: 'strawberry',
      label: 'Stroberi Manis',
      emoji: '🍓',
      category: 'Buah',
      costNotes: 5,
      hungerGain: 14,
      moodGain: 11,
      healthGain: 10,
      expGain: 7,
      tint: Color(0xFFF43F5E),
    ),
    PetFoodItem(
      id: 'fries',
      label: 'Kentang Goreng',
      emoji: '🍟',
      category: 'Snack',
      costNotes: 9,
      hungerGain: 26,
      moodGain: 16,
      healthGain: 0,
      expGain: 10,
      tint: Color(0xFFEAB308),
    ),
    PetFoodItem(
      id: 'pancake',
      label: 'Pancake Madu',
      emoji: '🥞',
      category: 'Spesial',
      costNotes: 15,
      hungerGain: 42,
      moodGain: 26,
      healthGain: 4,
      expGain: 17,
      tint: Color(0xFFF59E0B),
    ),
  ];

  static Map<String, int> get starterFridge => {
        'apple': 3,
        'strawberry': 2,
        'donut': 2,
        'boba': 2,
        'fries': 1,
        'burger': 1,
        'ramen': 1,
      };

  static PetFoodItem? byId(String id) {
    for (final f in catalog) {
      if (f.id == id) return f;
    }
    return null;
  }
}

/// 4 classic Pou Lab Potions!
class PetPotion {
  final String id;
  final String label;
  final String subtitle;
  final String emoji;
  final int costNotes;
  final Color color;

  const PetPotion({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.emoji,
    required this.costNotes,
    required this.color,
  });

  static const List<PetPotion> catalog = [
    PetPotion(
      id: 'vitamin',
      label: 'Ramuan Vitamin',
      subtitle: 'Kesehatan 100% & sembuh seketika',
      emoji: '🧪',
      costNotes: 15,
      color: Color(0xFF22C55E),
    ),
    PetPotion(
      id: 'hunger',
      label: 'Ramuan Kenyang',
      subtitle: 'Langsung kenyang penuh 100%',
      emoji: '🧡',
      costNotes: 16,
      color: Color(0xFFF59E0B),
    ),
    PetPotion(
      id: 'energy',
      label: 'Ramuan Energi',
      subtitle: 'Energi 100% langsung segar',
      emoji: '⚡',
      costNotes: 18,
      color: Color(0xFF38BDF8),
    ),
    PetPotion(
      id: 'max',
      label: 'Max Potion',
      subtitle: 'Semua 5 bar 100% + wangi berkilau!',
      emoji: '✨',
      costNotes: 40,
      color: Color(0xFFC084FC),
    ),
  ];
}

enum PetRoomType {
  kitchen('Dapur', Icons.restaurant_rounded),
  bathroom('Kamar Mandi', Icons.bathtub_rounded),
  bedroom('Kamar Tidur', Icons.bedtime_rounded),
  gameRoom('Ruang Main', Icons.sports_esports_rounded),
  shopLab('Toko & Lab', Icons.storefront_rounded);

  final String label;
  final IconData icon;
  const PetRoomType(this.label, this.icon);
}

enum PetVisualMood {
  vibing, // Actively grooving to music
  ecstatic, // Just patted / fed / bathed / leveled up
  happy, // Well cared for & cheerful
  cozy, // Calm idle
  sleepy, // Lamp off sleeping OR low energy / late night
  hungry, // Needs food (cute puppy eyes)
  dirty, // Low cleanliness (smudges + flies)
  sick, // Low health (cute forehead bandage)
}

enum PetReaction {
  none,
  pat,
  feed,
  rejectFull,
  wash,
  cleanPoop,
  levelUp,
  equip,
  potion,
  play,
}

class MiniGameReward {
  final int score;
  final int bestScore;
  final bool isNewBest;
  final int coinsEarned;
  final int expEarned;
  final bool leveledUp;

  const MiniGameReward({
    required this.score,
    required this.bestScore,
    required this.isNewBest,
    required this.coinsEarned,
    required this.expEarned,
    required this.leveledUp,
  });
}

class ZunifyPetState {
  /// Safe anti-death floor: pet NEVER dies even if untouched for months!
  static const double minSafeStat = 15.0;
  static const double minSafeHealth = 25.0;

  final PetSpecies species;
  final String name;
  final int level;
  final int exp;
  final int notes; // Music Notes (♪) coins earned from music + mini-games!
  final double hunger; // 15..100
  final double cleanliness; // 15..100
  final double energy; // 15..100
  final double mood; // 15..100 (Bahagia)
  final double health; // 25..100 (Kesehatan)
  final bool isSleeping;
  final int poopCount; // 0..3 cute poops in Bathroom
  final double soapLevel; // 0.0..1.0 active soap suds on body
  final int mealsSincePoop;
  final Map<String, int> foodInventory;
  final int totalListenedSeconds;
  final int pendingRewardSeconds;
  final int totalPats;
  final int totalFeeds;
  final int totalBaths;
  final int streakDays;
  final String lastActiveDateKey; // YYYY-MM-DD
  final int lastDecayMs;
  final Set<String> unlockedAccessories;
  final PetAccessory equippedAccessory;
  final Set<String> unlockedOutfits;
  final PetOutfit equippedOutfit;
  final Set<String> unlockedWallpapers;
  final PetWallpaper equippedWallpaper;
  final int highScoreFoodDrop;
  final int highScoreSkyJump;
  final int highScoreMemoryBeat;
  final int highScoreBubblePop;
  final bool showOnHome;
  final bool showOnDock;

  const ZunifyPetState({
    this.species = PetSpecies.mochi,
    this.name = 'Mochi',
    this.level = 1,
    this.exp = 0,
    this.notes = 60, // Generous starter gift to explore Shop, Foods & Closet!
    this.hunger = 80.0,
    this.cleanliness = 84.0,
    this.energy = 88.0,
    this.mood = 86.0,
    this.health = 96.0,
    this.isSleeping = false,
    this.poopCount = 0,
    this.soapLevel = 0.0,
    this.mealsSincePoop = 0,
    this.foodInventory = const {
      'apple': 3,
      'donut': 2,
      'boba': 2,
      'burger': 1,
      'ramen': 1,
    },
    this.totalListenedSeconds = 0,
    this.pendingRewardSeconds = 0,
    this.totalPats = 0,
    this.totalFeeds = 0,
    this.totalBaths = 0,
    this.streakDays = 1,
    this.lastActiveDateKey = '',
    this.lastDecayMs = 0,
    this.unlockedAccessories = const {'none'},
    this.equippedAccessory = PetAccessory.none,
    this.unlockedOutfits = const {'none'},
    this.equippedOutfit = PetOutfit.none,
    this.unlockedWallpapers = const {'cozy'},
    this.equippedWallpaper = PetWallpaper.cozy,
    this.highScoreFoodDrop = 0,
    this.highScoreSkyJump = 0,
    this.highScoreMemoryBeat = 0,
    this.highScoreBubblePop = 0,
    this.showOnHome = true,
    this.showOnDock = true,
  });

  int get expForNextLevel => (60 + (level - 1) * 35).clamp(60, 1200);

  double get expProgress =>
      expForNextLevel <= 0 ? 0.0 : (exp / expForNextLevel).clamp(0.0, 1.0);

  int get totalListenedMinutes => totalListenedSeconds ~/ 60;

  double get dirtLevel => cleanliness >= 60.0
      ? 0.0
      : ((60.0 - cleanliness) / 45.0).clamp(0.0, 1.0);

  bool get showFlies => cleanliness < 38.0 || poopCount >= 2;
  bool get isSick => health < 48.0;
  bool get needsAttention =>
      hunger < 38 || cleanliness < 42 || energy < 35 || isSick || poopCount > 0;

  int foodCount(String id) => (foodInventory[id] ?? 0).clamp(0, 99);

  int get totalFoodStock =>
      foodInventory.values.fold<int>(0, (sum, v) => sum + v.clamp(0, 99));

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
    if (isSleeping) return 'Sedang tidur pulas (Zzz...)';
    if (isSick) return 'Lemas • butuh Ramuan Vitamin 🧪';
    if (soapLevel > 0.15) return 'Penuh busa • bilas shower yuk! 🚿';
    if (poopCount > 0) return 'Ada kotoran di Kamar Mandi! 🧼';
    if (cleanliness < 40) return 'Badan kotor • ajak mandi yuk! 🛁';
    if (hunger < 36) return 'Lapar nih • suapin di Dapur 🍔';
    if (energy < 34) return 'Ngantuk • matiin lampu yuk 🌙';
    if (mood >= 82 && hunger >= 70 && cleanliness >= 70) return 'Super ceria & wangi ✨';
    if (mood >= 58) return 'Siap main & dengerin lagu ♪';
    return 'Bosan • ajak main mini game 🎮';
  }

  PetVisualMood resolveVisualMood({
    required bool isPlaying,
    required PetReaction activeReaction,
  }) {
    if (isSleeping) return PetVisualMood.sleepy;
    if (activeReaction == PetReaction.pat ||
        activeReaction == PetReaction.feed ||
        activeReaction == PetReaction.wash ||
        activeReaction == PetReaction.levelUp ||
        activeReaction == PetReaction.potion ||
        activeReaction == PetReaction.play) {
      return PetVisualMood.ecstatic;
    }
    if (isSick) return PetVisualMood.sick;
    if (cleanliness < 38.0) return PetVisualMood.dirty;
    if (energy < 32.0) return PetVisualMood.sleepy;
    if (isPlaying) return PetVisualMood.vibing;
    if (hunger < 35.0) return PetVisualMood.hungry;
    if (mood >= 72.0) return PetVisualMood.happy;
    return PetVisualMood.cozy;
  }

  bool isAccessoryUnlocked(PetAccessory acc) =>
      acc == PetAccessory.none || unlockedAccessories.contains(acc.id);

  bool isOutfitUnlocked(PetOutfit o) =>
      o == PetOutfit.none || unlockedOutfits.contains(o.id);

  bool isWallpaperUnlocked(PetWallpaper w) =>
      w == PetWallpaper.cozy || unlockedWallpapers.contains(w.id);

  ZunifyPetState copyWith({
    PetSpecies? species,
    String? name,
    int? level,
    int? exp,
    int? notes,
    double? hunger,
    double? cleanliness,
    double? energy,
    double? mood,
    double? health,
    bool? isSleeping,
    int? poopCount,
    double? soapLevel,
    int? mealsSincePoop,
    Map<String, int>? foodInventory,
    int? totalListenedSeconds,
    int? pendingRewardSeconds,
    int? totalPats,
    int? totalFeeds,
    int? totalBaths,
    int? streakDays,
    String? lastActiveDateKey,
    int? lastDecayMs,
    Set<String>? unlockedAccessories,
    PetAccessory? equippedAccessory,
    Set<String>? unlockedOutfits,
    PetOutfit? equippedOutfit,
    Set<String>? unlockedWallpapers,
    PetWallpaper? equippedWallpaper,
    int? highScoreFoodDrop,
    int? highScoreSkyJump,
    int? highScoreMemoryBeat,
    int? highScoreBubblePop,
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
      cleanliness: (cleanliness ?? this.cleanliness).clamp(minSafeStat, 100.0),
      energy: (energy ?? this.energy).clamp(minSafeStat, 100.0),
      mood: (mood ?? this.mood).clamp(minSafeStat, 100.0),
      health: (health ?? this.health).clamp(minSafeHealth, 100.0),
      isSleeping: isSleeping ?? this.isSleeping,
      poopCount: (poopCount ?? this.poopCount).clamp(0, 3),
      soapLevel: (soapLevel ?? this.soapLevel).clamp(0.0, 1.0),
      mealsSincePoop: (mealsSincePoop ?? this.mealsSincePoop).clamp(0, 10),
      foodInventory: foodInventory ?? this.foodInventory,
      totalListenedSeconds:
          (totalListenedSeconds ?? this.totalListenedSeconds).clamp(0, 1 << 30),
      pendingRewardSeconds:
          (pendingRewardSeconds ?? this.pendingRewardSeconds).clamp(0, 3600),
      totalPats: (totalPats ?? this.totalPats).clamp(0, 1 << 28),
      totalFeeds: (totalFeeds ?? this.totalFeeds).clamp(0, 1 << 28),
      totalBaths: (totalBaths ?? this.totalBaths).clamp(0, 1 << 28),
      streakDays: (streakDays ?? this.streakDays).clamp(1, 99999),
      lastActiveDateKey: lastActiveDateKey ?? this.lastActiveDateKey,
      lastDecayMs: lastDecayMs ?? this.lastDecayMs,
      unlockedAccessories: unlockedAccessories ?? this.unlockedAccessories,
      equippedAccessory: equippedAccessory ?? this.equippedAccessory,
      unlockedOutfits: unlockedOutfits ?? this.unlockedOutfits,
      equippedOutfit: equippedOutfit ?? this.equippedOutfit,
      unlockedWallpapers: unlockedWallpapers ?? this.unlockedWallpapers,
      equippedWallpaper: equippedWallpaper ?? this.equippedWallpaper,
      highScoreFoodDrop:
          (highScoreFoodDrop ?? this.highScoreFoodDrop).clamp(0, 999999),
      highScoreSkyJump:
          (highScoreSkyJump ?? this.highScoreSkyJump).clamp(0, 999999),
      highScoreMemoryBeat:
          (highScoreMemoryBeat ?? this.highScoreMemoryBeat).clamp(0, 999999),
      highScoreBubblePop:
          (highScoreBubblePop ?? this.highScoreBubblePop).clamp(0, 999999),
      showOnHome: showOnHome ?? this.showOnHome,
      showOnDock: showOnDock ?? this.showOnDock,
    );
  }

  Map<String, dynamic> toJson() => {
        'schemaVersion': 2,
        'species': species.id,
        'name': name,
        'level': level,
        'exp': exp,
        'notes': notes,
        'hunger': hunger,
        'cleanliness': cleanliness,
        'energy': energy,
        'mood': mood,
        'health': health,
        'isSleeping': isSleeping,
        'poopCount': poopCount,
        'soapLevel': soapLevel,
        'mealsSincePoop': mealsSincePoop,
        'foodInventory': foodInventory,
        'totalListenedSeconds': totalListenedSeconds,
        'pendingRewardSeconds': pendingRewardSeconds,
        'totalPats': totalPats,
        'totalFeeds': totalFeeds,
        'totalBaths': totalBaths,
        'streakDays': streakDays,
        'lastActiveDateKey': lastActiveDateKey,
        'lastDecayMs': lastDecayMs,
        'unlockedAccessories': unlockedAccessories.toList(),
        'equippedAccessory': equippedAccessory.id,
        'unlockedOutfits': unlockedOutfits.toList(),
        'equippedOutfit': equippedOutfit.id,
        'unlockedWallpapers': unlockedWallpapers.toList(),
        'equippedWallpaper': equippedWallpaper.id,
        'highScoreFoodDrop': highScoreFoodDrop,
        'highScoreSkyJump': highScoreSkyJump,
        'highScoreMemoryBeat': highScoreMemoryBeat,
        'highScoreBubblePop': highScoreBubblePop,
        'showOnHome': showOnHome,
        'showOnDock': showOnDock,
      };

  factory ZunifyPetState.fromJson(Map<String, dynamic> m) {
    final species = PetSpecies.fromId(m['species']?.toString());
    final rawName = (m['name'] ?? '').toString().trim();

    Set<String> parseSet(dynamic raw, String base) {
      final out = <String>{base};
      if (raw is List) {
        for (final item in raw) {
          final s = item?.toString() ?? '';
          if (s.isNotEmpty) out.add(s);
        }
      }
      return out;
    }

    final unlockedAcc = parseSet(m['unlockedAccessories'], 'none');
    final unlockedOut = parseSet(m['unlockedOutfits'], 'none');
    final unlockedWp = parseSet(m['unlockedWallpapers'], 'cozy');

    final equippedAcc = PetAccessory.fromId(m['equippedAccessory']?.toString());
    final equippedOut = PetOutfit.fromId(m['equippedOutfit']?.toString());
    final equippedWp = PetWallpaper.fromId(m['equippedWallpaper']?.toString());

    // Seamless v1 -> v2 fridge migration: grant starter foods if migrating from v1
    final Map<String, int> fridge;
    if (m['foodInventory'] is Map) {
      fridge = {};
      (m['foodInventory'] as Map).forEach((k, v) {
        final cnt = (v as num?)?.toInt() ?? 0;
        if (cnt > 0) fridge[k.toString()] = cnt.clamp(0, 99);
      });
    } else {
      fridge = PetFoodItem.starterFridge;
    }

    final isV1Migration = (m['schemaVersion'] as num?)?.toInt() != 2;
    final baseNotes = ((m['notes'] as num?)?.toInt() ?? 60).clamp(0, 999999);

    return ZunifyPetState(
      species: species,
      name: rawName.isEmpty
          ? species.defaultName
          : rawName.substring(0, rawName.length.clamp(1, 18)),
      level: ((m['level'] as num?)?.toInt() ?? 1).clamp(1, 999),
      exp: ((m['exp'] as num?)?.toInt() ?? 0).clamp(0, 999999),
      notes: isV1Migration ? (baseNotes + 35) : baseNotes,
      hunger: ((m['hunger'] as num?)?.toDouble() ?? 80.0)
          .clamp(minSafeStat, 100.0),
      cleanliness: ((m['cleanliness'] as num?)?.toDouble() ?? 84.0)
          .clamp(minSafeStat, 100.0),
      energy: ((m['energy'] as num?)?.toDouble() ?? 88.0)
          .clamp(minSafeStat, 100.0),
      mood:
          ((m['mood'] as num?)?.toDouble() ?? 86.0).clamp(minSafeStat, 100.0),
      health: ((m['health'] as num?)?.toDouble() ?? 96.0)
          .clamp(minSafeHealth, 100.0),
      isSleeping: m['isSleeping'] is bool ? m['isSleeping'] as bool : false,
      poopCount: ((m['poopCount'] as num?)?.toInt() ?? 0).clamp(0, 3),
      soapLevel: ((m['soapLevel'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
      mealsSincePoop:
          ((m['mealsSincePoop'] as num?)?.toInt() ?? 0).clamp(0, 10),
      foodInventory: fridge,
      totalListenedSeconds:
          ((m['totalListenedSeconds'] as num?)?.toInt() ?? 0).clamp(0, 1 << 30),
      pendingRewardSeconds:
          ((m['pendingRewardSeconds'] as num?)?.toInt() ?? 0).clamp(0, 3600),
      totalPats: ((m['totalPats'] as num?)?.toInt() ?? 0).clamp(0, 1 << 28),
      totalFeeds: ((m['totalFeeds'] as num?)?.toInt() ?? 0).clamp(0, 1 << 28),
      totalBaths: ((m['totalBaths'] as num?)?.toInt() ?? 0).clamp(0, 1 << 28),
      streakDays: ((m['streakDays'] as num?)?.toInt() ?? 1).clamp(1, 99999),
      lastActiveDateKey: (m['lastActiveDateKey'] ?? '').toString(),
      lastDecayMs: (m['lastDecayMs'] as num?)?.toInt() ?? 0,
      unlockedAccessories: unlockedAcc,
      equippedAccessory:
          unlockedAcc.contains(equippedAcc.id) ? equippedAcc : PetAccessory.none,
      unlockedOutfits: unlockedOut,
      equippedOutfit:
          unlockedOut.contains(equippedOut.id) ? equippedOut : PetOutfit.none,
      unlockedWallpapers: unlockedWp,
      equippedWallpaper:
          unlockedWp.contains(equippedWp.id) ? equippedWp : PetWallpaper.cozy,
      highScoreFoodDrop:
          ((m['highScoreFoodDrop'] as num?)?.toInt() ?? 0).clamp(0, 999999),
      highScoreSkyJump:
          ((m['highScoreSkyJump'] as num?)?.toInt() ?? 0).clamp(0, 999999),
      highScoreMemoryBeat:
          ((m['highScoreMemoryBeat'] as num?)?.toInt() ?? 0).clamp(0, 999999),
      highScoreBubblePop:
          ((m['highScoreBubblePop'] as num?)?.toInt() ?? 0).clamp(0, 999999),
      showOnHome: m['showOnHome'] is bool ? m['showOnHome'] as bool : true,
      showOnDock: m['showOnDock'] is bool ? m['showOnDock'] as bool : true,
    );
  }
}
