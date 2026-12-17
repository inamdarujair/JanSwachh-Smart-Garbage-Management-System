import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:latlong2/latlong.dart';
import 'package:dio/dio.dart';

import '../../core/theme.dart';
import '../../core/map/sgms_map_config.dart';
import '../../core/map/sgms_map_utils.dart';
import '../../core/map/sgms_location_picker.dart';
import '../../shared/components/app_card.dart';
import '../../shared/components/app_text_field.dart';
import '../../shared/components/buttons.dart';
import '../../shared/components/section_header.dart';
import '../../shared/api/complaint_api.dart';
import '../../shared/providers/complaint_provider.dart';

class LocationSearchResult {
  final String title;
  final String address;
  final double latitude;
  final double longitude;

  LocationSearchResult({
    required this.title,
    required this.address,
    required this.latitude,
    required this.longitude,
  });
}

class ReportGarbageScreen extends ConsumerStatefulWidget {
  const ReportGarbageScreen({super.key});

  @override
  ConsumerState<ReportGarbageScreen> createState() => _ReportGarbageScreenState();
}

class _ReportGarbageScreenState extends ConsumerState<ReportGarbageScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  
  String? _selectedCategory;
  File? _imageFile;
  
  double? _latitude;
  double? _longitude;
  String? _selectedAddress;

  bool _isLoading = false;
  bool _isGettingLocation = false;
  bool _isAnalyzingImage = false;
  GarbageAnalysisResult? _aiAnalysis;
  String? _aiAnalysisError;

  final List<String> _categories = [
    'General Waste',
    'Recyclables',
    'Hazardous',
    'Organic',
    'Other'
  ];

  final List<LocationSearchResult> _thaneHubs = [
    LocationSearchResult(title: 'Majiwada Manpada', address: 'Majiwada, Thane, Maharashtra, India', latitude: 19.2122, longitude: 72.9796),
    LocationSearchResult(title: 'Naupada Kopri', address: 'Naupada Kopri, Thane, Maharashtra, India', latitude: 19.2107, longitude: 72.9828),
    LocationSearchResult(title: 'Diva Station Road', address: 'Diva, Thane, Maharashtra, India', latitude: 19.1869, longitude: 73.0415),
    LocationSearchResult(title: 'Uthalsar', address: 'Uthalsar, Thane, Maharashtra, India', latitude: 19.2028, longitude: 72.9696),
    LocationSearchResult(title: 'Kalwa Naka', address: 'Kalwa, Thane, Maharashtra, India', latitude: 19.2070, longitude: 73.0060),
    LocationSearchResult(title: 'Lokmanya Nagar', address: 'Lokmanya Sawarkar Nagar, Thane, Maharashtra, India', latitude: 19.2081, longitude: 72.9621),
    LocationSearchResult(title: 'Wagle Estate', address: 'Wagle, Thane, Maharashtra, India', latitude: 19.1954, longitude: 72.9512),
    LocationSearchResult(title: 'Mumbra', address: 'Mumbra, Thane, Maharashtra, India', latitude: 19.1742, longitude: 73.0205),
    LocationSearchResult(title: 'Vartak Nagar', address: 'Vartak Nagar, Thane, Maharashtra, India', latitude: 19.2185, longitude: 72.9658),
  ];

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    if (source == ImageSource.camera) {
      final status = await Permission.camera.request();
      if (!status.isGranted) return;
    }

    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: source,
      imageQuality: 70,
      maxWidth: 1000,
    );

    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
        _aiAnalysis = null;
        _aiAnalysisError = null;
      });
    }
  }

  Future<void> _analyzeGarbageImage() async {
    if (_imageFile == null) return;
    setState(() {
      _isAnalyzingImage = true;
      _aiAnalysisError = null;
    });

    try {
      final result = await ref.read(complaintListProvider.notifier).analyzeGarbageImage(
            imagePath: _imageFile!.path,
            description: _descriptionController.text.trim(),
          );
      if (!mounted) return;
      setState(() {
        _aiAnalysis = result;
        if (!result.unclear && _categories.contains(result.category)) {
          _selectedCategory = result.category;
        }
        if (_descriptionController.text.trim().isEmpty && !result.unclear && result.garbageType.isNotEmpty) {
          _descriptionController.text = '${result.garbageType}. ${result.cleanlinessAssessment}'.trim();
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _aiAnalysisError = e.toString().replaceAll('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _isAnalyzingImage = false);
      }
    }
  }

  Future<String> _reverseGeocode(double lat, double lng) async {
    try {
      final dio = Dio();
      final response = await dio.get(
        'https://nominatim.openstreetmap.org/reverse',
        queryParameters: {
          'format': 'json',
          'lat': lat,
          'lon': lng,
        },
        options: Options(
          headers: {'User-Agent': 'SGMS-SmartCityApp/1.0'},
          receiveTimeout: const Duration(seconds: 4),
          sendTimeout: const Duration(seconds: 4),
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data is Map) {
          final addressObj = data['address'] as Map<String, dynamic>?;
          if (addressObj != null) {
            final parts = <String>[];
            final road = addressObj['road'] ?? addressObj['suburb'] ?? addressObj['neighbourhood'] ?? addressObj['residential'];
            final city = addressObj['city'] ?? addressObj['town'] ?? addressObj['city_district'] ?? 'Thane';
            final state = addressObj['state'] ?? 'Maharashtra';
            final country = addressObj['country'] ?? 'India';

            if (road != null) parts.add(road.toString());
            parts.add(city.toString());
            parts.add(state.toString());
            parts.add(country.toString());
            return parts.join(', ');
          }
          if (data['display_name'] != null) {
            return data['display_name'].toString();
          }
        }
      }
    } catch (_) {}
    return 'Thane, Maharashtra, India';
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isGettingLocation = true);

    bool serviceEnabled;
    LocationPermission permission;

    try {
      serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Location services are disabled.');
      }

      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Location permissions are denied');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception('Location permissions are permanently denied.');
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );

      final lat = position.latitude;
      final lng = position.longitude;

      if (!lat.isFinite || !lng.isFinite || lat < -90 || lat > 90 || lng < -180 || lng > 180) {
        throw Exception('Invalid GPS coordinates received');
      }

      final address = await _reverseGeocode(lat, lng);

      if (mounted) {
        setState(() {
          _latitude = lat;
          _longitude = lng;
          _selectedAddress = address;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Current GPS location acquired!'), backgroundColor: AppTheme.primary),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isGettingLocation = false);
    }
  }

  void _openMapPicker() async {
    final initialLat = (_latitude != null && _latitude!.isFinite) ? _latitude! : SgmsMapConfig.thaneCenter.latitude;
    final initialLng = (_longitude != null && _longitude!.isFinite) ? _longitude! : SgmsMapConfig.thaneCenter.longitude;

    LatLng? selectedLatLng;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => SgmsLocationPicker(
          initialLocation: LatLng(initialLat, initialLng),
          onLocationSelected: (point) {
            selectedLatLng = point;
          },
        ),
      ),
    );

    if (selectedLatLng != null && SgmsMapUtils.isValidLatLng(selectedLatLng!.latitude, selectedLatLng!.longitude)) {
      setState(() => _isGettingLocation = true);
      final address = await _reverseGeocode(selectedLatLng!.latitude, selectedLatLng!.longitude);
      if (mounted) {
        setState(() {
          _latitude = selectedLatLng!.latitude;
          _longitude = selectedLatLng!.longitude;
          _selectedAddress = address;
          _isGettingLocation = false;
        });
      }
    }
  }

  void _openSearchDialog() {
    final searchController = TextEditingController();
    List<LocationSearchResult> filteredHubs = List.from(_thaneHubs);
    bool isSearchingApi = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSearchState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Search Location in Thane District', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: searchController,
                  decoration: const InputDecoration(
                    hintText: 'Search Majiwada, Kalwa, Naupada, Diva...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onChanged: (query) async {
                    final q = query.trim().toLowerCase();
                    if (q.isEmpty) {
                      setSearchState(() {
                        filteredHubs = List.from(_thaneHubs);
                        isSearchingApi = false;
                      });
                      return;
                    }

                    // Local filter first
                    final localMatches = _thaneHubs.where((h) => h.title.toLowerCase().contains(q) || h.address.toLowerCase().contains(q)).toList();

                    setSearchState(() {
                      filteredHubs = localMatches;
                    });

                    // External Nominatim search API fallback
                    if (localMatches.isEmpty && q.length > 2) {
                      setSearchState(() => isSearchingApi = true);
                      try {
                        final dio = Dio();
                        final res = await dio.get(
                          'https://nominatim.openstreetmap.org/search',
                          queryParameters: {
                            'format': 'json',
                            'q': '$q, Thane',
                            'limit': 5,
                          },
                          options: Options(headers: {'User-Agent': 'SGMS-SmartCityApp/1.0'}),
                        );

                        if (res.statusCode == 200 && res.data is List) {
                          final List apiData = res.data;
                          final apiResults = apiData.map((item) {
                            final lat = double.parse(item['lat']);
                            final lon = double.parse(item['lon']);
                            return LocationSearchResult(
                              title: item['display_name'].toString().split(',').first,
                              address: item['display_name'].toString(),
                              latitude: lat,
                              longitude: lon,
                            );
                          }).toList();

                          if (ctx.mounted) {
                            setSearchState(() {
                              filteredHubs = apiResults;
                              isSearchingApi = false;
                            });
                          }
                        }
                      } catch (_) {
                        if (ctx.mounted) setSearchState(() => isSearchingApi = false);
                      }
                    }
                  },
                ),
                const SizedBox(height: 12),
                if (isSearchingApi)
                  const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())
                else if (filteredHubs.isEmpty)
                  const Padding(padding: EdgeInsets.all(16), child: Text('No location results found', style: TextStyle(color: Colors.grey)))
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: filteredHubs.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = filteredHubs[index];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          leading: const Icon(Icons.location_on_outlined, color: AppTheme.primary),
                          title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          subtitle: Text(item.address, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                          onTap: () {
                            Navigator.pop(ctx, item);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    ).then((result) {
      if (result != null && result is LocationSearchResult) {
        setState(() {
          _latitude = result.latitude;
          _longitude = result.longitude;
          _selectedAddress = result.address;
        });
      }
    });
  }

  void _showLocationOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 8.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 16),
              const Text('Select Garbage Location', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 16),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), shape: BoxShape.circle),
                  child: const Icon(Icons.my_location_rounded, color: AppTheme.primary),
                ),
                title: const Text('Use Current GPS Location', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Fetch automatic GPS coordinates and address'),
                onTap: () {
                  Navigator.pop(ctx);
                  _getCurrentLocation();
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppTheme.secondary.withValues(alpha: 0.1), shape: BoxShape.circle),
                  child: const Icon(Icons.map_rounded, color: AppTheme.secondary),
                ),
                title: const Text('Select on Map', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Pick exact garbage location using Interactive Map'),
                onTap: () {
                  Navigator.pop(ctx);
                  _openMapPicker();
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppTheme.accent.withValues(alpha: 0.1), shape: BoxShape.circle),
                  child: const Icon(Icons.search_rounded, color: AppTheme.accent),
                ),
                title: const Text('Search Location', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Search Bandra, Colaba, Dadar, Andheri...'),
                onTap: () {
                  Navigator.pop(ctx);
                  _openSearchDialog();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_imageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please attach a photo of the garbage'), backgroundColor: AppTheme.accent),
      );
      return;
    }

    if (_latitude == null || _longitude == null || !_latitude!.isFinite || !_longitude!.isFinite) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select the garbage location.'), backgroundColor: AppTheme.accent),
      );
      return;
    }

    if (_selectedCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a category'), backgroundColor: AppTheme.accent),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await ref.read(complaintListProvider.notifier).createComplaint(
        category: _selectedCategory!,
        description: _descriptionController.text.trim(),
        latitude: _latitude!,
        longitude: _longitude!,
        address: _selectedAddress ?? 'Thane, Maharashtra',
        imagePath: _imageFile!.path,
        aiAnalysis: _aiAnalysis?.toJson(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Complaint submitted successfully!'), backgroundColor: AppTheme.primary),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Report Garbage'),
        backgroundColor: AppTheme.surface,
        elevation: 0,
        scrolledUnderElevation: 2,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionHeader(title: 'Photo Evidence', subtitle: 'Take a clear picture of the issue'),
              const SizedBox(height: 16),

              // Image Picker Box
              GestureDetector(
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    builder: (_) => SafeArea(
                      child: Wrap(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.camera_alt),
                            title: const Text('Take a photo'),
                            onTap: () {
                              Navigator.pop(context);
                              _pickImage(ImageSource.camera);
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.photo_library),
                            title: const Text('Choose from gallery'),
                            onTap: () {
                              Navigator.pop(context);
                              _pickImage(ImageSource.gallery);
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
                child: AppCard(
                  padding: _imageFile != null ? EdgeInsets.zero : const EdgeInsets.all(24),
                  elevation: 0,
                  borderSide: _imageFile == null ? BorderSide(color: AppTheme.primary.withValues(alpha: 0.3), width: 1.5) : null,
                  color: _imageFile == null ? AppTheme.primary.withValues(alpha: 0.02) : null,
                  child: _imageFile != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(_imageFile!, height: 220, width: double.infinity, fit: BoxFit.cover),
                        )
                      : Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppTheme.primary.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.add_a_photo_rounded, size: 40, color: AppTheme.primary),
                            ),
                            const SizedBox(height: 16),
                            const Text('Tap to add photo', style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold, fontSize: 16)),
                            const SizedBox(height: 8),
                            Text('Take a clear picture of the garbage', style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.7), fontSize: 13)),
                          ],
                        ),
                ),
              ),
              if (_imageFile != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _isAnalyzingImage ? null : _analyzeGarbageImage,
                  icon: _isAnalyzingImage
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: Text(_isAnalyzingImage ? 'Analyzing Garbage with Gemini AI...' : 'Analyze Photo with Gemini AI'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primary,
                    side: const BorderSide(color: AppTheme.primary),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
                if (_aiAnalysisError != null) ...[
                  const SizedBox(height: 10),
                  AppCard(
                    padding: const EdgeInsets.all(12),
                    color: AppTheme.error.withValues(alpha: 0.08),
                    child: Text(
                      _aiAnalysisError!,
                      style: const TextStyle(color: AppTheme.error, fontSize: 12),
                    ),
                  ),
                ],
                if (_aiAnalysis != null) ...[
                  const SizedBox(height: 10),
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    color: (_aiAnalysis!.unclear ? AppTheme.warning : AppTheme.primary).withValues(alpha: 0.07),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _aiAnalysis!.unclear ? Icons.help_outline_rounded : Icons.psychology_rounded,
                              color: _aiAnalysis!.unclear ? AppTheme.warning : AppTheme.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _aiAnalysis!.unclear ? 'Image Unclear — Please Review' : 'AI Garbage Analysis',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _aiAnalysis!.unclear ? AppTheme.warning : AppTheme.primary,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Text(
                              '${(_aiAnalysis!.confidence * 100).toStringAsFixed(0)}% Conf.',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('Type: ${_aiAnalysis!.garbageType}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text('Category: ${_aiAnalysis!.category}  •  Severity: ${_aiAnalysis!.severity}', style: const TextStyle(fontSize: 12)),
                        const SizedBox(height: 4),
                        Text('Assessment: ${_aiAnalysis!.cleanlinessAssessment}', style: const TextStyle(fontSize: 12)),
                        const SizedBox(height: 4),
                        Text('Suggested Action: ${_aiAnalysis!.suggestedAction}', style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                      ],
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 32),

              const SectionHeader(title: 'Location', subtitle: 'Where is the garbage located?'),
              const SizedBox(height: 16),

              // Interactive Location Selector Card
              GestureDetector(
                onTap: _showLocationOptions,
                child: AppCard(
                  padding: const EdgeInsets.all(20),
                  elevation: 0,
                  borderSide: BorderSide(color: AppTheme.onSurface.withValues(alpha: 0.1)),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _latitude != null ? AppTheme.primary.withValues(alpha: 0.1) : AppTheme.surfaceVariant,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.location_on_rounded,
                          color: _latitude != null ? AppTheme.primary : AppTheme.onSurface,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _latitude != null
                                  ? (_selectedAddress ?? 'Location Selected')
                                  : 'Location not set',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: -0.2),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _latitude != null
                                  ? 'Lat: ${_latitude!.toStringAsFixed(4)}, Lng: ${_longitude!.toStringAsFixed(4)} • Tap to change'
                                  : 'Tap to select GPS, Map, or Search',
                              style: TextStyle(color: AppTheme.onSurface.withValues(alpha: 0.8), fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      if (_isGettingLocation)
                        const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                      else
                        Icon(Icons.chevron_right_rounded, color: AppTheme.onSurface.withValues(alpha: 0.5)),
                    ],
                  ),
                ),
              ),
              if (_imageFile != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _isAnalyzingImage ? null : _analyzeGarbageImage,
                  icon: _isAnalyzingImage
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: Text(_isAnalyzingImage ? 'Analyzing Garbage with Gemini AI...' : 'Analyze Photo with Gemini AI'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primary,
                    side: const BorderSide(color: AppTheme.primary),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
                if (_aiAnalysisError != null) ...[
                  const SizedBox(height: 10),
                  AppCard(
                    padding: const EdgeInsets.all(12),
                    color: AppTheme.error.withValues(alpha: 0.08),
                    child: Text(
                      _aiAnalysisError!,
                      style: const TextStyle(color: AppTheme.error, fontSize: 12),
                    ),
                  ),
                ],
                if (_aiAnalysis != null) ...[
                  const SizedBox(height: 10),
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    color: (_aiAnalysis!.unclear ? AppTheme.warning : AppTheme.primary).withValues(alpha: 0.07),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _aiAnalysis!.unclear ? Icons.help_outline_rounded : Icons.psychology_rounded,
                              color: _aiAnalysis!.unclear ? AppTheme.warning : AppTheme.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _aiAnalysis!.unclear ? 'Image Unclear — Please Review' : 'AI Garbage Analysis',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _aiAnalysis!.unclear ? AppTheme.warning : AppTheme.primary,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Text(
                              '${(_aiAnalysis!.confidence * 100).toStringAsFixed(0)}% Conf.',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('Type: ${_aiAnalysis!.garbageType}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text('Category: ${_aiAnalysis!.category}  •  Severity: ${_aiAnalysis!.severity}', style: const TextStyle(fontSize: 12)),
                        const SizedBox(height: 4),
                        Text('Assessment: ${_aiAnalysis!.cleanlinessAssessment}', style: const TextStyle(fontSize: 12)),
                        const SizedBox(height: 4),
                        Text('Suggested Action: ${_aiAnalysis!.suggestedAction}', style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                      ],
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 32),

              const SectionHeader(title: 'Details', subtitle: 'Provide more information'),
              const SizedBox(height: 16),

              // Category Dropdown
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                elevation: 0,
                borderSide: BorderSide(color: AppTheme.onSurface.withValues(alpha: 0.1)),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    hint: const Text('Select Category', style: TextStyle(fontWeight: FontWeight.w500)),
                    value: _selectedCategory,
                    icon: Icon(Icons.arrow_drop_down_rounded, color: AppTheme.onSurface.withValues(alpha: 0.5)),
                    items: _categories.map((String value) {
                      return DropdownMenuItem<String>(
                        value: value,
                        child: Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
                      );
                    }).toList(),
                    onChanged: (newValue) {
                      setState(() {
                        _selectedCategory = newValue;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Description Field
              AppTextField(
                controller: _descriptionController,
                label: 'Description',
                hint: 'Describe the issue (e.g. Overflowing garbage, illegal dumping...)',
                maxLines: 4,
                validator: (val) => val == null || val.isEmpty ? 'Required field' : null,
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            )
          ],
        ),
        child: PrimaryButton(
          text: 'Submit Report',
          onPressed: _submit,
          isLoading: _isLoading,
          icon: Icons.send_rounded,
        ),
      ),
    );
  }
}
