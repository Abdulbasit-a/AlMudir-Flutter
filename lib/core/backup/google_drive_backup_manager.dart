import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import '../crypto/backup_crypto.dart';
import '../models/models.dart';
import '../storage/admin_database.dart';
import '../storage/settings_repository.dart';

class GoogleDriveBackupManager {
  static const _driveScope = 'https://www.googleapis.com/auth/drive.file';
  static const _backupFolderName = 'AlMudirAdmin Backups';

  final AdminDatabase db;
  final SettingsRepository settingsRepo;
  final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: [_driveScope]);

  GoogleDriveBackupManager(this.db, this.settingsRepo);

  Future<GoogleSignInAccount?> getCurrentOrSilentAccount() async {
    final current = _googleSignIn.currentUser;
    if (current != null) return current;
    try {
      return await _googleSignIn.signInSilently();
    } catch (_) {
      return null;
    }
  }

  Future<GoogleSignInAccount?> signIn() async {
    final account = await _googleSignIn.signIn();
    if (account != null) {
      final cur = await settingsRepo.load();
      await settingsRepo.save(cur.copyWith(driveAccountEmail: account.email));
    }
    return account;
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    final cur = await settingsRepo.load();
    await settingsRepo.save(cur.copyWith(clearDriveAccount: true, autoBackupEnabled: false));
  }

  Future<Map<String, String>> _getAuthHeaders(GoogleSignInAccount account) async {
    return await account.authHeaders;
  }

  Future<String> _getOrCreateBackupFolder(Map<String, String> headers) async {
    final q = Uri.encodeQueryComponent(
      "name='$_backupFolderName' and mimeType='application/vnd.google-apps.folder' and trashed=false",
    );
    final listResp = await http.get(
      Uri.parse('https://www.googleapis.com/drive/v3/files?q=$q&fields=files(id,name)'),
      headers: headers,
    );
    if (listResp.statusCode < 200 || listResp.statusCode >= 300) {
      throw Exception('تعذّر الوصول إلى Google Drive (${listResp.statusCode}).');
    }
    final files = (jsonDecode(listResp.body)['files'] as List<dynamic>? ?? []);
    if (files.isNotEmpty) {
      return files.first['id'] as String;
    }

    final createResp = await http.post(
      Uri.parse('https://www.googleapis.com/drive/v3/files?fields=id'),
      headers: {
        ...headers,
        'Content-Type': 'application/json; charset=utf-8',
      },
      body: jsonEncode({
        'name': _backupFolderName,
        'mimeType': 'application/vnd.google-apps.folder',
      }),
    );
    if (createResp.statusCode < 200 || createResp.statusCode >= 300) {
      throw Exception('تعذّر إنشاء مجلد النسخ الاحتياطي (${createResp.statusCode}).');
    }
    return jsonDecode(createResp.body)['id'] as String;
  }

  Future<DriveBackupFile> uploadBackupNow({String? keyPassphrase, bool silentOnly = false}) async {
    final account = silentOnly ? await _googleSignIn.signInSilently() : await getCurrentOrSilentAccount();
    if (account == null) {
      throw Exception('يرجى تسجيل الدخول بحساب Google أولاً.');
    }
    final headers = await _getAuthHeaders(account);
    final folderId = await _getOrCreateBackupFolder(headers);
    final settings = await settingsRepo.load();

    String? encryptedKeyBundle;
    if (keyPassphrase != null && keyPassphrase.isNotEmpty && (settings.privateKeyBase64?.isNotEmpty ?? false)) {
      final rawKey = base64Decode(settings.privateKeyBase64!);
      encryptedKeyBundle = await BackupCrypto.encryptWithPassphrase(Uint8List.fromList(rawKey), keyPassphrase);
    }

    final now = DateTime.now();
    final payload = BackupPayload(
      version: 1,
      createdAtIso: now.toUtc().toIso8601String(),
      deviceModel: '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      locations: await db.getLocations(),
      workshops: await db.getRegisteredWorkshops(),
      requests: await db.getAllRequests(),
      appTitle: settings.appTitle,
      themeKey: settings.themeKey,
      showMascot: settings.showMascot,
      customWhatsAppTemplate: settings.customWhatsAppTemplate,
      encryptedPrivateKeyBundle: encryptedKeyBundle,
    );

    final stamp = '${now.year.toString().padLeft(4, '0')}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}'
        '${now.second.toString().padLeft(2, '0')}';
    final fileName = 'AlMudirAdmin_Backup_$stamp.json';
    final jsonContent = const JsonEncoder.withIndent('  ').convert(payload.toJson());

    const boundary = 'almudir_backup_boundary_7f3a';
    final metadata = jsonEncode({
      'name': fileName,
      'parents': [folderId],
    });
    final multipartBody = '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$metadata\r\n'
        '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$jsonContent\r\n'
        '--$boundary--';

    final uploadResp = await http.post(
      Uri.parse('https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&fields=id,name,modifiedTime,size'),
      headers: {
        ...headers,
        'Content-Type': 'multipart/related; boundary=$boundary',
      },
      body: utf8.encode(multipartBody),
    );

    if (uploadResp.statusCode < 200 || uploadResp.statusCode >= 300) {
      throw Exception('فشل رفع النسخة الاحتياطية (${uploadResp.statusCode}).');
    }

    final obj = jsonDecode(uploadResp.body) as Map<String, dynamic>;
    final uploaded = DriveBackupFile(
      id: obj['id'] as String,
      name: (obj['name'] as String?) ?? fileName,
      modifiedTime: (obj['modifiedTime'] as String?) ?? now.toUtc().toIso8601String(),
      sizeBytes: int.tryParse(obj['size']?.toString() ?? '') ?? jsonContent.length,
    );

    await settingsRepo.save(
      settings.copyWith(
        lastBackupIso: now.toUtc().toIso8601String(),
        lastBackupFileName: uploaded.name,
        driveAccountEmail: account.email,
      ),
    );
    return uploaded;
  }

  Future<List<DriveBackupFile>> listBackups() async {
    final account = await getCurrentOrSilentAccount();
    if (account == null) {
      throw Exception('يرجى تسجيل الدخول بحساب Google أولاً.');
    }
    final headers = await _getAuthHeaders(account);
    final folderId = await _getOrCreateBackupFolder(headers);

    final q = Uri.encodeQueryComponent("'$folderId' in parents and trashed=false");
    final resp = await http.get(
      Uri.parse('https://www.googleapis.com/drive/v3/files?q=$q&orderBy=modifiedTime%20desc&fields=files(id,name,modifiedTime,size)'),
      headers: headers,
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('تعذّر قراءة النسخ من Drive (${resp.statusCode}).');
    }

    final files = (jsonDecode(resp.body)['files'] as List<dynamic>? ?? []);
    return files.map((f) {
      final m = f as Map<String, dynamic>;
      return DriveBackupFile(
        id: m['id'] as String,
        name: (m['name'] as String?) ?? 'backup.json',
        modifiedTime: (m['modifiedTime'] as String?) ?? '',
        sizeBytes: int.tryParse(m['size']?.toString() ?? '') ?? 0,
      );
    }).toList();
  }

  Future<BackupPayload> downloadAndRestore(String fileId, {String? keyPassphrase}) async {
    final account = await getCurrentOrSilentAccount();
    if (account == null) {
      throw Exception('يرجى تسجيل الدخول بحساب Google أولاً.');
    }
    final headers = await _getAuthHeaders(account);
    final resp = await http.get(
      Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId?alt=media'),
      headers: headers,
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('فشل تنزيل النسخة الاحتياطية (${resp.statusCode}).');
    }

    final payload = BackupPayload.fromJson(jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>);
    await db.restoreFromBackup(payload);

    final cur = await settingsRepo.load();
    String? restoredKeyB64 = cur.privateKeyBase64;
    if ((payload.encryptedPrivateKeyBundle?.isNotEmpty ?? false) && (keyPassphrase?.isNotEmpty ?? false)) {
      final keyBytes = await BackupCrypto.decryptWithPassphrase(payload.encryptedPrivateKeyBundle!, keyPassphrase!);
      restoredKeyB64 = base64Encode(keyBytes);
    }

    await settingsRepo.save(
      cur.copyWith(
        appTitle: payload.appTitle,
        themeKey: payload.themeKey,
        showMascot: payload.showMascot,
        customWhatsAppTemplate: payload.customWhatsAppTemplate,
        clearCustomWhatsAppTemplate: payload.customWhatsAppTemplate == null,
        privateKeyBase64: restoredKeyB64,
      ),
    );
    return payload;
  }
}
