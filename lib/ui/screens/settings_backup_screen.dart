import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../components/common_widgets.dart';
import '../theme/app_theme.dart';
import 'app_controller.dart';

class SettingsBackupScreen extends StatefulWidget {
  final AppController controller;
  final VoidCallback onPickPrivateKey;

  const SettingsBackupScreen({
    super.key,
    required this.controller,
    required this.onPickPrivateKey,
  });

  @override
  State<SettingsBackupScreen> createState() => _SettingsBackupScreenState();
}

class _SettingsBackupScreenState extends State<SettingsBackupScreen> {
  late TextEditingController _appTitleCtrl;
  late TextEditingController _tplCtrl;
  final TextEditingController _newLocationCtrl = TextEditingController();
  final TextEditingController _backupPassCtrl = TextEditingController();

  late ThemePreset _selectedTheme;
  late bool _showMascot;
  bool _includeEncryptedKey = false;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _appTitleCtrl = TextEditingController(text: s.appTitle);
    _tplCtrl = TextEditingController(
      text: s.customWhatsAppTemplate ?? AppController.defaultWhatsAppTemplate,
    );
    _selectedTheme = availableThemes.firstWhere(
      (t) => t.key == s.themeKey,
      orElse: () => availableThemes.first,
    );
    _showMascot = s.showMascot;
  }

  @override
  void dispose() {
    _appTitleCtrl.dispose();
    _tplCtrl.dispose();
    _newLocationCtrl.dispose();
    _backupPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _showRestorePassphraseDialog(DriveBackupFile file) async {
    final passCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('استعادة النسخة الاحتياطية'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('سيتم استبدال البيانات الحالية بالنسخة:\n${file.name}'),
            const SizedBox(height: 10),
            TextField(
              controller: passCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'كلمة مرور المفتاح (إذا كان مشفرًا)',
                hintText: 'اتركه فارغًا إذا لم يُرفق المفتاح',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('استعادة الآن')),
        ],
      ),
    );

    if (confirmed == true) {
      await widget.controller.restoreFromDrive(
        file.id,
        keyPassphrase: passCtrl.text.trim().isEmpty ? null : passCtrl.text,
      );
    }
    passCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // 1. Google Drive Backup Card
        Card(
          color: AlMudirColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AlMudirColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.cloud_upload, color: AlMudirColors.primary),
                    SizedBox(width: 8),
                    Text(
                      'النسخ الاحتياطي على Google Drive',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'احفظ نسخة من الورش والاشتراكات والمواقع والإعدادات مباشرة في حسابك على Drive لاستعادتها فورًا عند فقدان أو تغيير الهاتف.',
                  style: TextStyle(fontSize: 13, color: AlMudirColors.textSub),
                ),
                const SizedBox(height: 12),
                if (c.driveAccountEmail == null || c.driveAccountEmail!.isEmpty)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: c.signInDrive,
                      icon: const Icon(Icons.account_circle),
                      label: const Text('ربط حساب Google Drive'),
                    ),
                  )
                else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: StatusPill(text: 'مرتبط: ${c.driveAccountEmail}', tone: PillTone.ok),
                      ),
                      TextButton(onPressed: c.signOutDrive, child: const Text('تسجيل خروج')),
                    ],
                  ),
                  if (c.settings.lastBackupFileName != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'آخر نسخة: ${c.settings.lastBackupFileName}',
                      style: const TextStyle(fontSize: 12, color: AlMudirColors.textMuted),
                    ),
                  ],
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('النسخ الاحتياطي التلقائي كل 12 ساعة'),
                    value: c.settings.autoBackupEnabled,
                    onChanged: c.toggleAutoBackup,
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تضمين المفتاح الخاص مشفرًا بكلمة مرور (AES-256)', style: TextStyle(fontSize: 13)),
                    value: _includeEncryptedKey,
                    onChanged: (v) => setState(() => _includeEncryptedKey = v ?? false),
                  ),
                  if (_includeEncryptedKey) ...[
                    TextField(
                      controller: _backupPassCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'كلمة مرور تشفير المفتاح الخاص',
                        hintText: 'ستحتاجها عند الاستعادة على هاتف جديد',
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: c.isBusy
                              ? null
                              : () => c.backupToDriveNow(
                                    keyPassphrase: _includeEncryptedKey && _backupPassCtrl.text.isNotEmpty
                                        ? _backupPassCtrl.text
                                        : null,
                                  ),
                          icon: const Icon(Icons.backup, size: 18),
                          label: const Text('نسخ احتياطي الآن'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: c.isBusy ? null : c.refreshDriveBackups,
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('تحديث القائمة'),
                      ),
                    ],
                  ),
                  if (c.driveBackups.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text('النسخ المحفوظة على Drive:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    const SizedBox(height: 6),
                    ...c.driveBackups.map((b) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: AlMudirColors.summaryBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AlMudirColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(b.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                  Text(
                                    '${(b.sizeBytes / 1024).toStringAsFixed(1)} KB',
                                    style: const TextStyle(fontSize: 11, color: AlMudirColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: c.isBusy ? null : () => _showRestorePassphraseDialog(b),
                              child: const Text('استعادة'),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. Private Key Card
        Card(
          color: AlMudirColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AlMudirColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.vpn_key, color: AlMudirColors.primary),
                    SizedBox(width: 8),
                    Text('المفتاح الخاص للتوقيع (Ed25519)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 8),
                StatusPill(
                  text: c.hasValidKey
                      ? 'صالح (${c.settings.privateKeyName ?? 'private.key'})'
                      : 'غير محدد بعد',
                  tone: c.hasValidKey ? PillTone.ok : PillTone.danger,
                ),
                if (c.publicKeyFingerprint.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'البصمة: ${c.publicKeyFingerprint.substring(0, 20)}...',
                    style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: AlMudirColors.textMuted),
                  ),
                ],
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: widget.onPickPrivateKey,
                    icon: const Icon(Icons.folder_open),
                    label: const Text('استيراد ملف المفتاح الخاص (.key / .pem)'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 3. Customization Card
        Card(
          color: AlMudirColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AlMudirColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.palette, color: AlMudirColors.primary),
                    SizedBox(width: 8),
                    Text('تخصيص التطبيق', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _appTitleCtrl,
                  decoration: const InputDecoration(labelText: 'عنوان التطبيق في الشريط العلوي'),
                ),
                const SizedBox(height: 10),
                DropdownSelector<ThemePreset>(
                  label: 'مظهر الشريط العلوي',
                  items: availableThemes,
                  selectedItem: _selectedTheme,
                  itemLabel: (t) => t.label,
                  onItemSelected: (t) => setState(() => _selectedTheme = t),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('إظهار شعار المساعد في الواجهة'),
                  value: _showMascot,
                  onChanged: (v) => setState(() => _showMascot = v),
                ),
                TextField(
                  controller: _tplCtrl,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'قالب رسالة تفعيل واتساب',
                    helperText: 'المتغيرات: {WorkshopName}, {Plan}, {Expiry}, {License}',
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => c.saveCustomization(
                      appTitle: _appTitleCtrl.text,
                      themeKey: _selectedTheme.key,
                      showMascot: _showMascot,
                      template: _tplCtrl.text,
                    ),
                    child: const Text('حفظ التخصيص'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 4. Locations Management Card
        Card(
          color: AlMudirColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AlMudirColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('إدارة المواقع والمدن', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _newLocationCtrl,
                        decoration: const InputDecoration(hintText: 'إضافة مدينة جديدة...'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () {
                        final txt = _newLocationCtrl.text.trim();
                        if (txt.isNotEmpty) {
                          c.addLocation(txt);
                          _newLocationCtrl.clear();
                        }
                      },
                      child: const Text('إضافة'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: c.locations.map((loc) {
                    return Chip(
                      label: Text(loc),
                      onDeleted: () => c.deleteLocation(loc),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
