const request = require('supertest');
const jwt = require('jsonwebtoken');
const mongoose = require('mongoose');
const createApp = require('../src/app');
const CctvVideo = require('../src/models/CctvVideo');
const CctvDetection = require('../src/models/CctvDetection');
const Complaint = require('../src/models/Complaint');
const GVP = require('../src/models/GVP');
const User = require('../src/models/User');
const CctvJobService = require('../src/services/cctvJobService');

describe('CCTV Surveillance Phase 5: Incident-to-Complaint Integration', () => {
  let app;
  let adminToken;
  let citizenToken;
  let workerToken;
  let adminUser;
  let citizenUser;
  let workerUser;

  beforeAll(async () => {
    app = createApp();

    const JWT_SECRET = process.env.JWT_SECRET || 'test_jwt_secret';
    process.env.JWT_SECRET = JWT_SECRET;

    adminUser = {
      _id: new mongoose.Types.ObjectId(),
      id: new mongoose.Types.ObjectId().toString(),
      name: 'Test Admin',
      email: 'admin@phase5.gov',
      role: 'admin',
    };

    citizenUser = {
      _id: new mongoose.Types.ObjectId(),
      id: new mongoose.Types.ObjectId().toString(),
      name: 'Test Citizen',
      email: 'citizen@phase5.gov',
      role: 'citizen',
    };

    workerUser = {
      _id: new mongoose.Types.ObjectId(),
      id: new mongoose.Types.ObjectId().toString(),
      name: 'Test Worker',
      email: 'worker@phase5.gov',
      role: 'worker',
    };

    adminToken = jwt.sign({ id: adminUser._id, role: 'admin' }, JWT_SECRET, { expiresIn: '1h' });
    citizenToken = jwt.sign({ id: citizenUser._id, role: 'citizen' }, JWT_SECRET, { expiresIn: '1h' });
    workerToken = jwt.sign({ id: workerUser._id, role: 'worker' }, JWT_SECRET, { expiresIn: '1h' });
  });

  afterEach(() => {
    jest.restoreAllMocks();
  });

  describe('1. Role-Based Security & Access Control', () => {
    test('Citizen & Worker tokens cannot review CCTV incidents (403 Forbidden)', async () => {
      const resCitizen = await request(app)
        .patch('/api/cctv/incidents/INC-test-01/review')
        .set('Authorization', `Bearer ${citizenToken}`)
        .send({ reviewStatus: 'APPROVED' });
      expect(resCitizen.statusCode).toBe(403);

      const resWorker = await request(app)
        .patch('/api/cctv/incidents/INC-test-01/review')
        .set('Authorization', `Bearer ${workerToken}`)
        .send({ reviewStatus: 'APPROVED' });
      expect(resWorker.statusCode).toBe(403);
    });

    test('Unauthenticated review request returns 401 Unauthorized', async () => {
      const res = await request(app)
        .patch('/api/cctv/incidents/INC-test-01/review')
        .send({ reviewStatus: 'APPROVED' });
      expect(res.statusCode).toBe(401);
    });
  });

  describe('2. Safe Complaint Creation from Valid CCTV Incident', () => {
    test('Admin approves incident and creates single traceable complaint draft', async () => {
      const mockVideoId = new mongoose.Types.ObjectId();
      const mockGvpId = new mongoose.Types.ObjectId();
      const mockDet1Id = new mongoose.Types.ObjectId();
      const mockDet2Id = new mongoose.Types.ObjectId();
      const groupId = `INC-${mockVideoId}-dumping-1`;

      const mockDetections = [
        {
          _id: mockDet1Id,
          video: mockVideoId,
          cameraSource: 'Cam West 01',
          category: 'potential_dumping',
          confidence: 0.88,
          timestampSeconds: 12.0,
          incidentGroup: groupId,
          reviewStatus: 'UNDER_REVIEW',
          complaint: null,
          snapshotPath: '/storage/cctv_snapshots/snap1.jpg',
        },
        {
          _id: mockDet2Id,
          video: mockVideoId,
          cameraSource: 'Cam West 01',
          category: 'potential_dumping',
          confidence: 0.94,
          timestampSeconds: 16.0,
          incidentGroup: groupId,
          reviewStatus: 'UNDER_REVIEW',
          complaint: null,
          snapshotPath: '/storage/cctv_snapshots/snap2.jpg',
        },
      ];

      jest.spyOn(CctvDetection, 'find').mockReturnValue({
        populate: jest.fn().mockReturnThis(),
        sort: jest.fn().mockReturnThis(),
        lean: jest.fn().mockResolvedValue(mockDetections),
        then: function (resolve) {
          resolve(mockDetections);
        },
      });

      jest.spyOn(CctvVideo, 'findById').mockResolvedValue({
        _id: mockVideoId,
        cameraSource: 'Cam West 01',
        associatedGvp: mockGvpId,
        uploadedBy: adminUser._id,
      });

      const mockCreatedComplaint = {
        _id: new mongoose.Types.ObjectId(),
        citizen: adminUser._id,
        category: 'Hazardous',
        description: '[AI CCTV Alert] Potential Illegal Dumping Activity detected at camera "Cam West 01"',
        address: 'Thane West Market GVP',
        location: { type: 'Point', coordinates: [72.981, 19.205] },
        imageUrl: '/storage/cctv_snapshots/snap2.jpg',
        status: 'Submitted',
        priority: 'High',
        sourceType: 'CCTV',
        cctvDetection: mockDet2Id,
        reviewStatus: 'APPROVED',
        save: jest.fn().mockResolvedValue(true),
      };

      jest.spyOn(CctvJobService, 'safeCreateDraftComplaint').mockResolvedValue(mockCreatedComplaint);
      jest.spyOn(CctvDetection, 'updateMany').mockResolvedValue({ modifiedCount: 2 });

      const res = await request(app)
        .patch(`/api/cctv/incidents/${groupId}/review`)
        .set('Authorization', `Bearer ${adminToken}`)
        .send({
          reviewStatus: 'APPROVED',
          createComplaint: true,
          priority: 'High',
          reviewNotes: 'Verified dumping action by admin.',
        });

      expect(res.statusCode).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.data.reviewStatus).toBe('APPROVED');
      expect(res.body.data.complaint._id.toString()).toBe(mockCreatedComplaint._id.toString());
      expect(CctvDetection.updateMany).toHaveBeenCalledWith(
        { incidentGroup: groupId },
        expect.objectContaining({
          $set: expect.objectContaining({
            reviewStatus: 'APPROVED',
            complaint: mockCreatedComplaint._id,
            complaintStatus: 'CREATED',
          }),
        })
      );
    });

    test('Complaint creation fails gracefully when location/GVP is unavailable', async () => {
      const mockVideoId = new mongoose.Types.ObjectId();
      const mockDetId = new mongoose.Types.ObjectId();
      const groupId = `INC-${mockVideoId}-dumping-2`;

      const mockDetections = [
        {
          _id: mockDetId,
          video: mockVideoId,
          cameraSource: 'Remote Cam No GVP',
          category: 'garbage_accumulation',
          confidence: 0.85,
          timestampSeconds: 10.0,
          incidentGroup: groupId,
          complaint: null,
        },
      ];

      jest.spyOn(CctvDetection, 'find').mockReturnValue({
        populate: jest.fn().mockReturnThis(),
        sort: jest.fn().mockReturnThis(),
        lean: jest.fn().mockResolvedValue(mockDetections),
        then: function (resolve) {
          resolve(mockDetections);
        },
      });

      jest.spyOn(CctvVideo, 'findById').mockResolvedValue({
        _id: mockVideoId,
        cameraSource: 'Remote Cam No GVP',
        associatedGvp: null, // No GVP
        uploadedBy: adminUser._id,
      });

      // safeCreateDraftComplaint returns null when no location or coordinates exist
      jest.spyOn(CctvJobService, 'safeCreateDraftComplaint').mockResolvedValue(null);
      jest.spyOn(CctvDetection, 'updateMany').mockResolvedValue({ modifiedCount: 1 });

      const res = await request(app)
        .patch(`/api/cctv/incidents/${groupId}/review`)
        .set('Authorization', `Bearer ${adminToken}`)
        .send({
          reviewStatus: 'APPROVED',
          createComplaint: true,
        });

      expect(res.statusCode).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.data.complaint).toBeNull();
    });
  });

  describe('3. Deduplication & Idempotency of Repeated Approvals', () => {
    test('Repeated approval on incident with pre-existing complaint reuses complaint and creates NO duplicate', async () => {
      const mockVideoId = new mongoose.Types.ObjectId();
      const mockComplaintId = new mongoose.Types.ObjectId();
      const groupId = `INC-${mockVideoId}-dumping-3`;

      const existingComplaint = {
        _id: mockComplaintId,
        category: 'Hazardous',
        sourceType: 'CCTV',
        status: 'Submitted',
        reviewStatus: 'APPROVED',
        save: jest.fn().mockResolvedValue(true),
      };

      const mockDetections = [
        {
          _id: new mongoose.Types.ObjectId(),
          video: mockVideoId,
          category: 'potential_dumping',
          confidence: 0.91,
          timestampSeconds: 22.0,
          incidentGroup: groupId,
          complaint: mockComplaintId, // Already linked!
        },
      ];

      jest.spyOn(CctvDetection, 'find').mockReturnValue({
        populate: jest.fn().mockReturnThis(),
        sort: jest.fn().mockReturnThis(),
        lean: jest.fn().mockResolvedValue(mockDetections),
        then: function (resolve) {
          resolve(mockDetections);
        },
      });

      jest.spyOn(Complaint, 'findById').mockResolvedValue(existingComplaint);
      const safeCreateSpy = jest.spyOn(CctvJobService, 'safeCreateDraftComplaint');
      jest.spyOn(CctvDetection, 'updateMany').mockResolvedValue({ modifiedCount: 1 });

      const res = await request(app)
        .patch(`/api/cctv/incidents/${groupId}/review`)
        .set('Authorization', `Bearer ${adminToken}`)
        .send({ reviewStatus: 'APPROVED' });

      expect(res.statusCode).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.data.complaint._id.toString()).toBe(mockComplaintId.toString());
      // Must NOT create a second draft complaint
      expect(safeCreateSpy).not.toHaveBeenCalled();
    });
  });

  describe('4. Dismissed Incidents Behavior', () => {
    test('Admin dismisses incident -> status set to REJECTED and no complaint is generated', async () => {
      const mockVideoId = new mongoose.Types.ObjectId();
      const groupId = `INC-${mockVideoId}-garbage-4`;

      const mockDetections = [
        {
          _id: new mongoose.Types.ObjectId(),
          video: mockVideoId,
          category: 'garbage_accumulation',
          confidence: 0.65,
          timestampSeconds: 5.0,
          incidentGroup: groupId,
          complaint: null,
        },
      ];

      jest.spyOn(CctvDetection, 'find').mockReturnValue({
        populate: jest.fn().mockReturnThis(),
        sort: jest.fn().mockReturnThis(),
        lean: jest.fn().mockResolvedValue(mockDetections),
        then: function (resolve) {
          resolve(mockDetections);
        },
      });

      const updateManySpy = jest.spyOn(CctvDetection, 'updateMany').mockResolvedValue({ modifiedCount: 1 });
      const safeCreateSpy = jest.spyOn(CctvJobService, 'safeCreateDraftComplaint');

      const res = await request(app)
        .patch(`/api/cctv/incidents/${groupId}/review`)
        .set('Authorization', `Bearer ${adminToken}`)
        .send({
          reviewStatus: 'REJECTED',
          reviewNotes: 'False positive leaf pile',
        });

      expect(res.statusCode).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.data.reviewStatus).toBe('REJECTED');
      expect(safeCreateSpy).not.toHaveBeenCalled();
      expect(updateManySpy).toHaveBeenCalledWith(
        { incidentGroup: groupId },
        expect.objectContaining({
          $set: expect.objectContaining({
            reviewStatus: 'REJECTED',
            complaintStatus: 'REJECTED',
          }),
        })
      );
    });
  });

  describe('5. Complaint Screen Integration & Worker Assignment Flow', () => {
    test('GET /api/complaints populates cctvDetection and supports sourceType filter', async () => {
      const mockCctvComplaint = {
        _id: new mongoose.Types.ObjectId(),
        category: 'Hazardous',
        sourceType: 'CCTV',
        status: 'Submitted',
        reviewStatus: 'APPROVED',
        cctvDetection: {
          cameraSource: 'Cam North Depot',
          category: 'potential_dumping',
          confidence: 0.95,
        },
      };

      jest.spyOn(Complaint, 'find').mockReturnValue({
        populate: jest.fn().mockReturnThis(),
        sort: jest.fn().mockResolvedValue([mockCctvComplaint]),
      });

      const res = await request(app)
        .get('/api/complaints?sourceType=CCTV')
        .set('Authorization', `Bearer ${adminToken}`);

      expect(res.statusCode).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.count).toBe(1);
      expect(res.body.data[0].sourceType).toBe('CCTV');
      expect(res.body.data[0].cctvDetection.cameraSource).toBe('Cam North Depot');
    });

    test('Worker cannot self-claim unapproved CCTV drafts in GET /api/complaints/available', async () => {
      const mockCitizenComplaint = {
        _id: new mongoose.Types.ObjectId(),
        category: 'General Waste',
        sourceType: 'CITIZEN',
        status: 'Submitted',
        location: { coordinates: [72.98, 19.20] },
      };

      // Ensure find queries with the $or guard for approved CCTV or non-CCTV
      const findSpy = jest.spyOn(Complaint, 'find').mockReturnValue({
        populate: jest.fn().mockReturnThis(),
        sort: jest.fn().mockReturnThis(),
        lean: jest.fn().mockResolvedValue([mockCitizenComplaint]),
      });

      const res = await request(app)
        .get('/api/complaints/available')
        .set('Authorization', `Bearer ${workerToken}`);

      expect(res.statusCode).toBe(200);
      expect(findSpy).toHaveBeenCalledWith(
        expect.objectContaining({
          $or: [
            { sourceType: { $ne: 'CCTV' } },
            { sourceType: 'CCTV', reviewStatus: 'APPROVED' },
          ],
        })
      );
    });

    test('GET /api/complaints/:id populates cctvDetection details', async () => {
      const complaintId = new mongoose.Types.ObjectId();
      const mockComplaint = {
        _id: complaintId,
        citizen: { _id: adminUser._id, name: 'Admin Creator' },
        category: 'General Waste',
        sourceType: 'CCTV',
        status: 'Submitted',
        cctvDetection: {
          cameraSource: 'Station Cam 2',
          category: 'garbage_accumulation',
          confidence: 0.89,
          timestampSeconds: 45.0,
        },
      };

      jest.spyOn(Complaint, 'findById').mockReturnValue({
        populate: jest.fn().mockReturnThis(),
        then: function (resolve) {
          resolve(mockComplaint);
        },
      });

      const res = await request(app)
        .get(`/api/complaints/${complaintId}`)
        .set('Authorization', `Bearer ${adminToken}`);

      expect(res.statusCode).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.data.sourceType).toBe('CCTV');
      expect(res.body.data.cctvDetection.cameraSource).toBe('Station Cam 2');
    });
  });

  describe('6. Zero-Regression Coverage: Citizen & CCTV Coexistence', () => {
    test('Citizen complaint creation remains functional with sourceType CITIZEN by default', () => {
      const citizenComplaint = new Complaint({
        citizen: citizenUser._id,
        category: 'General Waste',
        description: 'Citizen reported overflowing trash bin',
        location: { type: 'Point', coordinates: [72.98, 19.20] },
        imageUrl: '/uploads/citizen_report.jpg',
      });

      const err = citizenComplaint.validateSync();
      expect(err).toBeUndefined();
      expect(citizenComplaint.sourceType).toBe('CITIZEN');
      expect(citizenComplaint.cctvDetection).toBeNull();
    });

    test('CctvDetection model validates incidentGroup and composite index', () => {
      const det = new CctvDetection({
        video: new mongoose.Types.ObjectId(),
        cameraSource: 'Main Road Cam 1',
        category: 'garbage_accumulation',
        confidence: 0.92,
        timestampSeconds: 15.0,
        incidentGroup: 'INC-vid1-garbage-1',
      });

      const err = det.validateSync();
      expect(err).toBeUndefined();
      expect(det.incidentGroup).toBe('INC-vid1-garbage-1');
      expect(det.reviewStatus).toBe('UNDER_REVIEW');
    });
  });
});
