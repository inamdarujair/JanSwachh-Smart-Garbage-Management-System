import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme.dart';
import '../models/cctv_models.dart';
import '../providers/cctv_provider.dart';

class CctvFilterSheet extends ConsumerStatefulWidget {
  const CctvFilterSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const CctvFilterSheet(),
    );
  }

  @override
  ConsumerState<CctvFilterSheet> createState() => _CctvFilterSheetState();
}

class _CctvFilterSheetState extends ConsumerState<CctvFilterSheet> {
  String? _selectedCategory;
  CctvVideoStatus? _selectedStatus;
  ComplaintLinkStatus? _selectedComplaintStatus;
  DateTime? _dateFrom;
  DateTime? _dateTo;

  @override
  void initState() {
    super.initState();
    final currentFilters = ref.read(cctvProvider).filters;
    _selectedCategory = currentFilters.category;
    _selectedStatus = currentFilters.status;
    _selectedComplaintStatus = currentFilters.complaintStatus;
    _dateFrom = currentFilters.dateFrom;
    _dateTo = currentFilters.dateTo;
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: (_dateFrom != null && _dateTo != null)
          ? DateTimeRange(start: _dateFrom!, end: _dateTo!)
          : null,
    );
    if (picked != null) {
      setState(() {
        _dateFrom = picked.start;
        _dateTo = picked.end;
      });
    }
  }

  void _apply() {
    final notifier = ref.read(cctvProvider.notifier);
    notifier.setCategoryFilter(_selectedCategory);
    notifier.setStatusFilter(_selectedStatus);
    notifier.setComplaintStatusFilter(_selectedComplaintStatus);
    notifier.setDateFilter(_dateFrom, _dateTo);
    Navigator.pop(context);
  }

  void _reset() {
    ref.read(cctvProvider.notifier).clearAllFilters();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.onSurface.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Filter Surveillance Data',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.onBackground,
                  ),
                ),
                TextButton(
                  onPressed: _reset,
                  child: const Text('Reset All', style: TextStyle(color: AppTheme.error)),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Detection Category
            const Text(
              'Incident Category',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All Categories'),
                  selected: _selectedCategory == null,
                  onSelected: (val) => setState(() => _selectedCategory = null),
                ),
                ChoiceChip(
                  label: const Text('Garbage Accumulation'),
                  selected: _selectedCategory == 'garbageAccumulation',
                  onSelected: (val) => setState(() => _selectedCategory = val ? 'garbageAccumulation' : null),
                ),
                ChoiceChip(
                  label: const Text('Potential Dumping'),
                  selected: _selectedCategory == 'dumpingActivity',
                  onSelected: (val) => setState(() => _selectedCategory = val ? 'dumpingActivity' : null),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Video Status
            const Text(
              'Processing Status',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _selectedStatus == null,
                  onSelected: (val) => setState(() => _selectedStatus = null),
                ),
                ...CctvVideoStatus.values.map((s) {
                  return ChoiceChip(
                    label: Text(s.label),
                    selected: _selectedStatus == s,
                    onSelected: (val) => setState(() => _selectedStatus = val ? s : null),
                  );
                }),
              ],
            ),
            const SizedBox(height: 20),

            // Date Range
            const Text(
              'Surveillance Date Range',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.onBackground),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _pickDateRange,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.onSurface.withValues(alpha: 0.15)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_rounded, size: 18, color: AppTheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        (_dateFrom != null && _dateTo != null)
                            ? '${DateFormat('dd MMM yyyy').format(_dateFrom!)} — ${DateFormat('dd MMM yyyy').format(_dateTo!)}'
                            : 'Select date range (All dates active)',
                        style: TextStyle(
                          fontSize: 13,
                          color: (_dateFrom != null) ? AppTheme.onBackground : AppTheme.onSurface,
                          fontWeight: (_dateFrom != null) ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    ),
                    if (_dateFrom != null)
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() {
                          _dateFrom = null;
                          _dateTo = null;
                        }),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Apply Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _apply,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Apply Filters', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
