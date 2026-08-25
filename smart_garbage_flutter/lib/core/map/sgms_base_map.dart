import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'sgms_map_config.dart';

class SgmsBaseMap extends StatefulWidget {
  final MapController mapController;
  final LatLng initialCenter;
  final double initialZoom;
  final List<Widget> children;
  final Function(TapPosition tapPosition, LatLng point)? onTap;
  final PositionCallback? onPositionChanged;
  final VoidCallback? onMapReady;
  final bool showControls;
  final VoidCallback? onRecenter;
  final Widget? floatingOverlay;

  const SgmsBaseMap({
    super.key,
    required this.mapController,
    this.initialCenter = SgmsMapConfig.mumbaiCenter,
    this.initialZoom = SgmsMapConfig.defaultZoom,
    this.children = const [],
    this.onTap,
    this.onPositionChanged,
    this.onMapReady,
    this.showControls = true,
    this.onRecenter,
    this.floatingOverlay,
  });

  @override
  State<SgmsBaseMap> createState() => _SgmsBaseMapState();
}

class _SgmsBaseMapState extends State<SgmsBaseMap> {
  bool _isMapReady = false;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        FlutterMap(
          mapController: widget.mapController,
          options: MapOptions(
            initialCenter: widget.initialCenter,
            initialZoom: widget.initialZoom,
            minZoom: SgmsMapConfig.minZoom,
            maxZoom: SgmsMapConfig.maxZoom,
            onTap: widget.onTap,
            onPositionChanged: (camera, hasGesture) {
              if (widget.onPositionChanged != null) {
                widget.onPositionChanged!(camera, hasGesture);
              }
            },
            onMapReady: () {
              if (mounted) {
                setState(() => _isMapReady = true);
                if (widget.onMapReady != null) {
                  widget.onMapReady!();
                }
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: SgmsMapConfig.osmTileUrl,
              userAgentPackageName: SgmsMapConfig.userAgentPackageName,
            ),
            ...widget.children,
          ],
        ),

        // Optional Floating Overlay (e.g. Heatmap Legend, Timestamps)
        if (widget.floatingOverlay != null) widget.floatingOverlay!,

        // Standard Map Floating Controls
        if (widget.showControls)
          Positioned(
            right: 12,
            bottom: 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton(
                  heroTag: 'sgms_zoom_in_${identityHashCode(widget)}',
                  mini: true,
                  onPressed: !_isMapReady
                      ? null
                      : () {
                          try {
                            widget.mapController.move(
                              widget.mapController.camera.center,
                              widget.mapController.camera.zoom + 1,
                            );
                          } catch (e) {
                            debugPrint('[SGMS-MAP] Controller not ready: $e');
                          }
                        },
                  child: const Icon(Icons.add),
                ),
                const SizedBox(height: 8),
                FloatingActionButton(
                  heroTag: 'sgms_zoom_out_${identityHashCode(widget)}',
                  mini: true,
                  onPressed: !_isMapReady
                      ? null
                      : () {
                          try {
                            widget.mapController.move(
                              widget.mapController.camera.center,
                              widget.mapController.camera.zoom - 1,
                            );
                          } catch (e) {
                            debugPrint('[SGMS-MAP] Controller not ready: $e');
                          }
                        },
                  child: const Icon(Icons.remove),
                ),
                const SizedBox(height: 8),
                FloatingActionButton(
                  heroTag: 'sgms_recenter_${identityHashCode(widget)}',
                  onPressed: !_isMapReady
                      ? null
                      : () {
                          if (widget.onRecenter != null) {
                            widget.onRecenter!();
                          } else {
                            try {
                              widget.mapController.move(SgmsMapConfig.mumbaiCenter, SgmsMapConfig.defaultZoom);
                            } catch (e) {
                              debugPrint('[SGMS-MAP] Controller not ready: $e');
                            }
                          }
                        },
                  child: const Icon(Icons.my_location),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
