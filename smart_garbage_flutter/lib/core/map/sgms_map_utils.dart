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
    if (coordinates.length < 2) return SgmsMapConfig.thaneCenter;
    final double lng = (coordinates[0] as num).toDouble();
    final double lat = (coordinates[1] as num).toDouble();
    if (!isValidLatLng(lat, lng)) return SgmsMapConfig.thaneCenter;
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

  /// Strict check: check if coordinates lie strictly within Thane District bounding box
  static bool isThaneLatLng(double lat, double lng) {
    return lat.isFinite &&
        lng.isFinite &&
        lat >= 19.10 &&
        lat <= 19.35 &&
        lng >= 72.90 &&
        lng <= 73.15 &&
        !(lat == 0.0 && lng == 0.0);
  }

  /// Safely adjust camera around Thane GVP points with detailed debug logging
  static void fitMapCamera(MapController controller, List<LatLng> points, {String screenName = 'UnknownScreen'}) {
    final validPoints = points.where((p) => isThaneLatLng(p.latitude, p.longitude)).toList();
    debugPrint('[MAP DEBUG] Screen: $screenName');
    debugPrint('[MAP DEBUG] Total input points: ${points.length}, Valid Thane points: ${validPoints.length}');

    if (validPoints.isEmpty) {
      debugPrint('[MAP DEBUG] No valid Thane points. Moving camera to default Thane center: ${SgmsMapConfig.thaneCenter}');
      try {
        controller.move(SgmsMapConfig.thaneCenter, SgmsMapConfig.defaultZoom);
        debugPrint('[MAP DEBUG] Camera moved to default Thane center: ${SgmsMapConfig.thaneCenter}, Zoom: ${SgmsMapConfig.defaultZoom}');
      } catch (e) {
        debugPrint('[MAP DEBUG] Controller move failed (map unmounted/not ready): $e');
      }
      return;
    }

    debugPrint('[MAP DEBUG] First GVP coordinate: ${validPoints.first}');
    debugPrint('[MAP DEBUG] Last GVP coordinate: ${validPoints.last}');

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

    debugPrint('[MAP DEBUG] Calculated bounds: Lat([$minLat, $maxLat]), Lng([$minLng, $maxLng])');
    debugPrint('[MAP DEBUG] Calculated center: $center');

    // Dynamic zoom focused on Thane
    double latDiff = maxLat - minLat;
    double lngDiff = maxLng - minLng;
    double maxSpread = latDiff > lngDiff ? latDiff : lngDiff;

    double targetZoom = 12.8;
    if (maxSpread > 0.20) {
      targetZoom = 12.0;
    } else if (maxSpread > 0.12) {
      targetZoom = 12.5;
    } else if (maxSpread < 0.02) {
      targetZoom = 14.5;
    }

    debugPrint('[MAP DEBUG] Camera fit requested -> Center: $center, Target Zoom: $targetZoom');
    try {
      controller.move(center, targetZoom);
      debugPrint('[MAP DEBUG] Camera final center set to: $center, Zoom: $targetZoom');
    } catch (e) {
      debugPrint('[MAP DEBUG] Controller move failed: $e');
    }
  }
}
