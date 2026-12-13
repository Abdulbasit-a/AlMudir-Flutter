import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/models/models.dart';
import '../../core/parsing/whatsapp_message_parser.dart';
import '../components/common_widgets.dart';
import '../theme/app_theme.dart';
import 'app_controller.dart';

Future<void> showNewRequestDialog({
  required BuildContext context,
  required AppController controller,
  SubscriptionRequest? editing,
  WorkshopSummary? prefillWorkshop,
}) {
  final rawCtrl = TextEditingController();
  final nameCtrl = TextEditingController(text: editing?.workshopName ?? prefillWorkshop?.workshopName ?? '');
  final hwidCtrl = TextEditingController(text: editing?.hwid ?? prefillWorkshop?.hwid ?? '');
  final amountCtrl = TextEditingController(
    text: editing != null
        ? editing.amount.toInt().toString()
        : (PlanCatalog.monthly.price > 0 ? PlanCatalog.monthly.price.toInt().toString() : '0'),
  );
  final customDaysCtrl = TextEditingController(text: editing?.customDays?.toString() ?? '30');
  final paymentCtrl = TextEditingController(text: editing?.paymentCode ?? '');

  var selectedPlan = PlanCatalog.findByCode(editing?.planCode) ?? PlanCatalog.monthly;
  var customUnit = editing?.customDurationUnit ?? 'days';
  Workshop? selectedWorkshop;
  String? errorMsg;
  String? parseNotice;

  const unitOptions = [
    ('days', 'أيام'),
    ('hours', 'ساعات'),
    ('minutes', 'دقائق'),
  ];

  return showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      editing != null ? 'تعديل طلب اشتراك' : 'طلب اشتراك جديد',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AlMudirColors.border),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (editing == null) ...[
                        TextField(
                          controller: rawCtrl,
                          minLines: 2,
                          maxLines: 4,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'لصق رسالة واتساب (اختياري)',
                            hintText: 'الصق رسالة العميل هنا لاستخراج البيانات تلقائيًا...',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            OutlinedButton.icon(
                              onPressed: rawCtrl.text.trim().isEmpty
                                  ? null
                                  : () {
                                      final res = WhatsAppMessageParser.parse(rawCtrl.text);
                                      setState(() {
                                        if (res.workshopName != null) nameCtrl.text = res.workshopName!;
                                        if (res.hwid != null) hwidCtrl.text = res.hwid!;
                                        if (res.paymentCode != null) paymentCtrl.text = res.paymentCode!;
                                        if (res.amount != null) {
                                          amountCtrl.text = res.amount!.toInt().toString();
                                          final inferred = PlanCatalog.inferByAmount(res.amount!);
                                          if (inferred != null) selectedPlan = inferred;
                                        }
                                        parseNotice = res.isComplete
                                            ? 'تم استخراج جميع البيانات بنجاح.'
                                            : 'تم استخراج المتاح. يرجى إكمال الحقول الناقصة.';
                                      });
                                    },
                              icon: const Icon(Icons.auto_fix_high, size: 16),
                              label: const Text('تحليل الرسالة'),
                            ),
                            if (parseNotice != null)
                              Flexible(
                                child: Text(
                                  parseNotice!,
                                  style: const TextStyle(fontSize: 12, color: AlMudirColors.primary),
                                  textAlign: TextAlign.end,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (controller.registeredWorkshops.isNotEmpty && editing == null) ...[
                        DropdownSelector<Workshop>(
                          label: 'اختيار من الورش المسجّلة (اختياري)',
                          items: controller.registeredWorkshops,
                          selectedItem: selectedWorkshop,
                          itemLabel: (w) => '${w.name} (${w.location})',
                          onItemSelected: (w) {
                            setState(() {
                              selectedWorkshop = w;
                              nameCtrl.text = w.name;
                              hwidCtrl.text = w.hwid;
                            });
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(labelText: 'اسم الورشة *'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: hwidCtrl,
                        decoration: const InputDecoration(
                          labelText: 'رقم الجهاز (HWID) *',
                          hintText: 'XXXX-XXXX-XXXX-XXXX',
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownSelector<SubscriptionPlan>(
                        label: 'الباقة *',
                        items: PlanCatalog.all,
                        selectedItem: selectedPlan,
                        itemLabel: (p) => p.label,
                        onItemSelected: (plan) {
                          setState(() {
                            selectedPlan = plan;
                            if (plan.price > 0) {
                              amountCtrl.text = plan.price.toInt().toString();
                            } else if (plan.isLifetime) {
                              amountCtrl.text = '0';
                            }
                          });
                        },
                      ),
                      if (selectedPlan.isCustom) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: customDaysCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'المدة *'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownSelector<(String, String)>(
                                label: 'الوحدة',
                                items: unitOptions,
                                selectedItem: unitOptions.firstWhere(
                                  (u) => u.$1 == customUnit,
                                  orElse: () => unitOptions.first,
                                ),
                                itemLabel: (u) => u.$2,
                                onItemSelected: (u) => setState(() => customUnit = u.$1),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: amountCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'المبلغ (ج.س)'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: paymentCtrl,
                              decoration: const InputDecoration(
                                labelText: 'كود الدفع *',
                                hintText: 'MUDIR-XXXX',
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (errorMsg != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AlMudirColors.dangerBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            errorMsg!,
                            style: const TextStyle(color: AlMudirColors.dangerFg, fontSize: 13),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const Divider(height: 1, color: AlMudirColors.border),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () async {
                        if (nameCtrl.text.trim().isEmpty) {
                          setState(() => errorMsg = 'يرجى إدخال اسم الورشة.');
                          return;
                        }
                        if (paymentCtrl.text.trim().isEmpty) {
                          setState(() => errorMsg = 'يرجى إدخال كود الدفع (مثل MUDIR-1234).');
                          return;
                        }
                        int? customVal;
                        if (selectedPlan.isCustom) {
                          customVal = int.tryParse(customDaysCtrl.text.trim());
                          if (customVal == null || customVal <= 0) {
                            setState(() => errorMsg = 'يرجى إدخال مدة صحيحة للباقة المخصصة.');
                            return;
                          }
                        }
                        final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                        try {
                          await controller.saveRequest(
                            editingId: editing?.id,
                            workshopName: nameCtrl.text,
                            planCode: selectedPlan.code,
                            amount: amt,
                            customDays: customVal,
                            customDurationUnit: selectedPlan.isCustom ? customUnit : null,
                            paymentCode: paymentCtrl.text,
                            hwid: hwidCtrl.text,
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (e) {
                          setState(() => errorMsg = e.toString().replaceFirst('Exception: ', ''));
                        }
                      },
                      child: Text(editing != null ? 'حفظ التعديلات' : 'إضافة الطلب'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> showRegisterWorkshopDialog({
  required BuildContext context,
  required AppController controller,
  WorkshopSummary? editing,
}) {
  final nameCtrl = TextEditingController(text: editing?.workshopName ?? '');
  final phoneCtrl = TextEditingController(text: editing?.phone ?? '');
  final hwidCtrl = TextEditingController(text: editing?.hwid ?? '');
  final notesCtrl = TextEditingController(text: editing?.notes ?? '');
  final newLocCtrl = TextEditingController();

  var selectedLocation = (editing?.location.isNotEmpty ?? false)
      ? editing!.location
      : (controller.locations.isNotEmpty ? controller.locations.first : 'الخرطوم');
  var showAddLocation = false;
  String? errorMsg;

  return showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final availableLocations = {...controller.locations, selectedLocation}
            .where((l) => l.trim().isNotEmpty)
            .toList();

        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        editing != null ? 'تعديل بيانات الورشة' : 'تسجيل ورشة جديدة',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AlMudirColors.border),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(labelText: 'اسم الورشة *'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(labelText: 'رقم الهاتف'),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownSelector<String>(
                                label: 'الموقع / المدينة',
                                items: availableLocations,
                                selectedItem: selectedLocation,
                                itemLabel: (s) => s,
                                onItemSelected: (val) => setState(() => selectedLocation = val),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () => setState(() => showAddLocation = !showAddLocation),
                              child: const Text('+ موقع'),
                            ),
                          ],
                        ),
                        if (showAddLocation) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: newLocCtrl,
                                  decoration: const InputDecoration(labelText: 'اسم المدينة الجديدة'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: () async {
                                  final t = newLocCtrl.text.trim();
                                  if (t.isNotEmpty) {
                                    await controller.addLocation(t);
                                    setState(() {
                                      selectedLocation = t;
                                      newLocCtrl.clear();
                                      showAddLocation = false;
                                    });
                                  }
                                },
                                child: const Text('إضافة'),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 10),
                        TextField(
                          controller: hwidCtrl,
                          decoration: const InputDecoration(
                            labelText: 'رقم الجهاز (HWID) *',
                            hintText: 'XXXX-XXXX-XXXX-XXXX',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: notesCtrl,
                          minLines: 2,
                          maxLines: 3,
                          decoration: const InputDecoration(labelText: 'ملاحظات (اختياري)'),
                        ),
                        if (errorMsg != null) ...[
                          const SizedBox(height: 10),
                          Text(errorMsg!, style: const TextStyle(color: AlMudirColors.dangerFg, fontSize: 13)),
                        ],
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1, color: AlMudirColors.border),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () async {
                          if (nameCtrl.text.trim().isEmpty) {
                            setState(() => errorMsg = 'يرجى إدخال اسم الورشة.');
                            return;
                          }
                          try {
                            await controller.saveWorkshop(
                              existingId: editing?.workshopId,
                              name: nameCtrl.text,
                              phone: phoneCtrl.text,
                              location: selectedLocation,
                              hwid: hwidCtrl.text,
                              notes: notesCtrl.text,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                          } catch (e) {
                            setState(() => errorMsg = e.toString().replaceFirst('Exception: ', ''));
                          }
                        },
                        child: Text(editing != null ? 'حفظ التعديلات' : 'حفظ الورشة'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<bool?> showApproveConfirmDialog({
  required BuildContext context,
  required AppController controller,
  required SubscriptionRequest request,
}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.verified_user, color: AlMudirColors.primary),
      title: const Text('تأكيد الموافقة وإصدار الترخيص', style: TextStyle(fontWeight: FontWeight.bold)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('الورشة: ${request.workshopName}', style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('الباقة: ${request.planLabel}'),
          Text('المبلغ: ${controller.formatNumber(request.amount)} ج.س'),
          Text('كود الدفع: ${request.paymentCode}', style: const TextStyle(fontFamily: 'monospace')),
          Text('رقم الجهاز: ${request.hwid}', style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
          if (request.isAmountMismatched) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AlMudirColors.dangerBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'تنبيه: المبلغ المدفوع لا يطابق السعر القياسي للباقة المحددة!',
                style: TextStyle(color: AlMudirColors.dangerFg, fontSize: 12),
              ),
            ),
          ],
          const SizedBox(height: 8),
          const Text(
            'تأكد من وصول التحويل بنفس المبلغ والكود في تطبيق بنكك قبل المتابعة.',
            style: TextStyle(fontSize: 12, color: AlMudirColors.textMuted),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('موافق وإصدار الترخيص')),
      ],
    ),
  );
}

Future<void> showLicenseCreatedDialog({
  required BuildContext context,
  required AppController controller,
  required SubscriptionRequest request,
}) {
  final msg = controller.formatWhatsAppActivation(request);
  var copied = false;

  return showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (controller.settings.showMascot) ...[
                    Image.asset('assets/images/mascot_celebrate.png', width: 48, height: 48),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'تم إصدار الترخيص بنجاح',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: AlMudirColors.okFg),
                        ),
                        Text(
                          '${request.workshopName} — ${request.planLabel}',
                          style: const TextStyle(fontSize: 13, color: AlMudirColors.textSub),
                        ),
                      ],
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                constraints: const BoxConstraints(maxHeight: 220),
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AlMudirColors.summaryBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AlMudirColors.border),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(msg, style: const TextStyle(fontSize: 12)),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: msg));
                        setState(() => copied = true);
                      },
                      icon: const Icon(Icons.copy, size: 16),
                      label: Text(copied ? 'تم النسخ ✓' : 'نسخ الرسالة'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => controller.shareLicenseKey(request),
                      icon: const Icon(Icons.share, size: 16),
                      label: const Text('مشاركة .key'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> showWorkshopHistoryDialog({
  required BuildContext context,
  required AppController controller,
  required WorkshopSummary workshop,
  required VoidCallback onRenew,
}) {
  final history = controller.requests
      .where((r) => r.hwid.toUpperCase() == workshop.hwid.toUpperCase())
      .toList()
    ..sort((a, b) => b.createdAtIso.compareTo(a.createdAtIso));

  return showDialog(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.of(ctx).size.height * 0.80,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('سجل اشتراكات الورشة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
            ),
            const Divider(height: 1, color: AlMudirColors.border),
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AlMudirColors.summaryBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AlMudirColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(workshop.workshopName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(
                    'الموقع: ${workshop.location}  •  الهاتف: ${workshop.phone.isEmpty ? '—' : workshop.phone}',
                    style: const TextStyle(fontSize: 12, color: AlMudirColors.textSub),
                  ),
                  Text(
                    'الجهاز: ${workshop.hwid}',
                    style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: AlMudirColors.textMuted),
                  ),
                  Text(
                    'إجمالي المدفوع: ${controller.formatNumber(workshop.totalPaid)} ج.س  •  الاشتراكات: ${workshop.approvedCount}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AlMudirColors.primary),
                  ),
                ],
              ),
            ),
            Expanded(
              child: history.isEmpty
                  ? const Center(
                      child: Text('لا توجد طلبات مسجلة لهذه الورشة بعد.', style: TextStyle(color: AlMudirColors.textMuted)),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: history.length,
                      itemBuilder: (_, idx) {
                        final r = history[idx];
                        final tone = switch (r.status) {
                          RequestStatus.approved => PillTone.ok,
                          RequestStatus.rejected => PillTone.danger,
                          RequestStatus.pending => PillTone.warn,
                        };
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          color: AlMudirColors.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(color: AlMudirColors.border),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '${r.planLabel} — ${controller.formatNumber(r.amount)} ج.س',
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                    StatusPill(text: r.status.labelAr, tone: tone),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('كود الدفع: ${r.paymentCode}', style: const TextStyle(fontSize: 12, fontFamily: 'monospace')),
                                    Text(
                                      'الانتهاء: ${r.planCode == 'lifetime' ? 'مدى الحياة' : (r.expiresOn ?? '—')}',
                                      style: const TextStyle(fontSize: 12, color: AlMudirColors.textMuted),
                                    ),
                                  ],
                                ),
                                if (r.status == RequestStatus.approved && (r.licenseText?.isNotEmpty ?? false)) ...[
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: () => controller.shareLicenseKey(r),
                                      icon: const Icon(Icons.share, size: 16),
                                      label: const Text('مشاركة ملف الترخيص (.key)'),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const Divider(height: 1, color: AlMudirColors.border),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      onRenew();
                    },
                    child: const Text('إصدار / تجديد اشتراك'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<bool?> showConfirmDeleteDialog({
  required BuildContext context,
  required String title,
  required String message,
}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.delete_outline, color: AlMudirColors.dangerFg),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('حذف'),
        ),
      ],
    ),
  );
}
