import 'dart:math';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/models.dart';

class AdminDatabase {
  static const _dbName = 'almudir_admin.db';
  static const _dbVersion = 1;

  static Database? _instance;

  Future<Database> get database async {
    if (_instance != null) return _instance!;
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, _dbName);
    _instance = await openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS Requests (
            Id TEXT PRIMARY KEY,
            WorkshopName TEXT NOT NULL,
            PlanCode TEXT NOT NULL,
            Amount REAL NOT NULL,
            CustomDays INTEGER,
            CustomDurationUnit TEXT,
            PaymentCode TEXT NOT NULL,
            Hwid TEXT NOT NULL,
            CreatedAt TEXT NOT NULL,
            Status INTEGER NOT NULL,
            DecidedAt TEXT,
            ExpiresOn TEXT,
            LicenseText TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS Workshops (
            Id TEXT PRIMARY KEY,
            Name TEXT NOT NULL,
            Phone TEXT,
            Location TEXT,
            Hwid TEXT NOT NULL UNIQUE,
            Notes TEXT,
            CreatedAt TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS Locations (
            Name TEXT PRIMARY KEY
          )
        ''');
      },
    );
    return _instance!;
  }

  Future<void> seedSampleDataIfEmpty() async {
    final db = await database;
    final locCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM Locations'),
        ) ??
        0;
    if (locCount == 0) {
      for (final city in ['الخرطوم', 'بحري', 'أم درمان', 'مدني', 'الأبيض', 'بورتسودان', 'عطبرة']) {
        await db.insert('Locations', {'Name': city}, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }

    final reqCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM Requests'),
        ) ??
        0;
    final wsCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM Workshops'),
        ) ??
        0;
    if (reqCount > 0 || wsCount > 0) return;

    final now = DateTime.now().toUtc();
    final sampleWorkshops = [
      Workshop(
        id: 'ws-1',
        name: 'ورشة النور للحدادة',
        phone: '0912345678',
        location: 'الأبيض',
        hwid: '7F3A-91C2-D4E8-0B56',
        createdAtIso: now.subtract(const Duration(days: 5)).toIso8601String(),
      ),
      Workshop(
        id: 'ws-2',
        name: 'ورشة الأمل لليزر والصاج',
        phone: '0923456789',
        location: 'الخرطوم',
        hwid: 'B21D-5E70-AA14-C9F3',
        createdAtIso: now.subtract(const Duration(days: 2)).toIso8601String(),
      ),
    ];
    for (final w in sampleWorkshops) {
      await db.insert('Workshops', w.toDbMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    }

    final sampleRequests = [
      SubscriptionRequest(
        id: 'req-1',
        workshopName: 'ورشة الأمل لليزر والصاج',
        planCode: 'semiannual',
        amount: 189000,
        paymentCode: 'MUDIR-8K2P',
        hwid: 'B21D-5E70-AA14-C9F3',
        createdAtIso: now.subtract(const Duration(minutes: 40)).toIso8601String(),
        statusCode: RequestStatus.pending.code,
      ),
      SubscriptionRequest(
        id: 'req-2',
        workshopName: 'مصنع الشروق للمعادن',
        planCode: 'monthly',
        amount: 30000,
        paymentCode: 'MUDIR-3M9R',
        hwid: '0C4E-18B9-F2D6-7A31',
        createdAtIso: now.subtract(const Duration(minutes: 15)).toIso8601String(),
        statusCode: RequestStatus.pending.code,
      ),
    ];
    for (final r in sampleRequests) {
      await db.insert('Requests', r.toDbMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<List<String>> getLocations() async {
    final db = await database;
    final rows = await db.query('Locations', orderBy: 'Name ASC');
    return rows.map((r) => r['Name'] as String).toList();
  }

  Future<void> addLocation(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final db = await database;
    await db.insert('Locations', {'Name': trimmed}, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> deleteLocation(String name) async {
    final db = await database;
    await db.delete('Locations', where: 'Name = ?', whereArgs: [name]);
  }

  Future<List<Workshop>> getRegisteredWorkshops() async {
    final db = await database;
    final rows = await db.query('Workshops', orderBy: 'Name ASC');
    return rows.map(Workshop.fromDbMap).toList();
  }

  Future<void> upsertWorkshop(Workshop w) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('Locations', {'Name': w.location}, conflictAlgorithm: ConflictAlgorithm.ignore);
      await txn.insert('Workshops', w.toDbMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> deleteWorkshop(String hwid) async {
    final db = await database;
    await db.delete('Workshops', where: 'UPPER(Hwid) = UPPER(?)', whereArgs: [hwid]);
  }

  Future<List<SubscriptionRequest>> getAllRequests() async {
    final db = await database;
    final rows = await db.query('Requests', orderBy: 'CreatedAt DESC');
    return rows.map(SubscriptionRequest.fromDbMap).toList();
  }

  Future<bool> existsPair(String paymentCode, String hwid, {String? excludeId}) async {
    final db = await database;
    final rows = excludeId == null
        ? await db.rawQuery(
            'SELECT COUNT(*) FROM Requests WHERE UPPER(PaymentCode) = UPPER(?) AND UPPER(Hwid) = UPPER(?)',
            [paymentCode, hwid],
          )
        : await db.rawQuery(
            'SELECT COUNT(*) FROM Requests WHERE UPPER(PaymentCode) = UPPER(?) AND UPPER(Hwid) = UPPER(?) AND Id != ?',
            [paymentCode, hwid, excludeId],
          );
    return (Sqflite.firstIntValue(rows) ?? 0) > 0;
  }

  Future<void> addRequest(SubscriptionRequest r) async {
    final db = await database;
    await db.insert('Requests', r.toDbMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateRequest(SubscriptionRequest r) async {
    final db = await database;
    await db.update('Requests', r.toDbMap(), where: 'Id = ?', whereArgs: [r.id]);
  }

  Future<void> approveRequest(String id, String decidedAtIso, String? expiresOn, String licenseText) async {
    final db = await database;
    await db.update(
      'Requests',
      {
        'Status': RequestStatus.approved.code,
        'DecidedAt': decidedAtIso,
        'ExpiresOn': expiresOn,
        'LicenseText': licenseText,
      },
      where: 'Id = ?',
      whereArgs: [id],
    );
  }

  Future<void> rejectRequest(String id, String decidedAtIso) async {
    final db = await database;
    await db.update(
      'Requests',
      {
        'Status': RequestStatus.rejected.code,
        'DecidedAt': decidedAtIso,
      },
      where: 'Id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteRequest(String id) async {
    final db = await database;
    await db.delete('Requests', where: 'Id = ?', whereArgs: [id]);
  }

  Future<List<WorkshopSummary>> getWorkshopSummaries() async {
    final registered = await getRegisteredWorkshops();
    final requests = await getAllRequests();

    final regByHwid = <String, Workshop>{};
    for (final w in registered) {
      regByHwid[w.hwid.toUpperCase()] = w;
    }

    final reqsByHwid = <String, List<SubscriptionRequest>>{};
    for (final r in requests) {
      final key = r.hwid.toUpperCase();
      reqsByHwid.putIfAbsent(key, () => []).add(r);
    }

    final allHwids = {...regByHwid.keys, ...reqsByHwid.keys};
    final summaries = <WorkshopSummary>[];

    for (final hwidKey in allHwids) {
      final reg = regByHwid[hwidKey];
      final group = (reqsByHwid[hwidKey] ?? [])
        ..sort((a, b) => b.createdAtIso.compareTo(a.createdAtIso));

      final approved = group.where((r) => r.status == RequestStatus.approved).toList();
      final latestApproved = approved.isNotEmpty ? approved.first : null;
      final latestReq = group.isNotEmpty ? group.first : null;

      final hasLifetime = approved.any((r) => r.planCode == 'lifetime');
      String? maxExp;
      for (final r in approved) {
        if (r.expiresOn != null && r.expiresOn!.isNotEmpty) {
          if (maxExp == null || r.expiresOn!.compareTo(maxExp) > 0) {
            maxExp = r.expiresOn;
          }
        }
      }

      final totalPaid = approved.fold<double>(0, (sum, r) => sum + r.amount);
      final lastActivity = latestReq?.createdAtIso ?? reg?.createdAtIso ?? '';

      summaries.add(
        WorkshopSummary(
          workshopId: reg?.id,
          workshopName: reg?.name ?? latestReq?.workshopName ?? 'ورشة غير مسماة',
          phone: reg?.phone ?? '',
          location: (reg?.location.isNotEmpty ?? false) ? reg!.location : 'غير محدد',
          hwid: reg?.hwid ?? latestReq?.hwid ?? hwidKey,
          notes: reg?.notes,
          totalRequests: group.length,
          approvedCount: approved.length,
          totalPaid: totalPaid,
          lastApprovedPlanCode: latestApproved?.planCode,
          lastExpiresOn: hasLifetime ? null : maxExp,
          hasLifetimeLicense: hasLifetime,
          latestStatus: latestReq?.status,
          lastActivityIso: lastActivity,
        ),
      );
    }

    summaries.sort((a, b) => b.lastActivityIso.compareTo(a.lastActivityIso));
    return summaries;
  }

  Future<void> restoreFromBackup(BackupPayload payload) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('Requests');
      await txn.delete('Workshops');
      await txn.delete('Locations');

      for (final loc in payload.locations) {
        if (loc.trim().isNotEmpty) {
          await txn.insert('Locations', {'Name': loc.trim()}, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }
      for (final w in payload.workshops) {
        await txn.insert('Workshops', w.toDbMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final r in payload.requests) {
        await txn.insert('Requests', r.toDbMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  static String generateUuid() {
    final rng = Random.secure();
    String hex(int count) => List.generate(count, (_) => rng.nextInt(16).toRadixString(16)).join();
    return '${hex(8)}-${hex(4)}-4${hex(3)}-${(8 + rng.nextInt(4)).toRadixString(16)}${hex(3)}-${hex(12)}';
  }
}
