import 'package:flutter/material.dart';
import '../../shared/widgets/placeholder_screen.dart';

class WorkerRouteScreen extends StatelessWidget {
  const WorkerRouteScreen({super.key});
  @override
  Widget build(BuildContext context) => const PlaceholderScreen(
        title: 'Optimized Route',
        icon: Icons.map_rounded,
        phase: 'Phase 7',
        description: 'AI-optimized route for your assignments on a live map.',
      );
}