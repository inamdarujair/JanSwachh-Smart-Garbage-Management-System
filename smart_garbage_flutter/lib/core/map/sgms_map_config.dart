import 'package:latlong2/latlong.dart';

class SgmsMapConfig {
  static const LatLng thaneCenter = LatLng(19.2080, 72.9800);
  static const LatLng defaultCenter = thaneCenter;
  static const LatLng mumbaiCenter = thaneCenter; // Fallback alias pointing to Thane center
  static const double defaultZoom = 12.0;
  static const double minZoom = 10.0;
  static const double maxZoom = 18.0;
  static const String osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String userAgentPackageName = 'com.sgms.app';
}
