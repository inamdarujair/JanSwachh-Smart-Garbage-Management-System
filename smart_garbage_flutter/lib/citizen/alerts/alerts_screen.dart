import 'package:flutter/material.dart';
import '../../shared/widgets/placeholder_screen.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});
  @override
  Widget build(BuildContext context) => const PlaceholderScreen(
        title: 'Alerts',
        icon: Icons.notifications_rounded,
        phase: 'Phase 7',
        description: 'Weather alerts and push notification feed.',
      );
}