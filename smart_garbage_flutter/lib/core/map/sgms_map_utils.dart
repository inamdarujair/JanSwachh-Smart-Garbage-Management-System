import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'sgms_map_config.dart';

class SgmsMapUtils {
  /// Check if coordinates are finite, within normal range, and non-zero
  static bool isValidLatLng(double lat, double lng) {
    return lat.isFinite &&
        lng.isFinite &&
        lat >= -90.0 &&
        lat <= 90.0 &&
        lat >= 18.0 &&
        lat <= 20.5 &&
        lng >= 72.0 &&
        lng <= 73.5 &&
        !(lat == 0.0 && lng == 0.0);
  }

  /// Convert GeoJSON coordinates [longitude, latitude] to Flutter LatLng(latitude, longitude)
  static LatLng geoJsonToLatLng(List<dynamic> coordinates) {
    if (coordinates.length < 2) return SgmsMapConfig.mumbaiCenter;
    final double lng = (coordinates[0] as num).toDouble();
    final double lat = (coordinates[1] as num).toDouble();
    if (!isValidLatLng(lat, lng)) return SgmsMapConfig.mumbaiCenter;
    return LatLng(lat, lng);
  }

  /// Convert Flutter LatLng to GeoJSON [longitude, latitude]
  static List<double> latLngToGeoJson(LatLng point) {
    return [point.longitude, point.latitude];
  }

  /// Calculate color for density levels
  static Color getDensityColor(String level) {
    switch (level.toUpperCase()) {
      case 'CRITICAL':
        return const Color(0xFF900C3F); // Dark Red / Maroon
      case 'VERY_HIGH':
        return const Color(0xFFE74C3C); // Red
      case 'HIGH':
        return const Color(0xFFE67E22); // Orange
      case 'MODERATE':
        return const Color(0xFFF1C40F); // Yellow
      case 'LOW':
      default:
        return const Color(0xFF2ECC71); // Green
    }
  }

  /// Safely adjust camera around Mumbai points without zooming out to India/world
  static void fitMapCamera(MapController controller, List<LatLng> points) {
    final validPoints = points.where((p) => isValidLatLng(p.latitude, p.longitude)).toList();
    if (validPoints.isEmpty) {
      controller.move(SgmsMapConfig.mumbaiCenter, SgmsMapConfig.defaultZoom);
      return;
    }

    double minLat = validPoints.first.latitude;
    double maxLat = validPoints.first.latitude;
    double minLng = validPoints.first.longitude;
    double maxLng = validPoints.first.longitude;

    for (var p in validPoints) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }

    final centerLat = (minLat + maxLat) / 2;
    final centerLng = (minLng + maxLng) / 2;
    final center = LatLng(centerLat, centerLng);

    // Keep camera center inside Mumbai region
    if (isValidLatLng(center.latitude, center.longitude)) {
      controller.move(center, SgmsMapConfig.defaultZoom);
    } else {
      controller.move(SgmsMapConfig.mumbaiCenter, SgmsMapConfig.defaultZoom);
    }
  }
}
