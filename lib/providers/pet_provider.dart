import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/pet_model.dart';

/// State manager for **Zunify Music Pet** (Music-Powered Anti-Death Tamagotchi).
/// - Earns EXP & Music Notes (♪) automatically from real music listening minutes.
/// - Safe anti-death floor (15%): even after months away, pet only gets sleepy/misses music.
/// - Zero-crash SharedPreferences persistence with corruption guard.
class PetProvider extends ChangeNotifier {
  static const String _prefKey = 'zunify_music_pet_state_v1';

  final Random _rng = Random();
  ZunifyPetState _state = const ZunifyPetState();
  PetReaction _activeReaction = PetReaction.none;
  String? _bubbleMessage;
  Timer? _reactionTimer;
  Timer? _saveDebounceTimer;
  DateTime? _lastPatAt;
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
    _applyGentleTimeDecay(showWelcomeIfAway: true);
    _loaded = true;
    notifyListeners();
    _scheduleSave(immediate: true);
  }

  /// Called when app returns to foreground so stats smoothly reflect elapsed time.
  void onAppResumed() {
    if (!_loaded) return;
    final changed = _applyGentleTimeDecay(showWelcomeIfAway: true);
    if (changed) {
      notifyListeners();
      _scheduleSave();
    }
  }

  bool _applyGentleTimeDecay({bool showWelcomeIfAway = false}) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (_state.lastDecayMs <= 0) {
      _state = _state.copyWith(lastDecayMs: nowMs);
      return true;
    }
    final elapsedMs = nowMs - _state.lastDecayMs;
    if (elapsedMs < 10 * 60 * 1000) return false; // < 10 min: ignore

    final hours = (elapsedMs / 3600000.0).clamp(0.0, 240.0);
    // Very gentle anti-stress decay; clamps cleanly at minSafeStat (15.0) — NEVER dies!
    final nextHunger = (_state.hunger - hours * 2.0)
        .clamp(ZunifyPetState.minSafeStat, 100.0);
    final nextMood = (_state.mood - hours * 1.4)
        .clamp(ZunifyPetState.minSafeStat, 100.0);

    _state = _state.copyWith(
      hunger: nextHunger,
      mood: nextMood,
      lastDecayMs: nowMs,
    );

    if (showWelcomeIfAway && hours >= 10.0) {
      _showBubble(
        'Kangen banget! Putar lagu yuk ♪',
        reaction: PetReaction.none,
        durationSec: 5,
      );
    }
    return true;
  }

  /// Checks & updates consecutive daily streak. Grants +15 ♪ daily bonus once per new day.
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

  /// Grants EXP & handles multi-level ups cleanly. Returns true if leveled up.
  bool _grantExp(int amount) {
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
        noteBonus += 20;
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
    if (leveledUp) {
      _showBubble(
        'Yey! Naik ke Lv.$lvl (+$noteBonus ♪)',
        reaction: PetReaction.levelUp,
        durationSec: 4,
      );
    }
    return leveledUp;
  }

  /// Hooked directly to `PlayerProvider` listening time!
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
      hunger: (_state.hunger - earnedMinutes * 0.6)
          .clamp(ZunifyPetState.minSafeStat, 100.0),
      lastDecayMs: DateTime.now().millisecondsSinceEpoch,
    );

    final leveledUp = earnedMinutes > 0 ? _grantExp(earnedMinutes * 10) : false;

    if (!leveledUp && streakBonus > 0) {
      _showBubble(
        'Streak ${_state.streakDays} hari! +$streakBonus ♪',
        reaction: PetReaction.pat,
        durationSec: 4,
      );
    }

    notifyListeners();
    _scheduleSave();
  }

  /// Gentle tap / pat interaction (with light reward cooldown so it's fun & balanced).
  void patPet({bool isPlaying = false}) {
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
            'Lagu ini cocok buat kita!',
            'Putar terus, jangan berhenti ♪',
            'Hehe enak banget dielus~',
            'Vibe-nya dapet banget ✨',
          ]
        : const [
            'Hehe makasih udah elus~',
            'Putar satu lagu yuk ♪',
            'Nyaman banget di sini ✨',
            'Halo! Siap nemenin kamu!',
            'Dengerin musik dapat Nada ♪',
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

  /// Feed pet a snack using earned Music Notes (♪). Returns true on success.
  bool feedSnack(PetSnack snack) {
    if (_state.notes < snack.costNotes) {
      _showBubble(
        'Butuh ${snack.costNotes} ♪ • dengerin lagu yuk!',
        reaction: PetReaction.none,
        durationSec: 3,
      );
      notifyListeners();
      return false;
    }

    _checkDailyStreak();
    _state = _state.copyWith(
      notes: _state.notes - snack.costNotes,
      hunger: (_state.hunger + snack.hungerGain)
          .clamp(ZunifyPetState.minSafeStat, 100.0),
      mood: (_state.mood + snack.moodGain)
          .clamp(ZunifyPetState.minSafeStat, 100.0),
      totalFeeds: _state.totalFeeds + 1,
      lastDecayMs: DateTime.now().millisecondsSinceEpoch,
    );

    final leveledUp = _grantExp(snack.expGain);
    if (!leveledUp) {
      _showBubble(
        'Nyam! ${snack.label} enak banget!',
        reaction: PetReaction.feed,
        durationSec: 3,
      );
    }
    notifyListeners();
    _scheduleSave(immediate: true);
    return true;
  }

  /// Unlock or equip an accessory using Music Notes (♪).
  bool unlockOrEquipAccessory(PetAccessory acc) {
    if (_state.isAccessoryUnlocked(acc)) {
      _state = _state.copyWith(equippedAccessory: acc);
      _showBubble(
        acc == PetAccessory.none
            ? 'Balik ke gaya natural~'
            : 'Keren kan pakai ${acc.label}? ✨',
        reaction: PetReaction.equip,
        durationSec: 3,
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

    final nextUnlocked = Set<String>.from(_state.unlockedAccessories)
      ..add(acc.id);
    _state = _state.copyWith(
      notes: _state.notes - acc.costNotes,
      unlockedAccessories: nextUnlocked,
      equippedAccessory: acc,
    );
    _grantExp(12);
    _showBubble(
      'Yeay! ${acc.label} berhasil dibuka ✨',
      reaction: PetReaction.equip,
      durationSec: 4,
    );
    notifyListeners();
    _scheduleSave(immediate: true);
    return true;
  }

  void setSpecies(PetSpecies species) {
    if (_state.species == species) return;
    // If user hasn't set a custom name (still matches old species default), update smoothly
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
    _showBubble(
      'Sekarang namaku $safe! ♪',
      reaction: PetReaction.pat,
      durationSec: 3,
    );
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
    super.dispose();
  }
}
