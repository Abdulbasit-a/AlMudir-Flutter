enum RequestStatus {
  pending(0, 'معلّق'),
  approved(1, 'تمت الموافقة'),
  rejected(2, 'مرفوض');

  final int code;
  final String labelAr;
  const RequestStatus(this.code, this.labelAr);

  static RequestStatus fromCode(int code) {
    return RequestStatus.values.firstWhere(
      (e) => e.code == code,
      orElse: () => RequestStatus.pending,
    );
  }
}

class SubscriptionPlan {
  final String code;
  final String label;
  final double price;
  final int days;
  final bool isLifetime;
  final bool isCustom;

  const SubscriptionPlan({
    required this.code,
    required this.label,
    required this.price,
    required this.days,
    this.isLifetime = false,
    this.isCustom = false,
  });

  @override
  String toString() => label;
}

class PlanCatalog {
  static const trial = SubscriptionPlan(code: 'trial', label: 'تجريبي', price: 0, days: 3);
  static const monthly = SubscriptionPlan(code: 'monthly', label: 'شهري', price: 30000, days: 30);
  static const quarterly = SubscriptionPlan(code: 'quarterly', label: '3 أشهر', price: 0, days: 90);
  static const semiannual = SubscriptionPlan(code: 'semiannual', label: '6 شهور', price: 189000, days: 180);
  static const yearly = SubscriptionPlan(code: 'yearly', label: 'سنوي', price: 0, days: 365);
  static const lifetime = SubscriptionPlan(code: 'lifetime', label: 'مدى الحياة', price: 0, days: 0, isLifetime: true);
  static const custom = SubscriptionPlan(code: 'custom', label: 'اختياري (مدة مخصصة)', price: 0, days: 30, isCustom: true);

  static const List<SubscriptionPlan> all = [
    trial,
    monthly,
    quarterly,
    semiannual,
    yearly,
    lifetime,
    custom,
  ];

  static SubscriptionPlan? findByCode(String? code) {
    if (code == null || code.trim().isEmpty) return null;
    var norm = code.trim().toLowerCase();
    if (norm == 'sixmonths' || norm == '6_months' || norm == 'semi_annual') {
      norm = 'semiannual';
    } else if (norm == '3_months' || norm == 'three_months') {
      norm = 'quarterly';
    }
    for (final p in all) {
      if (p.code == norm) return p;
    }
    return null;
  }

  static SubscriptionPlan? inferByAmount(double amount) {
    for (final p in all) {
      if (p.price > 0 && p.price == amount) return p;
    }
    return null;
  }
}

class SubscriptionRequest {
  final String id;
  final String workshopName;
  final String planCode;
  final double amount;
  final int? customDays;
  final String? customDurationUnit; // "days", "hours", "minutes"
  final String paymentCode;
  final String hwid;
  final String createdAtIso;
  final int statusCode;
  final String? decidedAtIso;
  final String? expiresOn;
  final String? licenseText;

  const SubscriptionRequest({
    required this.id,
    required this.workshopName,
    required this.planCode,
    required this.amount,
    this.customDays,
    this.customDurationUnit,
    required this.paymentCode,
    required this.hwid,
    required this.createdAtIso,
    this.statusCode = 0,
    this.decidedAtIso,
    this.expiresOn,
    this.licenseText,
  });

  RequestStatus get status => RequestStatus.fromCode(statusCode);

  bool get isAmountMismatched {
    final selected = PlanCatalog.findByCode(planCode);
    if (selected != null && selected.price == 0) return false;
    final inferred = PlanCatalog.inferByAmount(amount);
    return inferred == null || inferred.code != planCode;
  }

  String get planLabel {
    final plan = PlanCatalog.findByCode(planCode);
    if (plan == null) return planCode;
    if (plan.isCustom && customDays != null) {
      final unit = switch (customDurationUnit) {
        'hours' => 'ساعة',
        'minutes' => 'دقيقة',
        _ => 'يومًا',
      };
      return 'اختياري ($customDays $unit)';
    }
    return plan.label;
  }

