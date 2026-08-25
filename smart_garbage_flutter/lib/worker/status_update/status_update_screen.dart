import 'package:flutter/material.dart';
import '../../shared/widgets/placeholder_screen.dart';

class StatusUpdateScreen extends StatelessWidget {
  const StatusUpdateScreen({super.key});
  @override
  Widget build(BuildContext context) => const PlaceholderScreen(
        title: 'Status Update',
        icon: Icons.update_rounded,
        phase: 'Phase 5',
        description: 'Mark complaints as in-progress or completed.',
      );
}