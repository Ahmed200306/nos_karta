import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/category_model.dart';

class StorageService {
  static const String _kPlayersKey = 'nos_karta_saved_players';
  static const String _kCategoriesKey = 'nos_karta_categories_v1';
  static const String _kSessionIdKey = 'nos_karta_session_id';
  static const String _kPlayerNameKey = 'nos_karta_my_name';
  static const String _kMutedKey = 'nos_karta_muted';

  static final StorageService instance = StorageService._();
  StorageService._();

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  Future<List<String>> getSavedPassPlayPlayers() async {
    await init();
    final list = _prefs!.getStringList(_kPlayersKey);
    if (list == null || list.isEmpty) {
      return ['أمين', 'ياسين', 'سارة', 'وليد'];
    }
    return list;
  }

  Future<void> savePassPlayPlayers(List<String> players) async {
    await init();
    await _prefs!.setStringList(_kPlayersKey, players);
  }

  Future<String> getOrCreateSessionId() async {
    await init();
    var id = _prefs!.getString(_kSessionIdKey);
    if (id == null || id.isEmpty) {
      final rnd = Random.secure();
      id = 'nk_${DateTime.now().millisecondsSinceEpoch}_${rnd.nextInt(999999)}';
      await _prefs!.setString(_kSessionIdKey, id);
    }
    return id;
  }

  Future<String> getSavedLanPlayerName() async {
    await init();
    return _prefs!.getString(_kPlayerNameKey) ?? '';
  }

  Future<void> saveLanPlayerName(String name) async {
    await init();
    await _prefs!.setString(_kPlayerNameKey, name.trim());
  }

  Future<bool> getIsMuted() async {
    await init();
    return _prefs!.getBool(_kMutedKey) ?? false;
  }

  Future<void> setIsMuted(bool muted) async {
    await init();
    await _prefs!.setBool(_kMutedKey, muted);
  }

  Future<List<WordCategory>> loadCategories() async {
    await init();
    final stored = _prefs!.getString(_kCategoriesKey);
    if (stored != null && stored.isNotEmpty) {
      try {
        final decoded = jsonDecode(stored) as List<dynamic>;
        return decoded
            .map((e) => WordCategory.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        // العودة للقاعدة الافتراضية في حال تلف البيانات
      }
    }
    final defaults = await _loadBuiltInCategories();
    await saveCategories(defaults);
    return defaults;
  }

  Future<List<WordCategory>> _loadBuiltInCategories() async {
    final raw = await rootBundle.loadString('assets/data/words_dz.json');
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final list = map['categories'] as List<dynamic>;
    return list
        .map((e) => WordCategory.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveCategories(List<WordCategory> categories) async {
    await init();
    final encoded = jsonEncode(categories.map((c) => c.toJson()).toList());
    await _prefs!.setString(_kCategoriesKey, encoded);
  }

  Future<List<WordCategory>> resetBuiltInCategories() async {
    final current = await loadCategories();
    final customOnly = current.where((c) => c.isCustom).toList();
    final defaults = await _loadBuiltInCategories();
    final merged = [...defaults, ...customOnly];
    await saveCategories(merged);
    return merged;
  }
}
