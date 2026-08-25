/**
 * Phase 4 — GVP Detection & Management Tests
 *
 * Tests the full GVP lifecycle:
 * 1. Create complaints at the same location (to exceed threshold)
 * 2. Run GVP detection → recommended GVP
 * 3. Accept → active GVP
 * 4. Assign worker → direct assignment
 * 5. Worker can view assigned GVPs
 * 6. Citizen sees only active GVPs
 */

const request = require('supertest');
const mongoose = require('mongoose');
const createApp = require('../src/app');
const User = require('../src/models/User');
const Complaint = require('../src/models/Complaint');
const GVP = require('../src/models/GVP');

// Set detection threshold to 2 for testing
process.env.GVP_DETECTION_THRESHOLD = '2';
process.env.GVP_DETECTION_RADIUS_METERS = '200';
process.env.GVP_DETECTION_TIME_DAYS = '30';

let app;
let adminToken, workerToken, citizenToken;
let adminId, workerId, citizenId;
let complaint1Id, complaint2Id;
let gvpId;

const TEST_LOCATION = {
  latitude: 19.076,
  longitude: 72.8777,
};

// Location within 200m of TEST_LOCATION
const NEARBY_LOCATION = {
  latitude: 19.0762,
  longitude: 72.8779,
};

beforeAll(async () => {
  // Connect to test DB
  const testMongoUri = process.env.MONGO_URI || 'mongodb://localhost:27017/sgms_test_gvp';
  await mongoose.connect(testMongoUri, { serverSelectionTimeoutMS: 5000 });
  app = createApp();

  // Clean up
  await User.deleteMany({});
  await Complaint.deleteMany({});
  await GVP.deleteMany({});

  // Create test users
  const admin = await User.create({
    name: 'Test Admin',
    email: 'gvpadmin@test.com',
    password: 'TestREDACTED_DEMO_PASSWORD',
    role: 'admin',
  });
  adminId = admin._id.toString();

  const worker = await User.create({
    name: 'Test Worker',
    email: 'gvpworker@test.com',
    password: 'TestREDACTED_DEMO_PASSWORD',
    role: 'worker',
  });
  workerId = worker._id.toString();

  const citizen = await User.create({
    name: 'Test Citizen',
    email: 'gvpcitizen@test.com',
    password: 'TestCitizen@123',
    role: 'citizen',
  });
  citizenId = citizen._id.toString();

  // Login all users to get tokens
  const adminLogin = await request(app)
    .post('/api/auth/login')
    .send({ email: 'gvpadmin@test.com', password: 'TestREDACTED_DEMO_PASSWORD' });
  adminToken = adminLogin.body.accessToken;

  const workerLogin = await request(app)
    .post('/api/auth/login')
    .send({ email: 'gvpworker@test.com', password: 'TestREDACTED_DEMO_PASSWORD' });
  workerToken = workerLogin.body.accessToken;

  const citizenLogin = await request(app)
    .post('/api/auth/login')
    .send({ email: 'gvpcitizen@test.com', password: 'TestCitizen@123' });
  citizenToken = citizenLogin.body.accessToken;
});

afterAll(async () => {
  await User.deleteMany({});
  await Complaint.deleteMany({});
  await GVP.deleteMany({});
  await mongoose.disconnect();
});

