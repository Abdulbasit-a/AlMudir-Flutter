import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/backup/auto_backup_worker.dart';
import '../../core/backup/google_drive_backup_manager.dart';
import '../../core/crypto/ed25519_license_signer.dart';
import '../../core/models/models.dart';
import '../../core/parsing/whatsapp_message_parser.dart';
import '../../core/storage/admin_database.dart';
import '../../core/storage/settings_repository.dart';
import '../theme/app_theme.dart';

enum AppTab { requests, workshops, settingsAndBackup }

class AppController extends ChangeNotifier {
  static const defaultWhatsAppTemplate =
      'السلام عليكم، تم تفعيل اشتراككم لورشة ({WorkshopName}) في برنامج المُدير بنجاح ✅\n'
      'الباقة: {Plan}\n'
      'تاريخ الانتهاء: {Expiry}\n'
      'كود الترخيص:\n{License}';

  final AdminDatabase db = AdminDatabase();
  final SettingsRepository settingsRepo = SettingsRepository();
  late final GoogleDriveBackupManager driveManager = GoogleDriveBackupManager(db, settingsRepo);

  AppTab activeTab = AppTab.requests;
  bool requestSubTabPendingOnly = true;
  List<SubscriptionRequest> requests = [];
  List<WorkshopSummary> workshops = [];
  List<Workshop> registeredWorkshops = [];
  List<String> locations = [];
  String searchQuery = '';
  String selectedLocationFilter = 'كل المواقع';
  String selectedPlanFilter = 'كل الباقات';
  AdminSettings settings = const AdminSettings();
  bool hasValidKey = false;
  String publicKeyFingerprint = '';
  int pendingCount = 0;
  int workshopsCount = 0;
  int activeCount = 0;
  int expiringSoonCount = 0;
  String totalRevenueFormatted = '0';
  String? driveAccountEmail;
  List<DriveBackupFile> driveBackups = [];
  bool isBusy = false;
  String? statusMessage;

  Future<void> init() async {
    await db.seedSampleDataIfEmpty();
    await reloadAll();
  }

