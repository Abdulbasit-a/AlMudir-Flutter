import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../components/common_widgets.dart';
import '../theme/app_theme.dart';
import 'app_controller.dart';

class RequestsScreen extends StatefulWidget {
  final AppController controller;
  final VoidCallback onOpenNewRequest;
  final ValueChanged<SubscriptionRequest> onEdit;
  final ValueChanged<SubscriptionRequest> onApprove;
  final ValueChanged<SubscriptionRequest> onReject;
  final ValueChanged<SubscriptionRequest> onDelete;

  const RequestsScreen({
    super.key,
    required this.controller,
    required this.onOpenNewRequest,
    required this.onEdit,
    required this.onApprove,
    required this.onReject,
    required this.onDelete,
  });

  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  String? _selectedId;
  late final TextEditingController _searchCtrl;

  static const _planFilterOptions = [
    'كل الباقات',
    'تجريبي',
    'شهري',
    '3 أشهر',
    '6 شهور',
    'سنوي',
    'مدى الحياة',
    'اختياري',
  ];

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.controller.searchQuery);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final filtered = c.requests.where((r) {
      if (c.requestSubTabPendingOnly && r.status != RequestStatus.pending) return false;
      if (c.selectedPlanFilter != 'كل الباقات' && !r.planLabel.startsWith(c.selectedPlanFilter)) {
        return false;
      }
      if (c.searchQuery.isNotEmpty) {
        final q = c.searchQuery.toLowerCase();
        if (!r.workshopName.toLowerCase().contains(q) &&
            !r.paymentCode.toLowerCase().contains(q) &&
            !r.hwid.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    final selected = filtered.where((r) => r.id == _selectedId).firstOrNull;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    KpiCard(title: 'الورش', value: c.workshopsCount.toString()),
                    const SizedBox(width: 8),
                    KpiCard(title: 'الاشتراكات النشطة', value: c.activeCount.toString(), valueColor: AlMudirColors.okFg),
                    const SizedBox(width: 8),
                    KpiCard(title: 'تنتهي قريبًا', value: c.expiringSoonCount.toString(), valueColor: AlMudirColors.warnFg),
                    const SizedBox(width: 8),
                    KpiCard(title: 'طلبات معلّقة', value: c.pendingCount.toString(), valueColor: AlMudirColors.primary),
                    const SizedBox(width: 8),
                    KpiCard(title: 'الإيرادات', value: '${c.totalRevenueFormatted} ج.س'),
                  ],
                ),
              ),
              if (!c.hasValidKey) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AlMudirColors.dangerBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: AlMudirColors.dangerFg),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'لم يتم استيراد المفتاح الخاص بعد. استورده من تبويب «النسخ والإعدادات» لتتمكن من إصدار التراخيص.',
                          style: TextStyle(fontSize: 12, color: AlMudirColors.dangerFg),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: widget.onOpenNewRequest,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('طلب جديد'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(value: true, label: Text('المعلّقة (${c.pendingCount})')),
                      const ButtonSegment(value: false, label: Text('الكل')),
                    ],
                    selected: {c.requestSubTabPendingOnly},
                    onSelectionChanged: (set) => c.setPendingOnly(set.first),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 13,
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: c.setSearchQuery,
                      decoration: const InputDecoration(
                        hintText: 'بحث بالورشة أو الكود أو الجهاز',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 10,
                    child: DropdownSelector<String>(
                      label: 'الباقة',
                      items: _planFilterOptions,
                      selectedItem: c.selectedPlanFilter,
                      itemLabel: (s) => s,
                      onItemSelected: c.setPlanFilter,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Column(
                    children: [
                      if (c.settings.showMascot) ...[
                        Image.asset('assets/images/mascot_inspect.png', height: 90),
                        const SizedBox(height: 10),
                      ],
                      const Text(
                        'لا توجد طلبات مطابقة حاليًا',
                        style: TextStyle(color: AlMudirColors.textMuted),
                      ),
                    ],
                  ),
                )
              else
                ...filtered.map((req) {
                  final isSelected = selected?.id == req.id;
                  final tone = switch (req.status) {
                    RequestStatus.approved => PillTone.ok,
                    RequestStatus.rejected => PillTone.danger,
                    RequestStatus.pending => PillTone.warn,
                  };
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: isSelected ? const Color(0xFFEFF6FF) : AlMudirColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: isSelected ? AlMudirColors.primary : AlMudirColors.border,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        setState(() {
                          _selectedId = isSelected ? null : req.id;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    req.workshopName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusPill(text: req.status.labelAr, tone: tone),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 12,
                              runSpacing: 4,
                              children: [
                                Text('الباقة: ${req.planLabel}', style: const TextStyle(fontSize: 13)),
                                Text(
                                  'المبلغ: ${c.formatNumber(req.amount)} ج.س',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: req.isAmountMismatched ? AlMudirColors.dangerFg : AlMudirColors.text,
                                  ),
                                ),
                                Text(
                                  'كود: ${req.paymentCode}',
                                  style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'الجهاز: ${req.hwid}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontFamily: 'monospace',
                                    color: AlMudirColors.textMuted,
                                  ),
                                ),
                                if (req.expiresOn != null || req.planCode == 'lifetime')
                                  Text(
                                    'الانتهاء: ${req.planCode == 'lifetime' ? 'مدى الحياة' : req.expiresOn}',
                                    style: const TextStyle(fontSize: 11, color: AlMudirColors.textMuted),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
        if (selected != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: const BoxDecoration(
              color: AlMudirColors.surface,
              border: Border(top: BorderSide(color: AlMudirColors.border)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (selected.status == RequestStatus.pending) ...[
                    FilledButton.icon(
                      onPressed: () => widget.onApprove(selected),
                      icon: const Icon(Icons.check, size: 16),
                      label: const Text('موافقة'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => widget.onReject(selected),
                      icon: const Icon(Icons.close, size: 16),
                      label: const Text('رفض'),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (selected.status == RequestStatus.approved && (selected.licenseText?.isNotEmpty ?? false)) ...[
                    FilledButton.icon(
                      onPressed: () => c.shareLicenseKey(selected),
                      icon: const Icon(Icons.share, size: 16),
                      label: const Text('مشاركة .key'),
                    ),
                    const SizedBox(width: 8),
                  ],
                  OutlinedButton.icon(
                    onPressed: () => widget.onEdit(selected),
                    icon: const Icon(Icons.edit, size: 16),
                    label: const Text('تعديل'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: AlMudirColors.dangerFg),
                    onPressed: () => widget.onDelete(selected),
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('حذف'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