describe('Phase 4 — GVP Detection & Management', () => {
  // ─── Step 1: Create 2 complaints at same location ────────────
  describe('Step 1: Create complaints at same location', () => {
    it('should create complaint #1', async () => {
      // Directly create in DB (complaint creation via API needs image upload)
      const complaint1 = await Complaint.create({
        citizen: citizenId,
        category: 'General Waste',
        description: 'Garbage pile near park entrance',
        location: {
          type: 'Point',
          coordinates: [TEST_LOCATION.longitude, TEST_LOCATION.latitude],
        },
        imageUrl: '/uploads/test1.jpg',
        status: 'Submitted',
      });
      complaint1Id = complaint1._id.toString();
      expect(complaint1).toBeTruthy();
      expect(complaint1.location.type).toBe('Point');
    });

    it('should create complaint #2 nearby', async () => {
      const complaint2 = await Complaint.create({
        citizen: citizenId,
        category: 'Recyclables',
        description: 'Plastic waste accumulating on sidewalk',
        location: {
          type: 'Point',
          coordinates: [NEARBY_LOCATION.longitude, NEARBY_LOCATION.latitude],
        },
        imageUrl: '/uploads/test2.jpg',
        status: 'Submitted',
      });
      complaint2Id = complaint2._id.toString();
      expect(complaint2).toBeTruthy();
    });
  });

  // ─── Step 2: Run GVP detection ──────────────────────────────
  describe('Step 2: Run GVP detection (threshold=2)', () => {
    it('should reject detection by non-admin', async () => {
      const res = await request(app)
        .post('/api/gvp/detect')
        .set('Authorization', `Bearer ${citizenToken}`);
      expect(res.status).toBe(403);
    });

    it('should detect a new recommended GVP', async () => {
      const res = await request(app)
        .post('/api/gvp/detect')
        .set('Authorization', `Bearer ${adminToken}`);

      expect(res.status).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.detected).toBeGreaterThanOrEqual(1);
      expect(res.body.data.length).toBeGreaterThanOrEqual(1);

      // Store GVP ID for subsequent tests
      gvpId = res.body.data[0]._id;

      // Verify the GVP is 'recommended'
      expect(res.body.data[0].status).toBe('recommended');
      expect(res.body.data[0].complaintCount).toBeGreaterThanOrEqual(2);
    });

    it('should not create duplicate GVP on re-detection', async () => {
      const res = await request(app)
        .post('/api/gvp/detect')
        .set('Authorization', `Bearer ${adminToken}`);

      expect(res.status).toBe(200);
      expect(res.body.detected).toBe(0);
    });
  });

  // ─── Step 3: Admin accepts GVP ──────────────────────────────
  describe('Step 3: Admin accepts recommended GVP', () => {
    it('should reject accept by non-admin', async () => {
      const res = await request(app)
        .put(`/api/gvp/${gvpId}/accept`)
        .set('Authorization', `Bearer ${workerToken}`);
      expect(res.status).toBe(403);
    });

    it('should accept the recommended GVP', async () => {
      const res = await request(app)
        .put(`/api/gvp/${gvpId}/accept`)
        .set('Authorization', `Bearer ${adminToken}`)
        .send({ notes: 'Confirmed via field inspection' });

      expect(res.status).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.data.status).toBe('active');
      expect(res.body.data.reviewedBy).toBeTruthy();
    });

    it('should not accept an already active GVP', async () => {
      const res = await request(app)
        .put(`/api/gvp/${gvpId}/accept`)
        .set('Authorization', `Bearer ${adminToken}`);
      expect(res.status).toBe(400);
    });
  });

  // ─── Step 4: Citizen sees active GVP ─────────────────────────
  describe('Step 4: Citizen sees active GVP on map', () => {
    it('citizen should see the active GVP', async () => {
      const res = await request(app)
        .get('/api/gvp')
        .set('Authorization', `Bearer ${citizenToken}`);

      expect(res.status).toBe(200);
      expect(res.body.count).toBeGreaterThanOrEqual(1);
      // All returned GVPs should be active (citizen filter)
      res.body.data.forEach((gvp) => {
        expect(gvp.status).toBe('active');
      });
    });
  });

  // ─── Step 5: Assign worker to GVP ──────────────────────────
  describe('Step 5: Assign worker to active GVP', () => {
    it('should assign worker to the GVP', async () => {
      const res = await request(app)
        .put(`/api/gvp/${gvpId}/assign`)
        .set('Authorization', `Bearer ${adminToken}`)
        .send({ workerId });

      expect(res.status).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.data.assignedWorker).toBeTruthy();
      expect(res.body.data.assignedWorker.name).toBe('Test Worker');
    });
  });

  // ─── Step 6: Worker sees assigned GVP ─────────────────────
  describe('Step 6: Worker views assigned GVPs', () => {
    it('worker should see their assigned GVP', async () => {
      const res = await request(app)
        .get('/api/gvp')
        .set('Authorization', `Bearer ${workerToken}`);

      expect(res.status).toBe(200);
      expect(res.body.count).toBeGreaterThanOrEqual(1);

      const assigned = res.body.data.find((g) => g._id === gvpId);
      expect(assigned).toBeTruthy();
    });
  });

  // ─── Step 7: Get single GVP ────────────────────────────────
  describe('Step 7: Get single GVP by ID', () => {
    it('should return the GVP with full details', async () => {
      const res = await request(app)
        .get(`/api/gvp/${gvpId}`)
        .set('Authorization', `Bearer ${adminToken}`);

      expect(res.status).toBe(200);
      expect(res.body.data._id).toBe(gvpId);
      expect(res.body.data.location.type).toBe('Point');
      expect(res.body.data.status).toBe('active');
    });
  });

  // ─── Step 8: Get config ────────────────────────────────────
  describe('Step 8: Get GVP detection config', () => {
    it('should return config values', async () => {
      const res = await request(app)
        .get('/api/gvp/config')
        .set('Authorization', `Bearer ${adminToken}`);

      expect(res.status).toBe(200);
      expect(res.body.config.threshold).toBe(2);
      expect(res.body.config.radiusMeters).toBe(200);
    });
  });
});
