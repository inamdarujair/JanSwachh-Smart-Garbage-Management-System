import 'package:flutter/material.dart';
import '../../shared/widgets/placeholder_screen.dart';

class CctvMonitorScreen extends StatelessWidget {
  const CctvMonitorScreen({super.key});
  @override
  Widget build(BuildContext context) => const PlaceholderScreen(
        title: 'CCTV Monitor (Demo)',
        icon: Icons.videocam_rounded,
        phase: 'Phase 9',
        description: 'Demo-mode illegal dumping detection feed and event log.',
      );
}