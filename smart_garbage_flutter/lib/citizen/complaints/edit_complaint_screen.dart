import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/app_text_field.dart';
import '../../shared/components/buttons.dart';
import '../../shared/components/section_header.dart';
import '../../shared/models/complaint_model.dart';
import '../../shared/providers/complaint_provider.dart';

class EditComplaintScreen extends ConsumerStatefulWidget {
  final ComplaintModel complaint;

  const EditComplaintScreen({super.key, required this.complaint});

  @override
  ConsumerState<EditComplaintScreen> createState() => _EditComplaintScreenState();
}

class _EditComplaintScreenState extends ConsumerState<EditComplaintScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _descriptionController;
  late TextEditingController _addressController;
  late TextEditingController _latController;
  late TextEditingController _lngController;

  late String _selectedCategory;
  bool _isLoading = false;

  final List<String> _categories = [
    'General Waste',
    'Recyclables',
    'Hazardous',
    'Organic',
    'Other'
  ];

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.complaint.category;
    _descriptionController = TextEditingController(text: widget.complaint.description);
    _addressController = TextEditingController(text: widget.complaint.address);
    _latController = TextEditingController(text: widget.complaint.location.latitude.toString());
    _lngController = TextEditingController(text: widget.complaint.location.longitude.toString());
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _addressController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  Future<void> _handleSaveChanges() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final lat = double.tryParse(_latController.text.trim());
      final lng = double.tryParse(_lngController.text.trim());

      final updatedComplaint = await ref.read(complaintListProvider.notifier).updateComplaint(
        id: widget.complaint.id,
        category: _selectedCategory,
        description: _descriptionController.text.trim(),
        address: _addressController.text.trim(),
        latitude: lat,
        longitude: lng,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Complaint updated successfully'),
          backgroundColor: AppTheme.success,
        ),
      );

      Navigator.pop(context, updatedComplaint);
    } catch (e) {
      if (!mounted) return;
      final errorMessage = e.toString().replaceAll('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: AppTheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Edit Complaint'),
        backgroundColor: AppTheme.surface,
        elevation: 0,
        scrolledUnderElevation: 2,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionHeader(title: 'Submitted Photo', subtitle: 'Photo cannot be changed after submission'),
              const SizedBox(height: 16),
              
              // Photo section (Read-only notice)
              AppCard(
                padding: const EdgeInsets.all(20),
                elevation: 0,
                borderSide: BorderSide(color: AppTheme.onSurface.withValues(alpha: 0.1)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.network(
                        widget.complaint.imageUrl,
                        height: 200,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          height: 200,
                          color: AppTheme.surfaceVariant,
                          child: Center(
                            child: Icon(Icons.image_rounded, size: 48, color: AppTheme.onSurface.withValues(alpha: 0.5)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.warning.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.warning.withValues(alpha: 0.3)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.lock_outline_rounded, size: 24, color: AppTheme.warning),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Photo evidence is securely locked to maintain authenticity.',
                              style: TextStyle(
                                color: AppTheme.onBackground,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              
              const SectionHeader(title: 'Details', subtitle: 'Update information about the complaint'),
              const SizedBox(height: 16),

              // Category dropdown
              AppCard(
                padding: const EdgeInsets.all(20),
                elevation: 0,
                borderSide: BorderSide(color: AppTheme.onSurface.withValues(alpha: 0.1)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Category', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _categories.contains(_selectedCategory) ? _selectedCategory : _categories.first,
                      icon: Icon(Icons.arrow_drop_down_rounded, color: AppTheme.onSurface.withValues(alpha: 0.5)),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: AppTheme.background,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppTheme.onSurface.withValues(alpha: 0.1)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppTheme.onSurface.withValues(alpha: 0.1)),
                        ),
                      ),
                      items: _categories
                          .map((cat) => DropdownMenuItem(value: cat, child: Text(cat, style: const TextStyle(fontWeight: FontWeight.w500))))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedCategory = val);
                      },
                    ),
                    const SizedBox(height: 24),
                    const Text('Description', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _descriptionController,
                      label: 'Description',
                      hint: 'Enter updated description',
                      maxLines: 4,
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'Please provide a description';
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              const SectionHeader(title: 'Location Data', subtitle: 'Update the address and coordinates'),
              const SizedBox(height: 16),

              // Location input & Coordinates
              AppCard(
                padding: const EdgeInsets.all(20),
                elevation: 0,
                borderSide: BorderSide(color: AppTheme.onSurface.withValues(alpha: 0.1)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Location / Address', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _addressController,
                      label: 'Location / Address',
                      hint: 'Enter updated address or location detail',
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Latitude', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                              const SizedBox(height: 12),
                              AppTextField(
                                controller: _latController,
                                label: 'Latitude',
                                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Longitude', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                              const SizedBox(height: 12),
                              AppTextField(
                                controller: _lngController,
                                label: 'Longitude',
                                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            )
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _isLoading ? null : () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  side: BorderSide(color: AppTheme.onSurface.withValues(alpha: 0.2)),
                  foregroundColor: AppTheme.onSurface,
                ),
                child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: PrimaryButton(
                text: 'Save',
                onPressed: _isLoading ? null : _handleSaveChanges,
                isLoading: _isLoading,
                icon: Icons.save_rounded,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