  SubscriptionRequest copyWith({
    String? workshopName,
    String? planCode,
    double? amount,
    int? customDays,
    String? customDurationUnit,
    String? paymentCode,
    String? hwid,
    int? statusCode,
    String? decidedAtIso,
    String? expiresOn,
    String? licenseText,
  }) {
    return SubscriptionRequest(
      id: id,
      workshopName: workshopName ?? this.workshopName,
      planCode: planCode ?? this.planCode,
      amount: amount ?? this.amount,
      customDays: customDays ?? this.customDays,
      customDurationUnit: customDurationUnit ?? this.customDurationUnit,
      paymentCode: paymentCode ?? this.paymentCode,
      hwid: hwid ?? this.hwid,
      createdAtIso: createdAtIso,
      statusCode: statusCode ?? this.statusCode,
      decidedAtIso: decidedAtIso ?? this.decidedAtIso,
      expiresOn: expiresOn ?? this.expiresOn,
      licenseText: licenseText ?? this.licenseText,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'workshopName': workshopName,
        'planCode': planCode,
        'amount': amount,
        'customDays': customDays,
        'customDurationUnit': customDurationUnit,
        'paymentCode': paymentCode,
        'hwid': hwid,
        'createdAtIso': createdAtIso,
        'statusCode': statusCode,
        'decidedAtIso': decidedAtIso,
        'expiresOn': expiresOn,
        'licenseText': licenseText,
      };

  factory SubscriptionRequest.fromJson(Map<String, dynamic> json) {
    return SubscriptionRequest(
      id: json['id'] as String,
      workshopName: json['workshopName'] as String,
      planCode: json['planCode'] as String,
      amount: (json['amount'] as num).toDouble(),
      customDays: (json['customDays'] as num?)?.toInt(),
      customDurationUnit: json['customDurationUnit'] as String?,
      paymentCode: json['paymentCode'] as String,
      hwid: json['hwid'] as String,
      createdAtIso: json['createdAtIso'] as String,
      statusCode: (json['statusCode'] as num?)?.toInt() ?? 0,
      decidedAtIso: json['decidedAtIso'] as String?,
      expiresOn: json['expiresOn'] as String?,
      licenseText: json['licenseText'] as String?,
    );
  }

  Map<String, dynamic> toDbMap() => {
        'Id': id,
        'WorkshopName': workshopName,
        'PlanCode': planCode,
        'Amount': amount,
        'CustomDays': customDays,
        'CustomDurationUnit': customDurationUnit,
        'PaymentCode': paymentCode,
        'Hwid': hwid,
        'CreatedAt': createdAtIso,
        'Status': statusCode,
        'DecidedAt': decidedAtIso,
        'ExpiresOn': expiresOn,
        'LicenseText': licenseText,
      };

  factory SubscriptionRequest.fromDbMap(Map<String, dynamic> map) {
    return SubscriptionRequest(
      id: map['Id'] as String,
      workshopName: map['WorkshopName'] as String,
      planCode: map['PlanCode'] as String,
      amount: (map['Amount'] as num).toDouble(),
      customDays: (map['CustomDays'] as num?)?.toInt(),
      customDurationUnit: map['CustomDurationUnit'] as String?,
      paymentCode: map['PaymentCode'] as String,
      hwid: map['Hwid'] as String,
      createdAtIso: map['CreatedAt'] as String,
      statusCode: (map['Status'] as num?)?.toInt() ?? 0,
      decidedAtIso: map['DecidedAt'] as String?,
      expiresOn: map['ExpiresOn'] as String?,
      licenseText: map['LicenseText'] as String?,
    );
  }
}

class Workshop {
  final String id;
  final String name;
  final String phone;
  final String location;
  final String hwid;
  final String? notes;
  final String createdAtIso;

  const Workshop({
    required this.id,
    required this.name,
    required this.phone,
    required this.location,
    required this.hwid,
    this.notes,
    required this.createdAtIso,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'location': location,
        'hwid': hwid,
        'notes': notes,
        'createdAtIso': createdAtIso,
      };

  factory Workshop.fromJson(Map<String, dynamic> json) => Workshop(
        id: json['id'] as String,
        name: json['name'] as String,
        phone: (json['phone'] as String?) ?? '',
        location: (json['location'] as String?) ?? 'غير محدد',
        hwid: json['hwid'] as String,
        notes: json['notes'] as String?,
        createdAtIso: json['createdAtIso'] as String,
      );

  Map<String, dynamic> toDbMap() => {
        'Id': id,
        'Name': name,
        'Phone': phone,
        'Location': location,
        'Hwid': hwid,
        'Notes': notes,
        'CreatedAt': createdAtIso,
      };

  factory Workshop.fromDbMap(Map<String, dynamic> map) => Workshop(
        id: map['Id'] as String,
        name: map['Name'] as String,
        phone: (map['Phone'] as String?) ?? '',
        location: (map['Location'] as String?) ?? 'غير محدد',
        hwid: map['Hwid'] as String,
        notes: map['Notes'] as String?,
        createdAtIso: map['CreatedAt'] as String,
      );
}

class WorkshopSummary {
  final String? workshopId;
  final String workshopName;
  final String phone;
  final String location;
  final String hwid;
  final String? notes;
  final int totalRequests;
  final int approvedCount;
  final double totalPaid;
  final String? lastApprovedPlanCode;
  final String? lastExpiresOn;
  final bool hasLifetimeLicense;
  final RequestStatus? latestStatus;
  final String lastActivityIso;

  const WorkshopSummary({
    required this.workshopId,
    required this.workshopName,
    required this.phone,
    required this.location,
    required this.hwid,
    this.notes,
    required this.totalRequests,
    required this.approvedCount,
    required this.totalPaid,
    this.lastApprovedPlanCode,
    this.lastExpiresOn,
    required this.hasLifetimeLicense,
    this.latestStatus,
    required this.lastActivityIso,
  });
}

class LicenseData {
  final String workshopName;
  final String hwid;
  final String planCode;
  final int issuedAtEpochSec;
  final String issuedDateStr;
  final String? expiresOnDateStr;
  final String licenseId;
  final int? expiresAtExactEpochSec;
  final String? expiresDisplayOverride;

