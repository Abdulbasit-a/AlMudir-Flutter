import 'package:workmanager/workmanager.dart';
import '../storage/admin_database.dart';
import '../storage/settings_repository.dart';
import 'google_drive_backup_manager.dart';

const String kAutoBackupTaskName = 'AlMudirAutoBackupTask';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      final settingsRepo = SettingsRepository();
      final settings = await settingsRepo.load();
      if (!settings.autoBackupEnabled) return true;
      final db = AdminDatabase();
      final manager = GoogleDriveBackupManager(db, settingsRepo);
      await manager.uploadBackupNow(silentOnly: true);
      return true;
    } catch (_) {
      return false;
    }
  });
}

class AutoBackupWorker {
  static Future<void> initialize() async {
    await Workmanager().initialize(callbackDispatcher, isInDebugMode: false);
  }

  static Future<void> schedule(bool enabled) async {
    if (enabled) {
      await Workmanager().registerPeriodicTask(
        kAutoBackupTaskName,
        kAutoBackupTaskName,
        frequency: const Duration(hours: 12),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingWorkPolicy.replace,
      );
    } else {
      await Workmanager().cancelByUniqueName(kAutoBackupTaskName);
    }
  }
}
