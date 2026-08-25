import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../shared/models/density_model.dart';

typedef OnZoneTapCallback = void Function(DensityZoneModel zone);

class SgmsHeatmapLayer extends StatelessWidget {
  final List<DensityZoneModel> zones;
  final int maxComplaintCount;
  final OnZoneTapCallback? onZoneTap;

  const SgmsHeatmapLayer({
    super.key,
    required this.zones,
    required this.maxComplaintCount,
    this.onZoneTap,
  });

  @override
  Widget build(BuildContext context) {
    final maxCount = maxComplaintCount > 0 ? maxComplaintCount : 1;
    final heatCircles = <CircleMarker>[];
    final touchTargets = <Marker>[];

    for (var zone in zones) {
      final point = LatLng(zone.latitude, zone.longitude);
      final intensity = (zone.complaintCount / maxCount).clamp(0.05, 1.0);

      // Smooth multi-stop GIS heat gradient scaling with complaint count intensity
      final outerRadius = 380.0 + (intensity * 920.0);
      final midRadius = outerRadius * 0.65;
      final innerRadius = outerRadius * 0.35;

      // 1. Base outer heat aura (Low - Green)
      heatCircles.add(
        CircleMarker(
          point: point,
          radius: outerRadius,
          useRadiusInMeter: true,
          color: const Color(0xFF2ECC71).withValues(alpha: (0.15 + (intensity * 0.15))),
          borderColor: const Color(0xFF2ECC71).withValues(alpha: 0.25),
          borderStrokeWidth: 1.0,
        ),
      );

      // 2. Mid heat aura (Moderate - Yellow & High - Orange)
      if (intensity >= 0.15 || zone.complaintCount >= 3) {
        heatCircles.add(
          CircleMarker(
            point: point,
            radius: midRadius,
            useRadiusInMeter: true,
            color: const Color(0xFFF1C40F).withValues(alpha: (0.25 + (intensity * 0.20))),
            borderColor: Colors.transparent,
          ),
        );
      }

      // 3. Core intense heat hotspot (Very High - Red & Critical - Dark Red)
      if (intensity >= 0.35 || zone.complaintCount >= 6) {
        final coreColor = zone.densityLevel == 'CRITICAL'
            ? const Color(0xFF900C3F)
            : (zone.densityLevel == 'VERY_HIGH'
                ? const Color(0xFFE74C3C)
                : const Color(0xFFE67E22));

        heatCircles.add(
          CircleMarker(
            point: point,
            radius: innerRadius,
            useRadiusInMeter: true,
            color: coreColor.withValues(alpha: (0.45 + (intensity * 0.35))),
            borderColor: coreColor.withValues(alpha: 0.6),
            borderStrokeWidth: 1.5,
          ),
        );
      }

      // Transparent Touch Target Marker (NO NUMBERED PINS ON HEATMAP VIEW!)
      touchTargets.add(
        Marker(
          point: point,
          width: 60,
          height: 60,
          child: GestureDetector(
            onTap: () {
              if (onZoneTap != null) onZoneTap!(zone);
            },
            child: Container(
              color: Colors.transparent,
            ),
          ),
        ),
      );
    }

    return Stack(
      children: [
        CircleLayer(circles: heatCircles),
        MarkerLayer(markers: touchTargets),
      ],
    );
  }
}

/// Floating Heat Gradient Legend
class SgmsHeatmapLegend extends StatelessWidget {
  const SgmsHeatmapLegend({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('COMPLAINT DENSITY HEATMAP',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
              Text('LOW → CRITICAL',
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Colors.grey)),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            height: 8,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF2ECC71), // Low
                  Color(0xFFF1C40F), // Moderate
                  Color(0xFFE67E22), // High
                  Color(0xFFE74C3C), // Very High
                  Color(0xFF900C3F), // Critical
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Low', style: TextStyle(fontSize: 9, color: Color(0xFF2ECC71), fontWeight: FontWeight.bold)),
              Text('Moderate', style: TextStyle(fontSize: 9, color: Color(0xFFF1C40F), fontWeight: FontWeight.bold)),
              Text('High', style: TextStyle(fontSize: 9, color: Color(0xFFE67E22), fontWeight: FontWeight.bold)),
              Text('Very High', style: TextStyle(fontSize: 9, color: Color(0xFFE74C3C), fontWeight: FontWeight.bold)),
              Text('Critical', style: TextStyle(fontSize: 9, color: Color(0xFF900C3F), fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }
}
