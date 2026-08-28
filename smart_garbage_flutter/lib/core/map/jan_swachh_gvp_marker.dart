import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import '../theme.dart';

/// Single, Unified & Compact GVP Map Marker Component for JanSwachh.
/// Performance-optimized for rendering 245+ GVP locations seamlessly across Thane.
///
/// Visual Dimensions:
/// - Normal: ~15px width x ~22px height (Compact, crisp)
/// - Selected: ~19px width x ~28px height (Subtle scale & halo glow)
/// - Touch Target: 36px x 40px (Comfortable, reliable tap target)
class JanSwachhGvpMarker extends StatelessWidget {
  final bool isSelected;
  final VoidCallback? onTap;

  const JanSwachhGvpMarker({
    super.key,
    this.isSelected = false,
    this.onTap,
  });

  /// Factory helper to build a FlutterMap [Marker] with invisible touch padding.
  static Marker buildMarker({
    required LatLng point,
    VoidCallback? onTap,
    bool isSelected = false,
    Key? key,
  }) {
    final double hitWidth = isSelected ? 42.0 : 36.0;
    final double hitHeight = isSelected ? 46.0 : 40.0;

    return Marker(
      key: key,
      point: point,
      width: hitWidth,
      height: hitHeight,
      alignment: Alignment.topCenter,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: JanSwachhGvpMarker(
          isSelected: isSelected,
          onTap: onTap,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double pinWidth = isSelected ? 19.0 : 15.0;
    final double pinHeight = isSelected ? 27.0 : 22.0;
    final double innerBadgeSize = isSelected ? 11.5 : 9.0;
    final double iconSize = isSelected ? 8.0 : 6.0;

    return SizedBox(
      width: isSelected ? 42.0 : 36.0,
      height: isSelected ? 46.0 : 40.0,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          // Small grounding soft shadow at the pin base tip
          Positioned(
            bottom: isSelected ? 2 : 3,
            child: Container(
              width: isSelected ? 11 : 8,
              height: isSelected ? 3.5 : 2.5,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                boxShadow: [
                  BoxShadow(
                    color: isSelected
                        ? AppTheme.primary.withValues(alpha: 0.4)
                        : Colors.black.withValues(alpha: 0.22),
                    blurRadius: isSelected ? 4 : 2,
                    spreadRadius: isSelected ? 1 : 0,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),

          // Lightweight Teardrop Pin Silhouette
          CustomPaint(
            size: Size(pinWidth, pinHeight),
            painter: _JanSwachhCompactPinPainter(
              isSelected: isSelected,
              primaryColor: AppTheme.primary,
              deepTeal: const Color(0xFF0F4C5C),
            ),
          ),

          // Inner White Circular Badge with Waste-Bin Icon
          Positioned(
            top: isSelected ? 3.5 : 2.5,
            child: Container(
              width: innerBadgeSize,
              height: innerBadgeSize,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Icon(
                  Icons.delete_outline_rounded,
                  size: iconSize,
                  color: AppTheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Highly efficient CustomPainter for the compact JanSwachh Teardrop Pin Silhouette.
class _JanSwachhCompactPinPainter extends CustomPainter {
  final bool isSelected;
  final Color primaryColor;
  final Color deepTeal;

  const _JanSwachhCompactPinPainter({
    required this.isSelected,
    required this.primaryColor,
    required this.deepTeal,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final double r = w / 2;

    // Optional Outer Glow Ring for Selected State
    if (isSelected) {
      final Paint glowPaint = Paint()
        ..color = primaryColor.withValues(alpha: 0.30)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(r, r), r + 3.0, glowPaint);
    }

    // Teardrop Pin Silhouette Path
    final Path pinPath = Path();
    pinPath.moveTo(r, h - 1); // Bottom tip
    pinPath.cubicTo(
      w * 0.05, h * 0.55,
      0, h * 0.4,
      0, r,
    );
    pinPath.arcTo(
      Rect.fromLTWH(0, 0, w, w),
      3.14159,
      3.14159,
      false,
    );
    pinPath.cubicTo(
      w, h * 0.4,
      w * 0.95, h * 0.55,
      r, h - 1,
    );
    pinPath.close();

    // Solid/Subtle Teal Fill (Optimized rendering for 245 pins)
    final Paint fillPaint = Paint()
      ..color = isSelected ? primaryColor : deepTeal
      ..style = PaintingStyle.fill;

    // Crisp White Outline Border
    final Paint borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = isSelected ? 1.5 : 1.0;

    canvas.drawPath(pinPath, fillPaint);
    canvas.drawPath(pinPath, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _JanSwachhCompactPinPainter oldDelegate) {
    return oldDelegate.isSelected != isSelected ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.deepTeal != deepTeal;
  }
}
