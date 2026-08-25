import 'package:flutter/material.dart';
import '../../shared/widgets/placeholder_screen.dart';

class ComplaintNewScreen extends StatelessWidget {
  const ComplaintNewScreen({super.key});
  @override
  Widget build(BuildContext context) => const PlaceholderScreen(
        title: 'New Complaint',
        icon: Icons.report_problem_rounded,
        phase: 'Phase 3',
        description: 'Capture photo, GPS location, category and description.',
      );
}