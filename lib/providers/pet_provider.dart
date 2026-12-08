import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/pet_model.dart';

/// State manager for **Zunify Music Pet — Pou Edition** (Full Anti-Death Virtual Pet).
/// - 5 Pou status bars: Hunger, Cleanliness, Energy, Mood (Bahagia), Health.
/// - Kitchen Fridge inventory + drag-to-mouth feeding (rejects when full!).
/// - Bathroom interactive soap scrubbing + shower rinsing + poop cleanup.
/// - Bedroom sleep lamp toggle with live & offline Energy recovery.
/// - Game Room physics ball + 3 Mini-Games rewards & High Scores.
/// - Connected live to Zunify music listening (+10 EXP & +5 ♪ per minute!).
/// - 100% anti-death floor (never dies even if untouched for months).
class PetProvider extends ChangeNotifier {
  static const String _prefKey = 'zunify_music_pet_state_v1';

  final Random _rng = Random();
  ZunifyPetState _state = const ZunifyPetState();
  PetReaction _activeReaction = PetReaction.none;
  String? _bubbleMessage;
  Timer? _reactionTimer;
  Timer? _saveDebounceTimer;
  Timer? _sleepTicker;
  DateTime? _lastPatAt;
  DateTime? _lastBallAt;
  bool _hadSignificantSoap = false;
  bool _loaded = false;

  ZunifyPetState get state => _state;
  PetReaction get activeReaction => _activeReaction;
  String? get bubbleMessage => _bubbleMessage;
  bool get showOnHome => _state.showOnHome;
  bool get showOnDock => _state.showOnDock;
  bool get isLoaded => _loaded;

