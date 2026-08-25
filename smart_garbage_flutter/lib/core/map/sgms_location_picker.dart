import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../theme.dart';
import 'sgms_base_map.dart';
import 'sgms_map_config.dart';
import 'sgms_map_utils.dart';

class SgmsLocationPicker extends StatefulWidget {
  final LatLng? initialLocation;
  final ValueChanged<LatLng> onLocationSelected;

  const SgmsLocationPicker({
    super.key,
    this.initialLocation,
    required this.onLocationSelected,
  });

  @override
  State<SgmsLocationPicker> createState() => _SgmsLocationPickerState();
}

class _SgmsLocationPickerState extends State<SgmsLocationPicker> {
  final MapController _mapController = MapController();
  late LatLng _selectedLocation;
  bool _isLocating = false;
  bool _isMapReady = false;

  @override
  void initState() {
    super.initState();
    _selectedLocation = (widget.initialLocation != null &&
            SgmsMapUtils.isValidLatLng(widget.initialLocation!.latitude, widget.initialLocation!.longitude))
        ? widget.initialLocation!
        : SgmsMapConfig.mumbaiCenter;

    debugPrint('[LOCATION-PICKER] Opened');
    debugPrint('[LOCATION-PICKER] Center: ${_selectedLocation.latitude}, ${_selectedLocation.longitude}');
  }

  Future<void> _detectGPSLocation() async {
    if (!_isMapReady || !mounted) return;
    try {
      setState(() => _isLocating = true);
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 5),
        );
        if (SgmsMapUtils.isValidLatLng(position.latitude, position.longitude)) {
          final userPoint = LatLng(position.latitude, position.longitude);
          // If within ~100km of Mumbai, center on user location
          const Distance distance = Distance();
          final d = distance.as(LengthUnit.Kilometer, userPoint, SgmsMapConfig.mumbaiCenter);
          if (d <= 100.0) {
            if (mounted) {
              setState(() {
                _selectedLocation = userPoint;
              });
            }
            if (_isMapReady) {
              _mapController.move(userPoint, 15.0);
            }
          }
        }
      }
    } catch (e) {
      debugPrint('[LOCATION-PICKER] GPS check fallback to Mumbai: $e');
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Select Location on Map', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text('Pan map to place pin over garbage location', style: TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Stack(
        children: [
          // Base SGMS Map
          SgmsBaseMap(
            mapController: _mapController,
            initialCenter: _selectedLocation,
            initialZoom: SgmsMapConfig.defaultZoom,
            onMapReady: () {
              if (mounted) {
                setState(() => _isMapReady = true);
              }
            },
            onPositionChanged: (camera, hasGesture) {
              if (mounted) {
                setState(() {
                  _selectedLocation = camera.center;
                });
              }
            },
            onRecenter: () => _detectGPSLocation(),
          ),

          // Center Location Target Pin
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 36.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: AppTheme.error,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 4))],
                    ),
                    child: const Icon(
                      Icons.delete_forever_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  Container(
                    width: 4,
                    height: 14,
                    color: AppTheme.error,
                  ),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.black45,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // GPS Loader Overlay
          if (_isLocating)
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.surface.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                    SizedBox(width: 8),
                    Text('Detecting GPS location...', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
            ),

          // Bottom Confirmation Panel
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              elevation: 8,
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.my_location_rounded, color: AppTheme.primary, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Selected Coordinates:\n${_selectedLocation.latitude.toStringAsFixed(6)}, ${_selectedLocation.longitude.toStringAsFixed(6)}',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          debugPrint('[LOCATION-PICKER] Selected latitude: ${_selectedLocation.latitude}');
                          debugPrint('[LOCATION-PICKER] Selected longitude: ${_selectedLocation.longitude}');
                          widget.onLocationSelected(_selectedLocation);
                          Navigator.pop(context);
                        },
                        icon: const Icon(Icons.check_circle_rounded),
                        label: const Text('Confirm Selected Location'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
