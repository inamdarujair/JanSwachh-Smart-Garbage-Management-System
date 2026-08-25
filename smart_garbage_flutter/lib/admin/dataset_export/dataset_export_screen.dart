import 'package:flutter/material.dart';
import '../../shared/widgets/placeholder_screen.dart';

class DatasetExportScreen extends StatelessWidget {
  const DatasetExportScreen({super.key});
  @override
  Widget build(BuildContext context) => const PlaceholderScreen(
        title: 'Dataset Export',
        icon: Icons.download_rounded,
        phase: 'Phase 10',
        description: 'Export complaints and events as CSV or JSON.',
      );
}