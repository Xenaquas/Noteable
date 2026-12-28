import '../../core/constants/app_tokens.dart';
import '../../core/services/workspace_access.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsLocalSource {
  static const _keyThemeMode = 'theme_mode';
  static const _keyLocale = 'locale';
  static const _keyFontFamily = 'font_family';
  static const _keyFontSizeScale = 'font_size_scale';
  static const _keyBiometric = 'biometric_enabled';
  static const _keyAutoLock = 'auto_lock_minutes';
  static const _keyCanvasColor = 'canvas_color';
  static const _keyTextColor = 'text_color';
  static const _keyHighlightColor = 'highlight_color';
  static const _keyUseDynamicColor = 'use_dynamic_color';
  static const _keyKeepScreenOn = 'keep_screen_on';

  final SharedPreferences _prefs;

  SettingsLocalSource(this._prefs);

  ThemeMode getThemeMode() {
    final index = _prefs.getInt(_keyThemeMode);
    if (index == null) return ThemeMode.system;
    return ThemeMode.values[index];
  }

  Future<void> setThemeMode(ThemeMode mode) =>
      WorkspaceAccess.run(() => _prefs.setInt(_keyThemeMode, mode.index));

  Locale getLocale() {
    final code = _prefs.getString(_keyLocale);
    if (code == null) return const Locale('en');
    return Locale(code);
  }

  Future<void> setLocale(Locale locale) => WorkspaceAccess.run(
    () => _prefs.setString(_keyLocale, locale.languageCode),
  );

  String getFontFamily() =>
      _prefs.getString(_keyFontFamily) ?? AppTypography.uiSans;

  Future<void> setFontFamily(String family) =>
      WorkspaceAccess.run(() => _prefs.setString(_keyFontFamily, family));

  double getFontSizeScale() => _prefs.getDouble(_keyFontSizeScale) ?? 1.0;

  Future<void> setFontSizeScale(double scale) =>
      WorkspaceAccess.run(() => _prefs.setDouble(_keyFontSizeScale, scale));

  bool getBiometricEnabled() => _prefs.getBool(_keyBiometric) ?? false;

  Future<void> setBiometricEnabled(bool enabled) =>
      WorkspaceAccess.run(() => _prefs.setBool(_keyBiometric, enabled));

  int getAutoLockMinutes() => _prefs.getInt(_keyAutoLock) ?? 5;

  Future<void> setAutoLockMinutes(int minutes) =>
      WorkspaceAccess.run(() => _prefs.setInt(_keyAutoLock, minutes));

  Color? getCanvasColor() {
    final val = _prefs.getInt(_keyCanvasColor);
    return val == null ? null : Color(val);
  }

  Future<void> setCanvasColor(Color color) => WorkspaceAccess.run(
    () => _prefs.setInt(_keyCanvasColor, color.toARGB32()),
  );

  Color? getTextColor() {
    final val = _prefs.getInt(_keyTextColor);
    return val == null ? null : Color(val);
  }

  Future<void> setTextColor(Color color) =>
      WorkspaceAccess.run(() => _prefs.setInt(_keyTextColor, color.toARGB32()));

  Color? getHighlightColor() {
    final val = _prefs.getInt(_keyHighlightColor);
    return val == null ? null : Color(val);
  }

  Future<void> setHighlightColor(Color color) => WorkspaceAccess.run(
    () => _prefs.setInt(_keyHighlightColor, color.toARGB32()),
  );

  Future<void> clearHighlightColor() =>
      WorkspaceAccess.run(() => _prefs.remove(_keyHighlightColor));

  /// Defaults to false so new installs use NoteHaven Quiet Journal (Warm Linen); opt-in via Settings.
  bool getUseDynamicColor() => _prefs.getBool(_keyUseDynamicColor) ?? false;

  Future<void> setUseDynamicColor(bool enabled) =>
      WorkspaceAccess.run(() => _prefs.setBool(_keyUseDynamicColor, enabled));

  bool getKeepScreenOn() => _prefs.getBool(_keyKeepScreenOn) ?? false;

  Future<void> setKeepScreenOn(bool value) =>
      WorkspaceAccess.run(() => _prefs.setBool(_keyKeepScreenOn, value));
}
