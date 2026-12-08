const request = require('supertest');
const jwt = require('jsonwebtoken');
const mongoose = require('mongoose');
const createApp = require('../src/app');
const CctvVideo = require('../src/models/CctvVideo');
const CctvDetection = require('../src/models/CctvDetection');
const Complaint = require('../src/models/Complaint');
const GVP = require('../src/models/GVP');
const User = require('../src/models/User');

describe('CCTV Surveillance Backend Tests (Phase 2)', () => {
  let app;
  let adminToken;
  let citizenToken;
  let adminUser;
  let citizenUser;

  beforeAll(async () => {
    app = createApp();

    const JWT_SECRET = process.env.JWT_SECRET || 'test_jwt_secret';
    process.env.JWT_SECRET = JWT_SECRET;

    adminUser = {
      _id: new mongoose.Types.ObjectId(),
      id: new mongoose.Types.ObjectId().toString(),
      name: 'Test Admin',
      email: 'admin@test.gov',
      role: 'admin',
    };

    citizenUser = {
      _id: new mongoose.Types.ObjectId(),
      id: new mongoose.Types.ObjectId().toString(),
      name: 'Test Citizen',
      email: 'citizen@test.gov',
      role: 'citizen',
    };

    adminToken = jwt.sign({ id: adminUser._id, role: 'admin' }, JWT_SECRET, { expiresIn: '1h' });
    citizenToken = jwt.sign({ id: citizenUser._id, role: 'citizen' }, JWT_SECRET, { expiresIn: '1h' });
  });

  describe('Access Control & Protection', () => {
    test('Unauthenticated request to /api/cctv/stats returns 401', async () => {
      const res = await request(app).get('/api/cctv/stats');
      expect(res.statusCode).toBe(401);
    });

    test('Citizen request to /api/cctv/stats returns 403', async () => {
      const res = await request(app)
        .get('/api/cctv/stats')
        .set('Authorization', `Bearer ${citizenToken}`);
      expect(res.statusCode).toBe(403);
    });

    test('Admin request to /api/cctv/stats returns 200 with truthful metrics', async () => {
      jest.spyOn(CctvVideo, 'countDocuments').mockImplementation(async (query) => {
        if (!query || Object.keys(query).length === 0) return 5;
        if (query.status === 'completed') return 4;
        if (query.status === 'failed') return 1;
        return 0;
      });

      jest.spyOn(CctvDetection, 'countDocuments').mockImplementation(async (query) => {
        if (!query || Object.keys(query).length === 0) return 6;
        if (query.category === 'garbage_accumulation') return 2;
        if (query.category === 'potential_dumping') return 4;
        if (query.complaintStatus) return 3;
        return 0;
      });

      const res = await request(app)
        .get('/api/cctv/stats')
        .set('Authorization', `Bearer ${adminToken}`);
      expect(res.statusCode).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.data.totalVideos).toBe(5);
      expect(res.body.data.processedVideos).toBe(4);
      expect(res.body.data.processingFailures).toBe(1);
      expect(res.body.data.detectedIncidents).toBe(6);
      expect(res.body.data.garbageAccumulation).toBe(2);
      expect(res.body.data.potentialDumping).toBe(4);
      expect(res.body.data.complaintsGenerated).toBe(3);

      CctvVideo.countDocuments.mockRestore();
      CctvDetection.countDocuments.mockRestore();
    });
  });

  describe('Validation & Upload Security', () => {
    test('POST /api/cctv/upload without file returns 400', async () => {
      const res = await request(app)
        .post('/api/cctv/upload')
        .set('Authorization', `Bearer ${adminToken}`)
        .field('cameraSource', 'Cam 1');
      expect(res.statusCode).toBe(400);
      expect(res.body.error).toContain('Please provide a video file');
    });

    test('POST /api/cctv/upload rejects unsupported extension', async () => {
      const res = await request(app)
        .post('/api/cctv/upload')
        .set('Authorization', `Bearer ${adminToken}`)
        .field('cameraSource', 'Cam 1')
        .attach('video', Buffer.from('fake script'), 'script.sh');
      expect(res.statusCode).toBe(400); // Multer validation error returns 400
    });
  });

  describe('Deduplication & Models', () => {
    test('CctvVideo model enforces required fields', () => {
      const video = new CctvVideo({});
      const err = video.validateSync();
      expect(err.errors.fileName).toBeDefined();
      expect(err.errors.cameraSource).toBeDefined();
      expect(err.errors.fileSize).toBeDefined();
    });

    test('CctvDetection model validates categories', () => {
      const det = new CctvDetection({
        video: new mongoose.Types.ObjectId(),
        cameraSource: 'Cam 1',
        category: 'invalid_category',
        confidence: 0.9,
        timestampSeconds: 12.0,
      });
      const err = det.validateSync();
      expect(err.errors.category).toBeDefined();
    });

    test('Complaint model supports CCTV sourceType without breaking citizen complaints', () => {
      const cctvComplaint = new Complaint({
        citizen: adminUser._id,
        category: 'Hazardous',
        description: '[AI CCTV Alert] Test dumping',
        location: { type: 'Point', coordinates: [72.98, 19.20] },
        imageUrl: '/storage/cctv_snapshots/test.jpg',
        sourceType: 'CCTV',
      });
      const err = cctvComplaint.validateSync();
      expect(err).toBeUndefined();
      expect(cctvComplaint.sourceType).toBe('CCTV');
    });
  });
});