  String _dateKey(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _state = ZunifyPetState.fromJson(decoded);
        }
      } else {
        final now = DateTime.now();
        _state = _state.copyWith(
          lastActiveDateKey: _dateKey(now),
          lastDecayMs: now.millisecondsSinceEpoch,
        );
      }
    } catch (_) {
      final now = DateTime.now();
      _state = ZunifyPetState(
        lastActiveDateKey: _dateKey(now),
        lastDecayMs: now.millisecondsSinceEpoch,
      );
    }
    _hadSignificantSoap = _state.soapLevel >= 0.35;
    _applyGentleTimeDecay(showWelcomeIfAway: true);
    _syncSleepTicker();
    _loaded = true;
    notifyListeners();
    _scheduleSave(immediate: true);
  }

  void onAppResumed() {
    if (!_loaded) return;
    final changed = _applyGentleTimeDecay(showWelcomeIfAway: true);
    _syncSleepTicker();
    if (changed) {
      notifyListeners();
      _scheduleSave();
    }
  }

  void _syncSleepTicker() {
    if (_state.isSleeping) {
      _sleepTicker ??= Timer.periodic(const Duration(seconds: 2), (_) {
        if (!_state.isSleeping) {
          _sleepTicker?.cancel();
          _sleepTicker = null;
          return;
        }
        if (_state.energy >= 100.0 && _state.health >= 100.0) return;
        _state = _state.copyWith(
          energy: (_state.energy + 1.4).clamp(ZunifyPetState.minSafeStat, 100.0),
          health: (_state.health + 0.35).clamp(ZunifyPetState.minSafeHealth, 100.0),
          lastDecayMs: DateTime.now().millisecondsSinceEpoch,
        );
        notifyListeners();
        _scheduleSave();
      });
    } else {
      _sleepTicker?.cancel();
      _sleepTicker = null;
    }
  }

  bool _applyGentleTimeDecay({bool showWelcomeIfAway = false}) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (_state.lastDecayMs <= 0) {
      _state = _state.copyWith(lastDecayMs: nowMs);
      return true;
    }
    final elapsedMs = nowMs - _state.lastDecayMs;
    if (elapsedMs < 8 * 60 * 1000) return false;

    final hours = (elapsedMs / 3600000.0).clamp(0.0, 240.0);
    final sleeping = _state.isSleeping;

    final nextHunger = (_state.hunger - hours * (sleeping ? 1.4 : 2.6))
        .clamp(ZunifyPetState.minSafeStat, 100.0);
    final nextClean = (_state.cleanliness - hours * (sleeping ? 0.9 : 2.1))
        .clamp(ZunifyPetState.minSafeStat, 100.0);
    final nextEnergy = sleeping
        ? (_state.energy + hours * 24.0).clamp(ZunifyPetState.minSafeStat, 100.0)
        : (_state.energy - hours * 2.0).clamp(ZunifyPetState.minSafeStat, 100.0);
    final nextMood = (_state.mood - hours * (sleeping ? 0.8 : 1.9))
        .clamp(ZunifyPetState.minSafeStat, 100.0);

    // Health gently dips only when badly neglected for a long time; stops at 25% (never dies!)
    double nextHealth = _state.health;
    if (sleeping && nextHunger > 35 && nextClean > 40) {
      nextHealth = (nextHealth + hours * 5.0).clamp(ZunifyPetState.minSafeHealth, 100.0);
    } else if (nextHunger < 28 || nextClean < 30 || _state.poopCount >= 2) {
      nextHealth = (nextHealth - hours * 1.6).clamp(ZunifyPetState.minSafeHealth, 100.0);
    }

    int nextPoop = _state.poopCount;
    if (hours >= 5.0 && nextPoop < 2) {
      nextPoop = (nextPoop + (hours >= 14.0 ? 2 : 1)).clamp(0, 3);
    }

    _state = _state.copyWith(
      hunger: nextHunger,
      cleanliness: nextClean,
      energy: nextEnergy,
      mood: nextMood,
      health: nextHealth,
      poopCount: nextPoop,
      lastDecayMs: nowMs,
    );

    if (showWelcomeIfAway && hours >= 6.0) {
      if (sleeping && nextEnergy >= 95.0) {
        _showBubble(
          'Energi sudah penuh! Nyalain lampu yuk ☀️',
          reaction: PetReaction.none,
          durationSec: 5,
        );
      } else if (nextClean < 42.0) {
        _showBubble(
          'Badanku kotor nih, mandiin yuk! 🛁',
          reaction: PetReaction.none,
          durationSec: 5,
        );
      } else if (nextHunger < 40.0) {
        _showBubble(
          'Kangen! Suapin aku di Dapur yuk 🍔',
          reaction: PetReaction.none,
          durationSec: 5,
        );
      } else {
        _showBubble(
          'Kangen banget! Main & putar lagu yuk ♪',
          reaction: PetReaction.none,
          durationSec: 4,
        );
      }
    }
    return true;
  }

  int _checkDailyStreak() {
    final now = DateTime.now();
    final today = _dateKey(now);
    if (_state.lastActiveDateKey == today) return 0;

    int nextStreak = 1;
    if (_state.lastActiveDateKey.isNotEmpty) {
      final yesterday = _dateKey(now.subtract(const Duration(days: 1)));
      if (_state.lastActiveDateKey == yesterday) {
        nextStreak = _state.streakDays + 1;
      }
    }
    const bonus = 15;
    _state = _state.copyWith(
      streakDays: nextStreak,
      lastActiveDateKey: today,
      notes: _state.notes + bonus,
    );
    return bonus;
  }

  bool _grantExp(int amount, {bool showLevelBubble = true}) {
    if (amount <= 0) return false;
    int lvl = _state.level;
    int xp = _state.exp + amount;
    bool leveledUp = false;
    int noteBonus = 0;

    while (true) {
      final needed = (60 + (lvl - 1) * 35).clamp(60, 1200);
      if (xp >= needed && lvl < 999) {
        xp -= needed;
        lvl++;
        noteBonus += 25;
        leveledUp = true;
      } else {
        break;
      }
    }

    _state = _state.copyWith(
      level: lvl,
      exp: xp,
      notes: _state.notes + noteBonus,
    );
    if (leveledUp && showLevelBubble) {
      _showBubble(
        'LEVEL UP! Sekarang Lv.$lvl (+$noteBonus ♪) 🎉',
        reaction: PetReaction.levelUp,
        durationSec: 4,
      );
    }
    return leveledUp;
  }

  /// Hooked directly to `PlayerProvider` live listening time!
  /// Every 60 real listening seconds = +10 EXP, +5 Nada (♪), +4 Mood.
  void recordListenedSeconds(int seconds, {String? songTitle}) {
    if (seconds <= 0) return;
    final clamped = seconds.clamp(1, 900);
    final streakBonus = _checkDailyStreak();

    final totalPending = _state.pendingRewardSeconds + clamped;
    final earnedMinutes = totalPending ~/ 60;
    final remainder = totalPending % 60;

    _state = _state.copyWith(
      totalListenedSeconds: _state.totalListenedSeconds + clamped,
      pendingRewardSeconds: remainder,
      notes: _state.notes + earnedMinutes * 5,
      mood: (_state.mood + earnedMinutes * 4.0)
          .clamp(ZunifyPetState.minSafeStat, 100.0),
      hunger: (_state.hunger - earnedMinutes * 0.45)
          .clamp(ZunifyPetState.minSafeStat, 100.0),
      lastDecayMs: DateTime.now().millisecondsSinceEpoch,
    );

    final leveledUp = earnedMinutes > 0 ? _grantExp(earnedMinutes * 10) : false;
    if (!leveledUp && streakBonus > 0) {
      _showBubble(
        'Streak ${_state.streakDays} hari! +$streakBonus ♪ 🔥',
        reaction: PetReaction.pat,
        durationSec: 4,
      );
    }
    notifyListeners();
    _scheduleSave();
  }

  // ===========================================================================
  // INTERACTIONS: PAT, FEED (KITCHEN), WASH (BATHROOM), SLEEP (BEDROOM), PLAY
  // ===========================================================================
  void patPet({bool isPlaying = false}) {
    if (_state.isSleeping) {
      _showBubble('Zzz... (nyalain lampu buat bangunin)', reaction: PetReaction.none, durationSec: 2);
      notifyListeners();
      return;
    }
    final now = DateTime.now();
    final canReward =
        _lastPatAt == null || now.difference(_lastPatAt!).inSeconds >= 8;
    _lastPatAt = now;

    if (canReward) {
      _checkDailyStreak();
      _state = _state.copyWith(
        mood: (_state.mood + 6.0).clamp(ZunifyPetState.minSafeStat, 100.0),
        totalPats: _state.totalPats + 1,
        notes: _state.notes + 1,
        lastDecayMs: now.millisecondsSinceEpoch,
      );
      _grantExp(3);
    } else {
      _state = _state.copyWith(
        mood: (_state.mood + 1.5).clamp(ZunifyPetState.minSafeStat, 100.0),
        totalPats: _state.totalPats + 1,
      );
    }

    final lines = isPlaying
        ? const [
            'Asyik banget beat-nya! ♪',
            'Hehe geli~ lanjut putar lagunya!',
            'Vibe lagu ini juara ✨',
            'Ajak aku main di Ruang Main yuk 🎮',
          ]
        : const [
            'Hehe makasih udah elus~ ❤️',
            'Nyaman banget di sini ✨',
            'Putar lagu atau main mini game yuk ♪',
            'Sayang kamu banyak-banyak!',
          ];

    if (_activeReaction != PetReaction.levelUp) {
      _showBubble(
        lines[_rng.nextInt(lines.length)],
        reaction: PetReaction.pat,
        durationSec: 3,
      );
    }
    notifyListeners();
    _scheduleSave();
  }

  /// Buy food into Kitchen Fridge inventory.
  bool buyFood(PetFoodItem item, {int qty = 1}) {
    final totalCost = item.costNotes * qty;
    if (_state.notes < totalCost) {
      _showBubble(
        'Butuh $totalCost ♪ buat ${item.label}!',
        reaction: PetReaction.none,
        durationSec: 3,
      );
      notifyListeners();
      return false;
    }
    final nextInv = Map<String, int>.from(_state.foodInventory);
    nextInv[item.id] = ((nextInv[item.id] ?? 0) + qty).clamp(0, 99);
    _state = _state.copyWith(
      notes: _state.notes - totalCost,
      foodInventory: nextInv,
    );
    _showBubble(
      '+$qty ${item.emoji} ${item.label} masuk Kulkas!',
      reaction: PetReaction.equip,
      durationSec: 2,
    );
    notifyListeners();
    _scheduleSave(immediate: true);
    return true;
  }

  /// Feed food dropped into Pet's mouth in the Kitchen!
  /// Returns `'fed'`, `'full'` (pet shakes head & refuses like Pou!), or `'empty'`.
  String feedFoodItem(PetFoodItem item) {
    if (_state.isSleeping) {
      _state = _state.copyWith(isSleeping: false);
      _syncSleepTicker();
    }
    if (_state.hunger >= 96.0) {
      _showBubble(
        'Uhuk! Aku udah kekenyangan~ >_<',
        reaction: PetReaction.rejectFull,
        durationSec: 2,
      );
      notifyListeners();
      return 'full';
    }
    final curQty = _state.foodCount(item.id);
    if (curQty <= 0) {
      _showBubble(
        'Stok ${item.label} habis! Beli dulu yuk 🛒',
        reaction: PetReaction.none,
        durationSec: 2,
      );
      notifyListeners();
      return 'empty';
    }

    _checkDailyStreak();
    final nextInv = Map<String, int>.from(_state.foodInventory);
    if (curQty <= 1) {
      nextInv.remove(item.id);
    } else {
      nextInv[item.id] = curQty - 1;
    }

    int meals = _state.mealsSincePoop + 1;
    int nextPoop = _state.poopCount;
    if (meals >= 3) {
      meals = 0;
      if (nextPoop < 3) nextPoop++;
    }

    _state = _state.copyWith(
      foodInventory: nextInv,
      hunger: (_state.hunger + item.hungerGain)
          .clamp(ZunifyPetState.minSafeStat, 100.0),
      mood: (_state.mood + item.moodGain)
          .clamp(ZunifyPetState.minSafeStat, 100.0),
      health: (_state.health + item.healthGain)
          .clamp(ZunifyPetState.minSafeHealth, 100.0),
      cleanliness: (_state.cleanliness - 1.5)
          .clamp(ZunifyPetState.minSafeStat, 100.0),
      totalFeeds: _state.totalFeeds + 1,
      mealsSincePoop: meals,
      poopCount: nextPoop,
      lastDecayMs: DateTime.now().millisecondsSinceEpoch,
    );

    final leveledUp = _grantExp(item.expGain);
    if (!leveledUp) {
      _showBubble(
        'Nyam nyam! ${item.emoji} ${item.label} enak banget!',
        reaction: PetReaction.feed,
        durationSec: 2,
      );
    }
    notifyListeners();
    _scheduleSave(immediate: true);
    return 'fed';
  }

  /// Bathroom: Scrub pet with interactive soap sponge to create suds!
  void scrubWithSoap(double delta) {
    if (_state.isSleeping) {
      _state = _state.copyWith(isSleeping: false);
      _syncSleepTicker();
    }
    final nextSoap = (_state.soapLevel + delta).clamp(0.0, 1.0);
    if (nextSoap >= 0.32) _hadSignificantSoap = true;
    final nextClean = (_state.cleanliness + delta * 24.0)
        .clamp(ZunifyPetState.minSafeStat, 95.0);
    _state = _state.copyWith(
      soapLevel: nextSoap,
      cleanliness: nextClean,
      mood: (_state.mood + delta * 4.0)
          .clamp(ZunifyPetState.minSafeStat, 100.0),
      lastDecayMs: DateTime.now().millisecondsSinceEpoch,
    );
    notifyListeners();
  }

  /// Bathroom: Spray shower water to rinse suds away! Returns true when bath completes shiny clean!
  bool rinseWithShower(double delta) {
    if (_state.isSleeping) {
      _state = _state.copyWith(isSleeping: false);
      _syncSleepTicker();
    }
    final prevSoap = _state.soapLevel;
    final nextSoap = (prevSoap - delta).clamp(0.0, 1.0);
    final cleanBoost = prevSoap > 0.02 ? delta * 58.0 : delta * 18.0;
    final nextClean = (_state.cleanliness + cleanBoost)
        .clamp(ZunifyPetState.minSafeStat, 100.0);

    bool finishedSparkle = false;
    int bonusCoins = 0;
    if (_hadSignificantSoap && nextSoap <= 0.02) {
      _hadSignificantSoap = false;
      finishedSparkle = true;
      bonusCoins = 6;
    }

    _state = _state.copyWith(
      soapLevel: nextSoap,
      cleanliness: finishedSparkle ? 100.0 : nextClean,
      mood: (_state.mood + (finishedSparkle ? 14.0 : delta * 3.0))
          .clamp(ZunifyPetState.minSafeStat, 100.0),
      health: (_state.health + (finishedSparkle ? 6.0 : 0.0))
          .clamp(ZunifyPetState.minSafeHealth, 100.0),
      notes: _state.notes + bonusCoins,
      totalBaths: _state.totalBaths + (finishedSparkle ? 1 : 0),
      lastDecayMs: DateTime.now().millisecondsSinceEpoch,
    );

    if (finishedSparkle) {
      _checkDailyStreak();
      final leveledUp = _grantExp(14);
      if (!leveledUp) {
        _showBubble(
          'Segar & wangi berkilau! ✨ (+$bonusCoins ♪)',
          reaction: PetReaction.wash,
          durationSec: 3,
        );
      }
      _scheduleSave(immediate: true);
    } else {
      _scheduleSave();
    }
    notifyListeners();
    return finishedSparkle;
  }

  /// Bathroom: Tap cute poop on floor to clean it up for bonus coins!
  void cleanOnePoop() {
    if (_state.poopCount <= 0) return;
    _checkDailyStreak();
    _state = _state.copyWith(
      poopCount: _state.poopCount - 1,
      cleanliness: (_state.cleanliness + 6.0)
          .clamp(ZunifyPetState.minSafeStat, 100.0),
      mood: (_state.mood + 5.0).clamp(ZunifyPetState.minSafeStat, 100.0),
      notes: _state.notes + 4,
    );
    final leveled = _grantExp(6);
    if (!leveled) {
      _showBubble(
        'Bersih! Makasih ya (+4 ♪) 🧼',
        reaction: PetReaction.cleanPoop,
        durationSec: 2,
      );
    }
    notifyListeners();
    _scheduleSave(immediate: true);
  }

  /// Bedroom: Flip room lamp off/on to put pet to sleep or wake up!
  void toggleSleepLamp() {
    final nextSleep = !_state.isSleeping;
    _state = _state.copyWith(
      isSleeping: nextSleep,
      lastDecayMs: DateTime.now().millisecondsSinceEpoch,
    );
    _syncSleepTicker();
    _showBubble(
      nextSleep
          ? 'Selamat tidur... Zzz 🌙'
          : 'Pagi! Energi segar kembali ☀️',
      reaction: nextSleep ? PetReaction.none : PetReaction.pat,
      durationSec: 3,
    );
    notifyListeners();
    _scheduleSave(immediate: true);
  }

  /// Lab: Buy & drink a potion immediately!
  bool buyAndUsePotion(PetPotion potion) {
    if (_state.notes < potion.costNotes) {
      _showBubble(
        'Kurang ${potion.costNotes - _state.notes} ♪ buat ${potion.label}!',
        reaction: PetReaction.none,
        durationSec: 3,
      );
      notifyListeners();
      return false;
    }
    _checkDailyStreak();
    switch (potion.id) {
      case 'vitamin':
        _state = _state.copyWith(
          notes: _state.notes - potion.costNotes,
          health: 100.0,
          mood: (_state.mood + 10.0).clamp(ZunifyPetState.minSafeStat, 100.0),
        );
      case 'hunger':
        _state = _state.copyWith(
          notes: _state.notes - potion.costNotes,
          hunger: 100.0,
          mood: (_state.mood + 10.0).clamp(ZunifyPetState.minSafeStat, 100.0),
        );
      case 'energy':
        _state = _state.copyWith(
          notes: _state.notes - potion.costNotes,
          energy: 100.0,
          isSleeping: false,
          mood: (_state.mood + 12.0).clamp(ZunifyPetState.minSafeStat, 100.0),
        );
        _syncSleepTicker();
      case 'max':
        _hadSignificantSoap = false;
        _state = _state.copyWith(
          notes: _state.notes - potion.costNotes,
          hunger: 100.0,
          cleanliness: 100.0,
          energy: 100.0,
          mood: 100.0,
          health: 100.0,
          soapLevel: 0.0,
          isSleeping: false,
        );
        _syncSleepTicker();
    }
    final leveled = _grantExp(15);
    if (!leveled) {
      _showBubble(
        'Gluk gluk! ${potion.label} bikin full power! ✨',
        reaction: PetReaction.potion,
        durationSec: 3,
      );
    }
    notifyListeners();
    _scheduleSave(immediate: true);
    return true;
  }

  /// Game Room: Physics ball thrown/bounced reward (throttled cleanly).
  void onBallPlayed() {
    if (_state.isSleeping) return;
    final now = DateTime.now();
    if (_lastBallAt != null && now.difference(_lastBallAt!).inMilliseconds < 2400) {
      return;
    }
    _lastBallAt = now;
    final luckyCoin = _rng.nextInt(3) == 0 ? 1 : 0;
    _state = _state.copyWith(
      mood: (_state.mood + 3.5).clamp(ZunifyPetState.minSafeStat, 100.0),
      energy: (_state.energy - 0.6).clamp(ZunifyPetState.minSafeStat, 100.0),
      notes: _state.notes + luckyCoin,
    );
    _grantExp(2);
    if (luckyCoin > 0 && _activeReaction == PetReaction.none) {
      _showBubble('Yey lempar lagi! (+1 ♪) ⚽', reaction: PetReaction.play, durationSec: 2);
    }
    notifyListeners();
    _scheduleSave();
  }

  /// Records mini-game result, updates High Score, awards coins & EXP, and applies light Pou energy/hunger loop!
  MiniGameReward completeMiniGame({
    required String gameId,
    required int score,
    int bonusCoins = 0,
  }) {
    _checkDailyStreak();
    final safeScore = score.clamp(0, 999999);
    int prevBest = switch (gameId) {
      'food_drop' => _state.highScoreFoodDrop,
      'sky_jump' => _state.highScoreSkyJump,
      'bubble_pop' => _state.highScoreBubblePop,
      _ => _state.highScoreMemoryBeat,
    };
    final isNewBest = safeScore > prevBest && safeScore > 0;
    final bestScore = isNewBest ? safeScore : prevBest;

    final int scoreCoins = switch (gameId) {
      'food_drop' => (safeScore ~/ 2) + bonusCoins,
      'sky_jump' => (safeScore ~/ 18) + bonusCoins,
      'bubble_pop' => (safeScore ~/ 3) + bonusCoins,
      _ => safeScore * 4 + bonusCoins,
    };
    final coinsEarned = scoreCoins.clamp(2, 220) + (isNewBest ? 12 : 0);
    final expEarned = (8 +
            safeScore ~/
                (gameId == 'sky_jump'
                    ? 20
                    : (gameId == 'bubble_pop' ? 3 : 2)))
        .clamp(8, 140);

    _state = _state.copyWith(
      notes: _state.notes + coinsEarned,
      mood: (_state.mood + 22.0).clamp(ZunifyPetState.minSafeStat, 100.0),
      energy: (_state.energy - 8.0).clamp(ZunifyPetState.minSafeStat, 100.0),
      hunger: (_state.hunger - 5.0).clamp(ZunifyPetState.minSafeStat, 100.0),
      cleanliness:
          (_state.cleanliness - 4.0).clamp(ZunifyPetState.minSafeStat, 100.0),
      isSleeping: false,
      highScoreFoodDrop: gameId == 'food_drop' ? bestScore : null,
      highScoreSkyJump: gameId == 'sky_jump' ? bestScore : null,
      highScoreMemoryBeat: gameId == 'memory_beat' ? bestScore : null,
      highScoreBubblePop: gameId == 'bubble_pop' ? bestScore : null,
      lastDecayMs: DateTime.now().millisecondsSinceEpoch,
    );
    _syncSleepTicker();

    final leveledUp = _grantExp(expEarned, showLevelBubble: false);
    _showBubble(
      isNewBest
          ? 'REKOR BARU! +$coinsEarned ♪ 🏆'
          : 'Seru banget! Dapat +$coinsEarned ♪ 🎮',
      reaction: leveledUp ? PetReaction.levelUp : PetReaction.play,
      durationSec: 4,
    );
    notifyListeners();
    _scheduleSave(immediate: true);

    return MiniGameReward(
      score: safeScore,
      bestScore: bestScore,
      isNewBest: isNewBest,
      coinsEarned: coinsEarned,
      expEarned: expEarned,
      leveledUp: leveledUp,
    );
  }

  // ===========================================================================
  // CLOSET & CUSTOMIZATION
  // ===========================================================================
  bool unlockOrEquipAccessory(PetAccessory acc) {
    if (_state.isAccessoryUnlocked(acc)) {
      _state = _state.copyWith(equippedAccessory: acc);
      _showBubble(
        acc == PetAccessory.none ? 'Gaya natural~' : 'Pakai ${acc.label}! ✨',
        reaction: PetReaction.equip,
        durationSec: 2,
      );
      notifyListeners();
      _scheduleSave(immediate: true);
      return true;
    }
    if (_state.notes < acc.costNotes) {
      _showBubble(
        'Kurang ${acc.costNotes - _state.notes} ♪ buat ${acc.label}!',
        reaction: PetReaction.none,
        durationSec: 3,
      );
      notifyListeners();
      return false;
    }
    final next = Set<String>.from(_state.unlockedAccessories)..add(acc.id);
    _state = _state.copyWith(
      notes: _state.notes - acc.costNotes,
      unlockedAccessories: next,
      equippedAccessory: acc,
    );
    _grantExp(12);
    _showBubble('Yeay! ${acc.label} berhasil dibeli ✨', reaction: PetReaction.equip, durationSec: 3);
    notifyListeners();
    _scheduleSave(immediate: true);
    return true;
  }

  bool unlockOrEquipOutfit(PetOutfit outfit) {
    if (_state.isOutfitUnlocked(outfit)) {
      _state = _state.copyWith(equippedOutfit: outfit);
      _showBubble(
        outfit == PetOutfit.none ? 'Lepas baju~' : 'Keren pakai ${outfit.label}! 👕',
        reaction: PetReaction.equip,
        durationSec: 2,
      );
      notifyListeners();
      _scheduleSave(immediate: true);
      return true;
    }
    if (_state.notes < outfit.costNotes) {
      _showBubble(
        'Kurang ${outfit.costNotes - _state.notes} ♪ buat ${outfit.label}!',
        reaction: PetReaction.none,
        durationSec: 3,
      );
      notifyListeners();
      return false;
    }
    final next = Set<String>.from(_state.unlockedOutfits)..add(outfit.id);
    _state = _state.copyWith(
      notes: _state.notes - outfit.costNotes,
      unlockedOutfits: next,
      equippedOutfit: outfit,
    );
    _grantExp(14);
    _showBubble('Baju baru ${outfit.label}! 👕✨', reaction: PetReaction.equip, durationSec: 3);
    notifyListeners();
    _scheduleSave(immediate: true);
    return true;
  }

  bool unlockOrEquipWallpaper(PetWallpaper wp) {
    if (_state.isWallpaperUnlocked(wp)) {
      _state = _state.copyWith(equippedWallpaper: wp);
      _showBubble('Suasana ${wp.label}! 🏠', reaction: PetReaction.equip, durationSec: 2);
      notifyListeners();
      _scheduleSave(immediate: true);
      return true;
    }
    if (_state.notes < wp.costNotes) {
      _showBubble(
        'Kurang ${wp.costNotes - _state.notes} ♪ buat ${wp.label}!',
        reaction: PetReaction.none,
        durationSec: 3,
      );
      notifyListeners();
      return false;
    }
    final next = Set<String>.from(_state.unlockedWallpapers)..add(wp.id);
    _state = _state.copyWith(
      notes: _state.notes - wp.costNotes,
      unlockedWallpapers: next,
      equippedWallpaper: wp,
    );
    _grantExp(14);
    _showBubble('Wallpaper ${wp.label} terpasang! ✨', reaction: PetReaction.equip, durationSec: 3);
    notifyListeners();
    _scheduleSave(immediate: true);
    return true;
  }

  void setSpecies(PetSpecies species) {
    if (_state.species == species) return;
    final oldDefault = _state.species.defaultName;
    final nextName =
        _state.name == oldDefault ? species.defaultName : _state.name;
    _state = _state.copyWith(species: species, name: nextName);
    _showBubble(
      'Halo! Aku $nextName si ${species.speciesLabel} ♪',
      reaction: PetReaction.pat,
      durationSec: 3,
    );
    notifyListeners();
    _scheduleSave(immediate: true);
  }

  void renamePet(String newName) {
    final cleaned = newName.trim();
    if (cleaned.isEmpty) return;
    final safe =
        cleaned.length > 18 ? cleaned.substring(0, 18).trim() : cleaned;
    _state = _state.copyWith(name: safe);
    _showBubble('Sekarang namaku $safe! ♪', reaction: PetReaction.pat, durationSec: 3);
    notifyListeners();
    _scheduleSave(immediate: true);
  }

  void setShowOnHome(bool visible) {
    if (_state.showOnHome == visible) return;
    _state = _state.copyWith(showOnHome: visible);
    notifyListeners();
    _scheduleSave(immediate: true);
  }

  void setShowOnDock(bool visible) {
    if (_state.showOnDock == visible) return;
    _state = _state.copyWith(showOnDock: visible);
    notifyListeners();
    _scheduleSave(immediate: true);
  }

  void _showBubble(
    String text, {
    required PetReaction reaction,
    int durationSec = 3,
  }) {
    _bubbleMessage = text;
    _activeReaction = reaction;
    _reactionTimer?.cancel();
    _reactionTimer = Timer(Duration(seconds: durationSec), () {
      _bubbleMessage = null;
      _activeReaction = PetReaction.none;
      notifyListeners();
    });
  }

  void _scheduleSave({bool immediate = false}) {
    _saveDebounceTimer?.cancel();
    if (immediate) {
      unawaited(_persistNow());
    } else {
      _saveDebounceTimer = Timer(const Duration(seconds: 2), () {
        unawaited(_persistNow());
      });
    }
  }

  Future<void> _persistNow() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, jsonEncode(_state.toJson()));
    } catch (_) {}
  }

  @override
  void dispose() {
    _reactionTimer?.cancel();
    _saveDebounceTimer?.cancel();
    _sleepTicker?.cancel();
    super.dispose();
  }
}
