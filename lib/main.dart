import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/backup/auto_backup_worker.dart';
import 'ui/screens/app_controller.dart';
import 'ui/screens/dialogs.dart';
import 'ui/screens/requests_screen.dart';
import 'ui/screens/settings_backup_screen.dart';
import 'ui/screens/workshops_screen.dart';
import 'ui/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AutoBackupWorker.initialize();
  final controller = AppController();
  await controller.init();
  runApp(AlMudirApp(controller: controller));
}

class AlMudirApp extends StatelessWidget {
  final AppController controller;

  const AlMudirApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: controller.settings.appTitle,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: buildAlMudirTheme(controller.currentBarColorHex()),
          home: MainShell(controller: controller),
        );
      },
    );
  }
}

class MainShell extends StatefulWidget {
  final AppController controller;

  const MainShell({super.key, required this.controller});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  Future<void> _pickPrivateKey() async {
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.first;
    final bytes = picked.bytes ?? (picked.path != null ? await File(picked.path!).readAsBytes() : null);
    if (bytes == null) return;
    await widget.controller.importPrivateKeyBytes(bytes, picked.name);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;

    if (c.statusMessage != null) {
      final msg = c.statusMessage!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
        c.clearMessage();
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset('assets/images/logo_icon.png', width: 28, height: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                c.settings.appTitle,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
              ),
            ),
          ],
        ),
        actions: [
          if (c.isBusy)
            const Padding(
              padding: EdgeInsetsDirectional.only(end: 14),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          if (c.settings.showMascot)
            PositionedDirectional(
              bottom: 12,
              end: 12,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.10,
                  child: Image.asset('assets/images/mascot_lounging.png', width: 88, height: 88),
                ),
              ),
            ),
          switch (c.activeTab) {
            AppTab.requests => RequestsScreen(
                controller: c,
                onOpenNewRequest: () => showNewRequestDialog(context: context, controller: c),
                onEdit: (req) => showNewRequestDialog(context: context, controller: c, editing: req),
                onApprove: (req) async {
                  final ok = await showApproveConfirmDialog(context: context, controller: c, request: req);
                  if (ok == true && context.mounted) {
                    try {
                      final updated = await c.approveRequest(req);
                      if (context.mounted) {
                        await showLicenseCreatedDialog(context: context, controller: c, request: updated);
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                        );
                      }
                    }
                  }
                },
                onReject: (req) => c.rejectRequest(req),
                onDelete: (req) async {
                  final ok = await showConfirmDeleteDialog(
                    context: context,
                    title: 'حذف الطلب',
                    message: 'هل تريد حذف طلب ورشة «${req.workshopName}» نهائيًا؟',
                  );
                  if (ok == true) await c.deleteRequest(req);
                },
              ),
            AppTab.workshops => WorkshopsScreen(
                controller: c,
                onOpenRegisterWorkshop: () => showRegisterWorkshopDialog(context: context, controller: c),
                onEditWorkshop: (w) => showRegisterWorkshopDialog(context: context, controller: c, editing: w),
                onDeleteWorkshop: (w) async {
                  final ok = await showConfirmDeleteDialog(
                    context: context,
                    title: 'حذف الورشة',
                    message: 'هل تريد حذف ورشة «${w.workshopName}»؟ لن تُحذف طلباتها السابقة.',
                  );
                  if (ok == true) await c.deleteWorkshop(w.hwid);
                },
                onOpenHistory: (w) => showWorkshopHistoryDialog(
                  context: context,
                  controller: c,
                  workshop: w,
                  onRenew: () => showNewRequestDialog(
                    context: context,
                    controller: c,
                    prefillWorkshop: w,
                  ),
                ),
              ),
            AppTab.settingsAndBackup => SettingsBackupScreen(
                controller: c,
                onPickPrivateKey: _pickPrivateKey,
              ),
          },
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: c.activeTab.index,
        onDestinationSelected: (idx) => c.setTab(AppTab.values[idx]),
        destinations: [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: c.pendingCount > 0,
              label: Text(c.pendingCount.toString()),
              child: const Icon(Icons.receipt_long),
            ),
            label: 'الطلبات',
          ),
          const NavigationDestination(
            icon: Icon(Icons.store),
            label: 'الورش',
          ),
          const NavigationDestination(
            icon: Icon(Icons.cloud_done),
            label: 'النسخ والإعدادات',
          ),
        ],
      ),
    );
  }
}
