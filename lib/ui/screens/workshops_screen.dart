import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../components/common_widgets.dart';
import '../theme/app_theme.dart';
import 'app_controller.dart';

class WorkshopsScreen extends StatefulWidget {
  final AppController controller;
  final VoidCallback onOpenRegisterWorkshop;
  final ValueChanged<WorkshopSummary> onEditWorkshop;
  final ValueChanged<WorkshopSummary> onDeleteWorkshop;
  final ValueChanged<WorkshopSummary> onOpenHistory;

  const WorkshopsScreen({
    super.key,
    required this.controller,
    required this.onOpenRegisterWorkshop,
    required this.onEditWorkshop,
    required this.onDeleteWorkshop,
    required this.onOpenHistory,
  });

  @override
  State<WorkshopsScreen> createState() => _WorkshopsScreenState();
}

class _WorkshopsScreenState extends State<WorkshopsScreen> {
  String? _selectedHwid;
  late final TextEditingController _searchCtrl;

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
    final locationOptions = ['كل المواقع', ...c.locations];

    final filtered = c.workshops.where((w) {
      if (c.selectedLocationFilter != 'كل المواقع' &&
          w.location.toLowerCase() != c.selectedLocationFilter.toLowerCase()) {
        return false;
      }
      if (c.searchQuery.isNotEmpty) {
        final q = c.searchQuery.toLowerCase();
        if (!w.workshopName.toLowerCase().contains(q) &&
            !w.phone.toLowerCase().contains(q) &&
            !w.location.toLowerCase().contains(q) &&
            !w.hwid.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    final selected = filtered.where((w) => w.hwid == _selectedHwid).firstOrNull;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: widget.onOpenRegisterWorkshop,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('تسجيل ورشة'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: c.exportAndShareCsv,
                    icon: const Icon(Icons.share, size: 16),
                    label: const Text('تصدير CSV'),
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
                        hintText: 'بحث بالورشة أو الهاتف أو الجهاز',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 10,
                    child: DropdownSelector<String>(
                      label: 'الموقع',
                      items: locationOptions,
                      selectedItem: locationOptions.contains(c.selectedLocationFilter)
                          ? c.selectedLocationFilter
                          : 'كل المواقع',
                      itemLabel: (s) => s,
                      onItemSelected: c.setLocationFilter,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Text('لا توجد ورش مطابقة.', style: TextStyle(color: AlMudirColors.textMuted)),
                  ),
                )
              else
                ...filtered.map((w) {
                  final isSelected = selected?.hwid == w.hwid;
                  final (statusText, tone) = _computeWorkshopStatus(w, today);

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
                          _selectedHwid = isSelected ? null : w.hwid;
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
                                    w.workshopName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusPill(text: statusText, tone: tone),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 12,
                              runSpacing: 4,
                              children: [
                                Text('الموقع: ${w.location}', style: const TextStyle(fontSize: 13)),
                                if (w.phone.isNotEmpty)
                                  Text('الهاتف: ${w.phone}', style: const TextStyle(fontSize: 13)),
                                Text(
                                  'المدفوع: ${c.formatNumber(w.totalPaid)} ج.س',
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'الجهاز: ${w.hwid}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontFamily: 'monospace',
                                    color: AlMudirColors.textMuted,
                                  ),
                                ),
                                Text(
                                  'الانتهاء: ${w.hasLifetimeLicense ? 'مدى الحياة' : (w.lastExpiresOn ?? '—')}',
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
            child: Row(
              children: [
                FilledButton.icon(
                  onPressed: () => widget.onOpenHistory(selected),
                  icon: const Icon(Icons.history, size: 16),
                  label: const Text('سجل الورشة'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => widget.onEditWorkshop(selected),
                  icon: const Icon(Icons.edit, size: 16),
                  label: const Text('تعديل'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: AlMudirColors.dangerFg),
                  onPressed: () => widget.onDeleteWorkshop(selected),
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('حذف'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  (String, PillTone) _computeWorkshopStatus(WorkshopSummary w, DateTime today) {
    if (w.hasLifetimeLicense) return ('مدى الحياة', PillTone.ok);
    if (w.lastExpiresOn != null && w.lastExpiresOn!.isNotEmpty) {
      final exp = DateTime.tryParse(w.lastExpiresOn!);
      if (exp != null) {
        if (exp.isBefore(today)) return ('منتهي', PillTone.danger);
        if (exp.difference(today).inDays <= 7) return ('ينتهي قريبًا', PillTone.warn);
        return ('نشط', PillTone.ok);
      }
    }
    if (w.latestStatus == RequestStatus.pending) return ('طلب معلّق', PillTone.warn);
    return ('غير مفعّل', PillTone.mute);
  }
}
