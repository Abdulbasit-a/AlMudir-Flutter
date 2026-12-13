import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

class SettingsRepository {
  static const _kPrivateKeyB64 = 'private_key_b64';
  static const _kPrivateKeyName = 'private_key_name';
  static const _kAppTitle = 'app_title';
  static const _kThemeKey = 'theme_key';
  static const _kShowMascot = 'show_mascot';
  static const _kWhatsappTemplate = 'whatsapp_template';
  static const _kAutoBackupEnabled = 'auto_backup_enabled';
  static const _kLastBackupIso = 'last_backup_iso';
  static const _kLastBackupFileName = 'last_backup_filename';
  static const _kDriveAccountEmail = 'drive_account_email';

  Future<AdminSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AdminSettings(
      privateKeyBase64: prefs.getString(_kPrivateKeyB64),
      privateKeyName: prefs.getString(_kPrivateKeyName),
      appTitle: prefs.getString(_kAppTitle) ?? 'لوحة الأدمن — المُدير',
      themeKey: prefs.getString(_kThemeKey) ?? 'classic',
      showMascot: prefs.getBool(_kShowMascot) ?? true,
      customWhatsAppTemplate: prefs.getString(_kWhatsappTemplate),
      autoBackupEnabled: prefs.getBool(_kAutoBackupEnabled) ?? false,
      lastBackupIso: prefs.getString(_kLastBackupIso),
      lastBackupFileName: prefs.getString(_kLastBackupFileName),
      driveAccountEmail: prefs.getString(_kDriveAccountEmail),
    );
  }

  Future<void> save(AdminSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    Future<void> setOrRemove(String key, String? value) async {
      if (value == null) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, value);
      }
    }

    await setOrRemove(_kPrivateKeyB64, settings.privateKeyBase64);
    await setOrRemove(_kPrivateKeyName, settings.privateKeyName);
    await prefs.setString(_kAppTitle, settings.appTitle);
    await prefs.setString(_kThemeKey, settings.themeKey);
    await prefs.setBool(_kShowMascot, settings.showMascot);
    await setOrRemove(_kWhatsappTemplate, settings.customWhatsAppTemplate);
    await prefs.setBool(_kAutoBackupEnabled, settings.autoBackupEnabled);
    await setOrRemove(_kLastBackupIso, settings.lastBackupIso);
    await setOrRemove(_kLastBackupFileName, settings.lastBackupFileName);
    await setOrRemove(_kDriveAccountEmail, settings.driveAccountEmail);
  }
}