  const LicenseData({
    required this.workshopName,
    required this.hwid,
    required this.planCode,
    required this.issuedAtEpochSec,
    required this.issuedDateStr,
    this.expiresOnDateStr,
    required this.licenseId,
    this.expiresAtExactEpochSec,
    this.expiresDisplayOverride,
  });
}

class ThemePreset {
  final String key;
  final String label;
  final int barColorHex;

  const ThemePreset(this.key, this.label, this.barColorHex);

  @override
  String toString() => label;
}

class AdminSettings {
  final String? privateKeyBase64;
  final String? privateKeyName;
  final String appTitle;
  final String themeKey;
  final bool showMascot;
  final String? customWhatsAppTemplate;
  final bool autoBackupEnabled;
  final String? lastBackupIso;
  final String? lastBackupFileName;
  final String? driveAccountEmail;

  const AdminSettings({
    this.privateKeyBase64,
    this.privateKeyName,
    this.appTitle = 'لوحة الأدمن — المُدير',
    this.themeKey = 'classic',
    this.showMascot = true,
    this.customWhatsAppTemplate,
    this.autoBackupEnabled = false,
    this.lastBackupIso,
    this.lastBackupFileName,
    this.driveAccountEmail,
  });

  AdminSettings copyWith({
    String? privateKeyBase64,
    String? privateKeyName,
    String? appTitle,
    String? themeKey,
    bool? showMascot,
    String? customWhatsAppTemplate,
    bool clearCustomWhatsAppTemplate = false,
    bool? autoBackupEnabled,
    String? lastBackupIso,
    String? lastBackupFileName,
    String? driveAccountEmail,
    bool clearDriveAccount = false,
  }) {
    return AdminSettings(
      privateKeyBase64: privateKeyBase64 ?? this.privateKeyBase64,
      privateKeyName: privateKeyName ?? this.privateKeyName,
      appTitle: appTitle ?? this.appTitle,
      themeKey: themeKey ?? this.themeKey,
      showMascot: showMascot ?? this.showMascot,
      customWhatsAppTemplate: clearCustomWhatsAppTemplate
          ? null
          : (customWhatsAppTemplate ?? this.customWhatsAppTemplate),
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      lastBackupIso: lastBackupIso ?? this.lastBackupIso,
      lastBackupFileName: lastBackupFileName ?? this.lastBackupFileName,
      driveAccountEmail: clearDriveAccount
          ? null
          : (driveAccountEmail ?? this.driveAccountEmail),
    );
  }
}

class BackupPayload {
  final int version;
  final String createdAtIso;
  final String deviceModel;
  final List<String> locations;
  final List<Workshop> workshops;
  final List<SubscriptionRequest> requests;
  final String appTitle;
  final String themeKey;
  final bool showMascot;
  final String? customWhatsAppTemplate;
  final String? encryptedPrivateKeyBundle;

  const BackupPayload({
    this.version = 1,
    required this.createdAtIso,
    required this.deviceModel,
    required this.locations,
    required this.workshops,
    required this.requests,
    this.appTitle = 'لوحة الأدمن — المُدير',
    this.themeKey = 'classic',
    this.showMascot = true,
    this.customWhatsAppTemplate,
    this.encryptedPrivateKeyBundle,
  });

  Map<String, dynamic> toJson() => {
        'version': version,
        'createdAtIso': createdAtIso,
        'deviceModel': deviceModel,
        'locations': locations,
        'workshops': workshops.map((w) => w.toJson()).toList(),
        'requests': requests.map((r) => r.toJson()).toList(),
        'appTitle': appTitle,
        'themeKey': themeKey,
        'showMascot': showMascot,
        'customWhatsAppTemplate': customWhatsAppTemplate,
        'encryptedPrivateKeyBundle': encryptedPrivateKeyBundle,
      };

  factory BackupPayload.fromJson(Map<String, dynamic> json) => BackupPayload(
        version: (json['version'] as num?)?.toInt() ?? 1,
        createdAtIso: (json['createdAtIso'] as String?) ?? '',
        deviceModel: (json['deviceModel'] as String?) ?? '',
        locations: (json['locations'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        workshops: (json['workshops'] as List<dynamic>? ?? [])
            .map((e) => Workshop.fromJson(e as Map<String, dynamic>))
            .toList(),
        requests: (json['requests'] as List<dynamic>? ?? [])
            .map((e) => SubscriptionRequest.fromJson(e as Map<String, dynamic>))
            .toList(),
        appTitle: (json['appTitle'] as String?) ?? 'لوحة الأدمن — المُدير',
        themeKey: (json['themeKey'] as String?) ?? 'classic',
        showMascot: (json['showMascot'] as bool?) ?? true,
        customWhatsAppTemplate: json['customWhatsAppTemplate'] as String?,
        encryptedPrivateKeyBundle: json['encryptedPrivateKeyBundle'] as String?,
      );
}

class DriveBackupFile {
  final String id;
  final String name;
  final String modifiedTime;
  final int sizeBytes;

  const DriveBackupFile({
    required this.id,
    required this.name,
    required this.modifiedTime,
    required this.sizeBytes,
  });
}
