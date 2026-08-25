import 'package:latlong2/latlong.dart';

class SgmsMapConfig {
  static const LatLng mumbaiCenter = LatLng(19.0760, 72.8777);
  static const double defaultZoom = 11.5;
  static const double minZoom = 10.5;
  static const double maxZoom = 18.0;
  static const String osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String userAgentPackageName = 'com.sgms.app';
}
