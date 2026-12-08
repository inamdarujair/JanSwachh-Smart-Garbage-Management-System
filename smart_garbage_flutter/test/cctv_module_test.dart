import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_garbage_management/admin/cctv/cctv_guard.dart';
import 'package:smart_garbage_management/admin/cctv/cctv_dashboard_screen.dart';
import 'package:smart_garbage_management/admin/cctv/models/cctv_models.dart';
import 'package:smart_garbage_management/admin/cctv/providers/cctv_provider.dart';
import 'package:smart_garbage_management/core/auth_provider.dart';
import 'package:smart_garbage_management/core/auth_service.dart';
import 'package:smart_garbage_management/core/constants.dart';
import 'package:smart_garbage_management/shared/models/user_model.dart';
import 'package:smart_garbage_management/shared/models/complaint_model.dart';

class _FakeAuthService implements AuthService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockAuthNotifier extends AuthNotifier {
  _MockAuthNotifier(AuthState initialState, Ref ref)
      : super(_FakeAuthService(), ref) {
    state = initialState;
  }
}

void main() {
  group('CCTV Phase 1 Models & State Tests', () {
    test('CctvVideoItem file size formatting works accurately', () {
      final video1 = CctvVideoItem(
        id: 'v1',
        fileName: 'test.mp4',
        filePath: '/tmp/test.mp4',
        fileSizeBytes: 500,
        cameraSourceName: 'Gate 1',
        recordedAt: DateTime.now(),
        uploadedAt: DateTime.now(),
        status: CctvVideoStatus.selected,
      );
      expect(video1.formattedFileSize, '500 B');

      final video2 = video1.copyWith(fileSizeBytes: 2048 * 1024);
      expect(video2.formattedFileSize, '2.0 MB');
    });

    test('CctvNotifier adds staged video and calculates truthful statistics', () {
      final container = ProviderContainer();
      final notifier = container.read(cctvProvider.notifier);

      // Initial truthful zero stats
      expect(container.read(cctvProvider).summaryStats.totalVideos, 0);

      // Add a staged video
      final newVideo = CctvVideoItem(
        id: 'v100',
        fileName: 'dumping_clip.mp4',
        filePath: '/path/clip.mp4',
        fileSizeBytes: 15 * 1024 * 1024,
        cameraSourceName: 'Naupada Cam 01',
        recordedAt: DateTime.now(),
        uploadedAt: DateTime.now(),
        status: CctvVideoStatus.selected,
        detections: [
          CctvDetectionItem(
            id: 'd100',
            videoId: 'v100',
            videoFileName: 'dumping_clip.mp4',
            cameraSourceName: 'Naupada Cam 01',
            category: DetectionCategory.dumpingActivity,
            videoTimestamp: '00:15',
            detectedAt: DateTime.now(),
          ),
        ],
      );

      notifier.addVideo(newVideo);

      final state = container.read(cctvProvider);
      expect(state.stagedVideos.length, 1);
      expect(state.summaryStats.totalVideos, 1);
      expect(state.summaryStats.potentialDumpingActivity, 1);
      expect(state.summaryStats.garbageAccumulation, 0);
      expect(state.summaryStats.detectedIncidents, 1);
      expect(state.summaryStats.processedVideos, 0); // Selected, not completed
    });

    test('CctvNotifier filters by search query and category', () {
      final container = ProviderContainer();
      final notifier = container.read(cctvProvider.notifier);

      notifier.togglePreviewMode(true);
      expect(container.read(cctvProvider).activeVideos.isNotEmpty, true);

      // Search by keyword
      notifier.setSearchQuery('Thane Station');
      final filtered = container.read(cctvProvider).filteredVideos;
      expect(filtered.every((v) => v.cameraSourceName.contains('Thane') || v.fileName.contains('thane')), true);

      // Category filter for detections
      notifier.clearAllFilters();
      notifier.setCategoryFilter('garbageAccumulation');
      final dets = container.read(cctvProvider).filteredDetections;
      expect(dets.every((d) => d.category == DetectionCategory.garbageAccumulation), true);
    });
  });

  group('CCTV Role Guard Security Tests', () {
    testWidgets('AdminCctvGuard permits Admin user', (tester) async {
      const adminUser = UserModel(
        id: 'admin_1',
        name: 'Municipal Officer',
        email: 'admin@thane.gov.in',
        phone: '9876543210',
        role: AppConstants.roleAdmin,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith((ref) => _MockAuthNotifier(
              AuthState(status: AuthStatus.authenticated, user: adminUser),
              ref,
            )),
          ],
          child: const MaterialApp(
            home: AdminCctvGuard(
              child: Text('Protected CCTV Screen'),
            ),
          ),
        ),
      );

      expect(find.text('Protected CCTV Screen'), findsOneWidget);
      expect(find.text('Access Denied'), findsNothing);
    });

    testWidgets('AdminCctvGuard blocks Citizen user with Access Denied', (tester) async {
      const citizenUser = UserModel(
        id: 'citizen_1',
        name: 'John Citizen',
        email: 'citizen@gmail.com',
        phone: '9876543211',
        role: AppConstants.roleCitizen,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith((ref) => _MockAuthNotifier(
              AuthState(status: AuthStatus.authenticated, user: citizenUser),
              ref,
            )),
          ],
          child: const MaterialApp(
            home: AdminCctvGuard(
              child: Text('Protected CCTV Screen'),
            ),
          ),
        ),
      );

      expect(find.text('Protected CCTV Screen'), findsNothing);
      expect(find.text('Admin Authorization Required'), findsOneWidget);
    });
  });

  group('CCTV Dashboard UI Widget Tests', () {
    testWidgets('CctvDashboardScreen renders summary metric titles and upload button', (tester) async {
      const adminUser = UserModel(
        id: 'admin_1',
        name: 'Admin',
        email: 'admin@thane.gov.in',
        phone: '9876543210',
        role: AppConstants.roleAdmin,
      );

      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith((ref) => _MockAuthNotifier(
              AuthState(status: AuthStatus.authenticated, user: adminUser),
              ref,
            )),
          ],
          child: const MaterialApp(
            home: CctvDashboardScreen(),
          ),
        ),
      );

      await tester.pump();

      expect(find.text('CCTV AI Surveillance'), findsOneWidget);
      expect(find.text('Upload Recorded Video'), findsOneWidget);
      expect(find.text('Total Videos'), findsOneWidget);
      expect(find.text('Processed Videos'), findsOneWidget);
      expect(find.text('Detected Incidents'), findsOneWidget);
      expect(find.text('Garbage Accumulation'), findsOneWidget);
      expect(find.text('Potential Dumping'), findsOneWidget);
      expect(find.text('Complaints Generated'), findsOneWidget);
      expect(find.text('Processing Failures'), findsOneWidget);
    });
  });

  group('CCTV Phase 4 & 5: Incident Grouping & Complaint Integration Tests', () {
    test('CctvIncidentItem parses JSON correctly with frame detections & timeSpan', () {
      final json = {
        'groupId': 'INC-vid01-dumping-1',
        'video': {'_id': 'vid01', 'originalName': 'cam_junction.mp4'},
        'cameraSource': 'Naupada Junction Cam 02',
        'category': 'potential_dumping',
        'startTimeSeconds': 14.0,
        'endTimeSeconds': 38.0,
        'detectionCount': 3,
        'peakConfidence': 0.94,
        'associatedGvp': {'address': 'Naupada Market Corner'},
        'reviewStatus': 'APPROVED',
        'complaintStatus': 'CREATED',
        'complaint': {'_id': 'cmp999', 'status': 'Submitted'},
        'createdAt': DateTime.now().toIso8601String(),
        'frameDetections': [
          {
            'id': 'f1',
            'video': 'vid01',
            'cameraSource': 'Naupada Junction Cam 02',
            'category': 'potential_dumping',
            'timestampSeconds': 14.0,
            'confidence': 0.88,
          },
          {
            'id': 'f2',
            'video': 'vid01',
            'cameraSource': 'Naupada Junction Cam 02',
            'category': 'potential_dumping',
            'timestampSeconds': 38.0,
            'confidence': 0.94,
          },
        ],
      };

      final incident = CctvIncidentItem.fromJson(json);
      expect(incident.groupId, 'INC-vid01-dumping-1');
      expect(incident.cameraSourceName, 'Naupada Junction Cam 02');
      expect(incident.category, DetectionCategory.dumpingActivity);
      expect(incident.timeSpan, '00:14 - 00:38');
      expect(incident.detectionCount, 3);
      expect(incident.peakConfidence, 0.94);
      expect(incident.reviewStatus, 'APPROVED');
      expect(incident.complaintStatus, 'CREATED');
      expect(incident.linkedComplaintId, 'cmp999');
      expect(incident.frameDetections.length, 2);
    });

    test('ComplaintModel correctly identifies CCTV sourceType and camera metadata', () {
      final json = {
        '_id': 'cmp_cctv_01',
        'citizen': {'_id': 'admin_1', 'name': 'Admin'},
        'category': 'Hazardous',
        'description': '[AI CCTV Alert] Potential Dumping detected at camera "Gate 1"',
        'address': 'Gate 1 Hotspot',
        'location': {'type': 'Point', 'coordinates': [72.98, 19.20]},
        'imageUrl': '/storage/cctv_snapshots/dump.jpg',
        'status': 'Submitted',
        'priority': 'High',
        'sourceType': 'CCTV',
        'cctvDetection': {
          'cameraSource': 'Gate 1',
          'category': 'potential_dumping',
          'incidentGroup': 'INC-vid1-dumping-1',
        },
        'reviewStatus': 'APPROVED',
      };

      final complaint = ComplaintModel.fromJson(json);
      expect(complaint.isCctv, true);
      expect(complaint.sourceType, 'CCTV');
      expect(complaint.cctvCameraSource, 'Gate 1');
      expect(complaint.cctvIncidentGroup, 'INC-vid1-dumping-1');
      expect(complaint.reviewStatus, 'APPROVED');
    });

    test('CctvNotifier toggles between Grouped Incidents view and All Frames view', () {
      final container = ProviderContainer();
      final notifier = container.read(cctvProvider.notifier);

      expect(container.read(cctvProvider).showGroupedView, true);
      notifier.toggleGroupedView(false);
      expect(container.read(cctvProvider).showGroupedView, false);
      notifier.toggleGroupedView(true);
      expect(container.read(cctvProvider).showGroupedView, true);
    });
  });
}
