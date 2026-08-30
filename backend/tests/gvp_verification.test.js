const request = require('supertest');
const mongoose = require('mongoose');
const path = require('path');
const fs = require('fs');
const createApp = require('../src/app');
const User = require('../src/models/User');
const GVP = require('../src/models/GVP');
const Verification = require('../src/models/Verification');
const SystemConfig = require('../src/models/SystemConfig');

const TEST_MONGO_URI = process.env.TEST_MONGO_URI || 'mongodb://localhost:27017/sgms_test_gvpverif';

describe('Standalone GVP Verification System (Fix Verification)', () => {
  let app;
  let workerToken, workerId, gvpId;
  const dummyImagePath = path.join(__dirname, 'dummy_gvp_test.jpg');

  beforeAll(async () => {
    await mongoose.connect(TEST_MONGO_URI, { serverSelectionTimeoutMS: 5000 });
    app = createApp();

    await User.deleteMany({});
    await GVP.deleteMany({});
    await Verification.deleteMany({});
    await SystemConfig.deleteMany({});

    await SystemConfig.getConfig();

    // Create a valid image buffer for upload testing
    const validPng = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==', 'base64');
    fs.writeFileSync(dummyImagePath, validPng);

    const worker = await User.create({
      name: 'GVP Worker',
      email: 'gvp_worker_test@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'worker',
      dutyStatus: 'ON_DUTY',
    });
    workerId = worker._id.toString();

    const resLogin = await request(app)
      .post('/api/auth/login')
      .send({ email: 'gvp_worker_test@test.com', password: 'REDACTED_TEST_PASSWORD' });
    workerToken = resLogin.body.accessToken;

    const gvp = await GVP.create({
      location: { type: 'Point', coordinates: [72.85, 19.05] },
      address: 'Thane Station Hotspot',
      status: 'active',
      severity: 'High',
      complaintCount: 5,
      assignedWorker: workerId,
    });
    gvpId = gvp._id.toString();
  }, 30000);

  afterAll(async () => {
    if (fs.existsSync(dummyImagePath)) {
      fs.unlinkSync(dummyImagePath);
    }
    await mongoose.connection.close();
  });

  it('1. Upload BEFORE photo for standalone GVP does NOT create dummy complaint or throw validation error', async () => {
    const res = await request(app)
      .post('/api/verification/before')
      .set('Authorization', `Bearer ${workerToken}`)
      .field('complaintId', gvpId)
      .attach('image', dummyImagePath);

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.gvpId.toString()).toBe(gvpId);
    expect(res.body.data.beforeImageUrl).toBeDefined();

    // Verify NO complaint was created
    const VerificationModel = require('../src/models/Verification');
    const v = await VerificationModel.findOne({ gvpId });
    expect(v).not.toBeNull();
    expect(v.complaintId).toBeNull();
  });

  it('2. Upload AFTER photo for standalone GVP succeeds', async () => {
    const res = await request(app)
      .post('/api/verification/after')
      .set('Authorization', `Bearer ${workerToken}`)
      .field('complaintId', gvpId)
      .attach('image', dummyImagePath);

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.afterImageUrl).toBeDefined();
    expect(res.body.data.afterImageUrl).not.toBe('pending');
  });

  it('3. GET /api/verification/:gvpId returns the verification record', async () => {
    const res = await request(app)
      .get(`/api/verification/${gvpId}`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.gvpId.toString()).toBe(gvpId);
  });
});
