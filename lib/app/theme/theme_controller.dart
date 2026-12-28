import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends GetxService {
  static const _kThemeKey = 'eduflow_theme_mode';

  final Rx<ThemeMode> themeMode = ThemeMode.light.obs;
  SharedPreferences? _prefs;

  bool get isDarkMode => themeMode.value == ThemeMode.dark;

  Future<ThemeController> init() async {
    _prefs = await SharedPreferences.getInstance();
    final saved = _prefs?.getString(_kThemeKey);
    if (saved == 'dark') {
      themeMode.value = ThemeMode.dark;
    } else if (saved == 'system') {
      themeMode.value = ThemeMode.system;
    } else {
      themeMode.value = ThemeMode.light;
    }
    return this;
  }

  Future<void> toggleDayNight() async {
    final next = isDarkMode ? ThemeMode.light : ThemeMode.dark;
    await setThemeMode(next);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode.value = mode;
    Get.changeThemeMode(mode);
    final label = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    };
    await _prefs?.setString(_kThemeKey, label);
  }
}
