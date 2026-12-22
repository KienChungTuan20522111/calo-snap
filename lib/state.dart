import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'db.dart';
import 'models.dart';
import 'services/widget_service.dart';
import 'utils/nutrition.dart';

/// Default Gemini model (multimodal, fast & cheap). Can be changed in Settings.
const String kDefaultGeminiModel = 'gemini-3.8-flash';

/// Global app state: settings, profile and a data revision counter that
/// screens watch to reload from SQLite whenever data changes.
class AppState extends ChangeNotifier {
  late SharedPreferences _prefs;

  String languageCode = 'vi';
  ThemeMode themeMode = ThemeMode.system;
  String geminiApiKey = '';
  String geminiModel = kDefaultGeminiModel;
  bool quickAutoSave = false;
  UserProfile? profile;
  double? latestWeight;
  String? driveEmail;
  int? lastDriveSync;

  /// Incremented each time diary/weight data changes.
  int revision = 0;

  bool get onboarded => profile != null;

  double get currentWeight => latestWeight ?? profile?.startWeightKg ?? 70;

  int get dailyGoal =>
      profile == null ? 2000 : calorieGoal(profile!, currentWeight);

  MacroGoals get macros => profile == null
      ? const MacroGoals(150, 200, 67)
      : macroGoals(profile!, dailyGoal);

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    languageCode = _prefs.getString('lang') ?? _systemLang();
    themeMode = ThemeMode.values[_prefs.getInt('theme') ?? 0];
    geminiApiKey = _prefs.getString('geminiKey') ?? '';
    geminiModel = _prefs.getString('geminiModel') ?? kDefaultGeminiModel;
    quickAutoSave = _prefs.getBool('quickAutoSave') ?? false;
    driveEmail = _prefs.getString('driveEmail');
    lastDriveSync = _prefs.getInt('lastDriveSync');
    final p = _prefs.getString('profile');
    if (p != null) profile = UserProfile.fromJson(jsonDecode(p));
    latestWeight = (await AppDatabase.instance.latestWeight())?.weightKg;
    await WidgetService.instance.syncToday(this);
  }

  String _systemLang() {
    final l = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return l == 'vi' ? 'vi' : 'en';
  }

  Future<void> setLanguage(String code) async {
    languageCode = code;
    await _prefs.setString('lang', code);
    notifyListeners();
    await WidgetService.instance.syncToday(this);
  }

  Future<void> setTheme(ThemeMode m) async {
    themeMode = m;
    await _prefs.setInt('theme', m.index);
    notifyListeners();
  }

  Future<void> setQuickAutoSave(bool v) async {
    quickAutoSave = v;
    await _prefs.setBool('quickAutoSave', v);
    notifyListeners();
  }

  Future<void> setGemini({required String key, required String model}) async {
    geminiApiKey = key.trim();
    geminiModel = model.trim().isEmpty ? kDefaultGeminiModel : model.trim();
    await _prefs.setString('geminiKey', geminiApiKey);
    await _prefs.setString('geminiModel', geminiModel);
    notifyListeners();
  }

  Future<void> saveProfile(UserProfile p, {bool touch = true}) async {
    if (touch) p.updatedAt = DateTime.now().millisecondsSinceEpoch;
    profile = p;
    await _prefs.setString('profile', jsonEncode(p.toJson()));
    notifyListeners();
    await WidgetService.instance.syncToday(this);
  }

  Future<void> setDriveInfo({String? email, int? lastSync}) async {
    driveEmail = email;
    if (email == null) {
      await _prefs.remove('driveEmail');
    } else {
      await _prefs.setString('driveEmail', email);
    }
    if (lastSync != null) {
      lastDriveSync = lastSync;
      await _prefs.setInt('lastDriveSync', lastSync);
    }
    notifyListeners();
  }

  /// Call after any diary / weight change.
  Future<void> dataChanged() async {
    latestWeight = (await AppDatabase.instance.latestWeight())?.weightKg;
    revision++;
    notifyListeners();
    await WidgetService.instance.syncToday(this);
  }
}