  Future<void> reloadAll() async {
    final loadedSettings = await settingsRepo.load();
    final allReqs = await db.getAllRequests();
    final summaries = await db.getWorkshopSummaries();
    final registered = await db.getRegisteredWorkshops();
    final locs = await db.getLocations();

    var validKey = false;
    var fp = '';
    if (loadedSettings.privateKeyBase64 != null && loadedSettings.privateKeyBase64!.isNotEmpty) {
      try {
        final raw = base64Decode(loadedSettings.privateKeyBase64!);
        final res = await Ed25519LicenseSigner.validateKeyBytes(Uint8List.fromList(raw));
        validKey = true;
        fp = res.fingerprint;
      } catch (_) {}
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var active = 0;
    var expiringSoon = 0;
    for (final w in summaries) {
      if (w.hasLifetimeLicense) {
        active++;
      } else if (w.lastExpiresOn != null && w.lastExpiresOn!.isNotEmpty) {
        final exp = DateTime.tryParse(w.lastExpiresOn!);
        if (exp != null && !exp.isBefore(today)) {
          active++;
          if (exp.difference(today).inDays <= 7) expiringSoon++;
        }
      }
    }

    final totalRev = allReqs
        .where((r) => r.status == RequestStatus.approved)
        .fold<double>(0, (sum, r) => sum + r.amount);

    final signedIn = await driveManager.getCurrentOrSilentAccount();

    settings = loadedSettings;
    requests = allReqs;
    workshops = summaries;
    registeredWorkshops = registered;
    locations = locs;
    hasValidKey = validKey;
    publicKeyFingerprint = fp;
    pendingCount = allReqs.where((r) => r.status == RequestStatus.pending).length;
    workshopsCount = summaries.length;
    activeCount = active;
    expiringSoonCount = expiringSoon;
    totalRevenueFormatted = formatNumber(totalRev);
    driveAccountEmail = signedIn?.email ?? loadedSettings.driveAccountEmail;
    notifyListeners();
  }

  String formatNumber(num value) {
    final s = value.round().toString();
    return s.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
  }

  void setTab(AppTab tab) {
    activeTab = tab;
    notifyListeners();
  }

  void setPendingOnly(bool pendingOnly) {
    requestSubTabPendingOnly = pendingOnly;
    notifyListeners();
  }

  void setSearchQuery(String q) {
    searchQuery = q;
    notifyListeners();
  }

  void setLocationFilter(String loc) {
    selectedLocationFilter = loc;
    notifyListeners();
  }

  void setPlanFilter(String plan) {
    selectedPlanFilter = plan;
    notifyListeners();
  }

  void clearMessage() {
    statusMessage = null;
    notifyListeners();
  }

  Future<void> saveRequest({
    String? editingId,
    required String workshopName,
    required String planCode,
    required double amount,
    int? customDays,
    String? customDurationUnit,
    required String paymentCode,
    required String hwid,
  }) async {
    final normCode = WhatsAppMessageParser.normalizePaymentCode(paymentCode);
    final normHwid = WhatsAppMessageParser.normalizeHwid(hwid);
    if (normHwid == null) throw Exception('رقم الجهاز غير صالح.');
    if (await db.existsPair(normCode, normHwid, excludeId: editingId)) {
      throw Exception('هذا الطلب مسجّل مسبقًا.');
    }

    if (editingId != null) {
      final existing = requests.firstWhere((r) => r.id == editingId);
      await db.updateRequest(
        existing.copyWith(
          workshopName: workshopName.trim(),
          planCode: planCode,
          amount: amount,
          customDays: customDays,
          customDurationUnit: customDurationUnit,
          paymentCode: normCode,
          hwid: normHwid,
        ),
      );
    } else {
      await db.addRequest(
        SubscriptionRequest(
          id: AdminDatabase.generateUuid(),
          workshopName: workshopName.trim(),
          planCode: planCode,
          amount: amount,
          customDays: customDays,
          customDurationUnit: customDurationUnit,
          paymentCode: normCode,
          hwid: normHwid,
          createdAtIso: DateTime.now().toUtc().toIso8601String(),
          statusCode: RequestStatus.pending.code,
        ),
      );
    }
    await reloadAll();
  }

  Future<SubscriptionRequest> approveRequest(SubscriptionRequest req) async {
    final curSettings = await settingsRepo.load();
    final keyB64 = curSettings.privateKeyBase64;
    if (keyB64 == null || keyB64.isEmpty) {
      throw Exception('لم يُحدَّد المفتاح الخاص بعد.');
    }
    final raw = Uint8List.fromList(base64Decode(keyB64));
    final seed = Ed25519LicenseSigner.parsePrivateSeed(raw);

    final plan = PlanCatalog.findByCode(req.planCode) ?? PlanCatalog.monthly;
    final now = DateTime.now();
    final issuedDateStr =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    String? expiresOn;
    int? expiresAtExactSec;
    String? expiresDisplayOverride;

    if (plan.isLifetime) {
      expiresOn = null;
    } else if (plan.isCustom && req.customDays != null && (req.customDurationUnit == 'hours' || req.customDurationUnit == 'minutes')) {
      final exactDt = req.customDurationUnit == 'hours'
          ? now.add(Duration(hours: req.customDays!))
          : now.add(Duration(minutes: req.customDays!));
      expiresAtExactSec = exactDt.toUtc().millisecondsSinceEpoch ~/ 1000;
      expiresOn =
          '${exactDt.year.toString().padLeft(4, '0')}-${exactDt.month.toString().padLeft(2, '0')}-${exactDt.day.toString().padLeft(2, '0')}';
      expiresDisplayOverride =
          '$expiresOn ${exactDt.hour.toString().padLeft(2, '0')}:${exactDt.minute.toString().padLeft(2, '0')}';
    } else {
      final days = req.customDays ?? plan.days;
      final expDate = DateTime(now.year, now.month, now.day).add(Duration(days: days));
      expiresOn =
          '${expDate.year.toString().padLeft(4, '0')}-${expDate.month.toString().padLeft(2, '0')}-${expDate.day.toString().padLeft(2, '0')}';
    }

    final licenseData = LicenseData(
      workshopName: req.workshopName,
      hwid: req.hwid,
      planCode: plan.code,
      issuedAtEpochSec: now.toUtc().millisecondsSinceEpoch ~/ 1000,
      issuedDateStr: issuedDateStr,
      expiresOnDateStr: expiresOn,
      licenseId: Ed25519LicenseSigner.generateLicenseId(),
      expiresAtExactEpochSec: expiresAtExactSec,
      expiresDisplayOverride: expiresDisplayOverride,
    );

    final licenseText = await Ed25519LicenseSigner.signWithSeed(licenseData, seed);
    await db.approveRequest(req.id, now.toUtc().toIso8601String(), expiresOn, licenseText);
    await reloadAll();
    return requests.firstWhere((r) => r.id == req.id);
  }

  Future<void> rejectRequest(SubscriptionRequest req) async {
    await db.rejectRequest(req.id, DateTime.now().toUtc().toIso8601String());
    await reloadAll();
  }

  Future<void> deleteRequest(SubscriptionRequest req) async {
    await db.deleteRequest(req.id);
    await reloadAll();
  }

  Future<void> saveWorkshop({
    String? existingId,
    required String name,
    required String phone,
    required String location,
    required String hwid,
    String? notes,
  }) async {
    final normHwid = WhatsAppMessageParser.normalizeHwid(hwid);
    if (normHwid == null) throw Exception('رقم الجهاز غير صالح.');
    await db.upsertWorkshop(
      Workshop(
        id: existingId ?? AdminDatabase.generateUuid(),
        name: name.trim(),
        phone: WhatsAppMessageParser.normalizeDigits(phone).trim(),
        location: location.trim(),
        hwid: normHwid,
        notes: (notes?.trim().isEmpty ?? true) ? null : notes!.trim(),
        createdAtIso: DateTime.now().toUtc().toIso8601String(),
      ),
    );
    await reloadAll();
  }

  Future<void> deleteWorkshop(String hwid) async {
    await db.deleteWorkshop(hwid);
    await reloadAll();
  }

  Future<void> addLocation(String name) async {
    await db.addLocation(name);
    await reloadAll();
  }

  Future<void> deleteLocation(String name) async {
    await db.deleteLocation(name);
    await reloadAll();
  }

  Future<void> importPrivateKeyBytes(Uint8List bytes, String? fileName) async {
    try {
      final res = await Ed25519LicenseSigner.validateKeyBytes(bytes);
      final cur = await settingsRepo.load();
      await settingsRepo.save(
        cur.copyWith(
          privateKeyBase64: base64Encode(res.seed),
          privateKeyName: fileName ?? 'private.key',
        ),
      );
      await reloadAll();
      statusMessage = 'تم حفظ المفتاح الخاص بنجاح (البصمة: ${res.fingerprint.substring(0, 14)}...)';
      notifyListeners();
    } catch (e) {
      statusMessage = 'خطأ في المفتاح: $e';
      notifyListeners();
    }
  }

  Future<void> saveCustomization({
    required String appTitle,
    required String themeKey,
    required bool showMascot,
    String? template,
  }) async {
    final cur = await settingsRepo.load();
    await settingsRepo.save(
      cur.copyWith(
        appTitle: appTitle.trim().isEmpty ? 'لوحة الأدمن — المُدير' : appTitle.trim(),
        themeKey: themeKey,
        showMascot: showMascot,
        customWhatsAppTemplate: (template?.trim().isEmpty ?? true) ? null : template!.trim(),
        clearCustomWhatsAppTemplate: template?.trim().isEmpty ?? true,
      ),
    );
    await reloadAll();
    statusMessage = 'تم حفظ التخصيص.';
    notifyListeners();
  }

  Future<void> toggleAutoBackup(bool enabled) async {
    final cur = await settingsRepo.load();
    await settingsRepo.save(cur.copyWith(autoBackupEnabled: enabled));
    await AutoBackupWorker.schedule(enabled);
    await reloadAll();
  }

  Future<void> signInDrive() async {
    isBusy = true;
    notifyListeners();
    try {
      final account = await driveManager.signIn();
      isBusy = false;
      if (account != null) {
        await reloadAll();
        await refreshDriveBackups();
        statusMessage = 'تم ربط حساب Google Drive: ${account.email}';
      } else {
        statusMessage = 'تم إلغاء تسجيل الدخول.';
      }
    } catch (e) {
      isBusy = false;
      statusMessage = 'تعذّر ربط Google Drive: $e';
    }
    notifyListeners();
  }

  Future<void> signOutDrive() async {
    await driveManager.signOut();
    await AutoBackupWorker.schedule(false);
    driveBackups = [];
    await reloadAll();
    statusMessage = 'تم تسجيل الخروج من Google Drive.';
    notifyListeners();
  }

  Future<void> backupToDriveNow({String? keyPassphrase}) async {
    isBusy = true;
    notifyListeners();
    try {
      final file = await driveManager.uploadBackupNow(keyPassphrase: keyPassphrase);
      await reloadAll();
      await refreshDriveBackups();
      statusMessage = 'تم رفع النسخة الاحتياطية إلى Drive: ${file.name}';
    } catch (e) {
      statusMessage = 'فشل النسخ الاحتياطي: $e';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  Future<void> refreshDriveBackups() async {
    isBusy = true;
    notifyListeners();
    try {
      driveBackups = await driveManager.listBackups();
    } catch (e) {
      statusMessage = 'تعذّر جلب النسخ من Drive: $e';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  Future<void> restoreFromDrive(String fileId, {String? keyPassphrase}) async {
    isBusy = true;
    notifyListeners();
    try {
      final payload = await driveManager.downloadAndRestore(fileId, keyPassphrase: keyPassphrase);
      await reloadAll();
      statusMessage = 'تمت الاستعادة بنجاح (${payload.workshops.length} ورشة، ${payload.requests.length} طلب).';
    } catch (e) {
      statusMessage = 'فشل الاستعادة: $e';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  Future<void> shareLicenseKey(SubscriptionRequest req) async {
    final license = req.licenseText;
    if (license == null || license.isEmpty) {
      statusMessage = 'لا يوجد ملف ترخيص متاح للمشاركة.';
      notifyListeners();
      return;
    }
    final dir = await getTemporaryDirectory();
    final safeName = req.workshopName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    final datePart = req.expiresOn ?? 'lifetime';
    final file = File(p.join(dir.path, 'AlMudir-$safeName-$datePart.key'));
    await file.writeAsString(license, flush: true);
    await Share.shareXFiles([XFile(file.path)], text: 'ملف ترخيص ورشة ${req.workshopName}');
  }

  Future<void> exportAndShareCsv() async {
    final dir = await getTemporaryDirectory();
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final file = File(p.join(dir.path, 'AlMudir-Workshops-$dateStr.csv'));
    final sb = StringBuffer('\uFEFF');
    sb.writeln('اسم الورشة,الموقع,الهاتف,رقم الجهاز,تاريخ الانتهاء,إجمالي المدفوع,عدد الاشتراكات');
    for (final w in workshops) {
      final cols = [
        w.workshopName,
        w.location,
        w.phone,
        w.hwid,
        w.hasLifetimeLicense ? 'مدى الحياة' : (w.lastExpiresOn ?? '—'),
        w.totalPaid.toInt().toString(),
        w.approvedCount.toString(),
      ];
      sb.writeln(cols.map((c) => '"${c.replaceAll('"', '""')}"').join(','));
    }
    await file.writeAsString(sb.toString(), encoding: utf8, flush: true);
    await Share.shareXFiles([XFile(file.path)], text: 'تقرير الورش - المُدير');
  }

  String formatWhatsAppActivation(SubscriptionRequest req) {
    final tpl = (settings.customWhatsAppTemplate?.trim().isNotEmpty ?? false)
        ? settings.customWhatsAppTemplate!
        : defaultWhatsAppTemplate;
    final expiry = req.expiresOn ?? 'مدى الحياة';
    return tpl
        .replaceAll('{WorkshopName}', req.workshopName)
        .replaceAll('{Plan}', req.planLabel)
        .replaceAll('{Expiry}', expiry)
        .replaceAll('{License}', req.licenseText ?? '');
  }

  int currentBarColorHex() {
    for (final t in availableThemes) {
      if (t.key == settings.themeKey) return t.barColorHex;
    }
    return 0xFF03225B;
  }
}
