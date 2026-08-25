import 'package:flutter/material.dart';
import '../../shared/widgets/placeholder_screen.dart';

class AnprLogScreen extends StatelessWidget {
  const AnprLogScreen({super.key});
  @override
  Widget build(BuildContext context) => const PlaceholderScreen(
        title: 'ANPR Log (Demo)',
        icon: Icons.directions_car_rounded,
        phase: 'Phase 9',
        description: 'License plate recognition log. Requires legal authorization.',
      );
}