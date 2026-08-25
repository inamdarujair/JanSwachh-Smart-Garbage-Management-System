const request = require('supertest');
const mongoose = require('mongoose');
const path = require('path');
const createApp = require('../src/app');
const User = require('../src/models/User');
const Complaint = require('../src/models/Complaint');
const Verification = require('../src/models/Verification');

describe('Verification Endpoints', () => {
  let app;
  let citizenToken;
  let workerToken;
  let adminToken;
  let citizenId;
  let workerId;
  let adminId;
  let complaintId;

  beforeAll(async () => {
    const testMongoUri = process.env.TEST_MONGO_URI || 'mongodb://localhost:27017/sgms_test_verif';
    await mongoose.connect(testMongoUri, { serverSelectionTimeoutMS: 5000 });
    app = createApp();

    // Clean up
    await User.deleteMany({});
    await Complaint.deleteMany({});
    await Verification.deleteMany({});

    // Create users
    const citizen = await User.create({
      name: 'Test Citizen',
      email: 'citizen_v@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      phone: '1234567890',
      role: 'citizen',
    });
    citizenId = citizen._id;

    const worker = await User.create({
      name: 'Test Worker',
      email: 'worker_v@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      phone: '0987654321',
      role: 'worker',
    });
    workerId = worker._id;

    const admin = await User.create({
      name: 'Test Admin',
      email: 'admin_v@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      phone: '1112223333',
      role: 'admin',
    });
    adminId = admin._id;

    // Login users
    const resCitizen = await request(app).post('/api/auth/login').send({ email: 'citizen_v@test.com', password: 'REDACTED_TEST_PASSWORD' });
    citizenToken = resCitizen.body.accessToken || resCitizen.body.token;

    const resWorker = await request(app).post('/api/auth/login').send({ email: 'worker_v@test.com', password: 'REDACTED_TEST_PASSWORD' });
    workerToken = resWorker.body.accessToken || resWorker.body.token;

    const resAdmin = await request(app).post('/api/auth/login').send({ email: 'admin_v@test.com', password: 'REDACTED_TEST_PASSWORD' });
    adminToken = resAdmin.body.accessToken || resAdmin.body.token;

    // Create a dummy image file for upload if not exists
    const fs = require('fs');
    const validPng = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==', 'base64');
    fs.writeFileSync(path.join(__dirname, 'dummy.jpg'), validPng);
  }, 30000);

  afterAll(async () => {
    const fs = require('fs');
    if (fs.existsSync(path.join(__dirname, 'dummy.jpg'))) {
      fs.unlinkSync(path.join(__dirname, 'dummy.jpg'));
    }
    await mongoose.connection.close();
  });

  describe('Verification Workflow', () => {
    it('should create a complaint and assign worker to set up', async () => {
      // Create Complaint
      const res1 = await request(app)
        .post('/api/complaints')
        .set('Authorization', `Bearer ${citizenToken}`)
        .field('category', 'General Waste')
        .field('description', 'Test verification')
        .field('latitude', 12.9716)
        .field('longitude', 77.5946)
        .attach('image', path.join(__dirname, 'dummy.jpg'));

      expect(res1.statusCode).toBe(201);
      complaintId = res1.body.data._id;

      // Assign Worker
      const res2 = await request(app)
        .put(`/api/complaints/${complaintId}/assign`)
        .set('Authorization', `Bearer ${adminToken}`)
        .send({ workerId });

      expect(res2.statusCode).toBe(200);
      expect(res2.body.data.status).toBe('Assigned');
    });

    it('should fail upload before image if not worker', async () => {
      const res = await request(app)
        .post('/api/verification/before')
        .set('Authorization', `Bearer ${citizenToken}`)
        .field('complaintId', complaintId)
        .attach('image', path.join(__dirname, 'dummy.jpg'));

      expect(res.statusCode).toBe(403);
    });

    it('should upload before image successfully as worker', async () => {
      const res = await request(app)
        .post('/api/verification/before')
        .set('Authorization', `Bearer ${workerToken}`)
        .field('complaintId', complaintId)
        .attach('image', path.join(__dirname, 'dummy.jpg'));

      expect(res.statusCode).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.data.beforeImageUrl).toBeDefined();
      
      // Check complaint status updated to Cleaning
      const complaintRes = await request(app).get(`/api/complaints/${complaintId}`).set('Authorization', `Bearer ${adminToken}`);
      expect(complaintRes.body.data.status).toBe('Cleaning');
    });

    it('should fail upload after image if not authorized worker', async () => {
      const res = await request(app)
        .post('/api/verification/after')
        .set('Authorization', `Bearer ${citizenToken}`)
        .field('complaintId', complaintId)
        .attach('image', path.join(__dirname, 'dummy.jpg'));

      expect(res.statusCode).toBe(403);
    });

    it('should upload after image successfully as worker', async () => {
      const res = await request(app)
        .post('/api/verification/after')
        .set('Authorization', `Bearer ${workerToken}`)
        .field('complaintId', complaintId)
        .attach('image', path.join(__dirname, 'dummy.jpg'));

      expect(res.statusCode).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.data.afterImageUrl).toBeDefined();
    });

    // We cannot reliably test the external AI API call in this unit test without mocking.
    // Assuming axios is mocked or we get a network error if AI service is not running.
    // For completeness, we can check GET /verification
    it('should get verification details', async () => {
      const res = await request(app)
        .get(`/api/verification/${complaintId}`)
        .set('Authorization', `Bearer ${adminToken}`);

      expect(res.statusCode).toBe(200);
      expect(res.body.data.complaintId).toBe(complaintId);
      expect(res.body.data.aiResult).toBe('pending');
    });
  });

  afterAll(async () => {
    try {
      if (mongoose.connection.readyState !== 0) {
        await mongoose.disconnect();
      }
    } catch (e) {
      // Ignore cleanup error
    }
  });
});
