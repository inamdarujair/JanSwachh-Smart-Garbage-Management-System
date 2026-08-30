const request = require('supertest');
const mongoose = require('mongoose');
const createApp = require('../src/app');
const User = require('../src/models/User');
const Complaint = require('../src/models/Complaint');
const GVP = require('../src/models/GVP');
const SystemConfig = require('../src/models/SystemConfig');

const TEST_MONGO_URI = process.env.TEST_MONGO_URI || 'mongodb://localhost:27017/sgms_test';

describe('Worker Assignment Release System (Phase 1)', () => {
  let app;
  let adminToken, worker1Token, worker2Token, citizenToken;
  let adminId, worker1Id, worker2Id, citizenId;
  let testComplaintId, testGvpId;

  beforeAll(async () => {
    await mongoose.connect(TEST_MONGO_URI, { serverSelectionTimeoutMS: 5000 });
    app = createApp();

    await User.deleteMany({});
    await Complaint.deleteMany({});
    await GVP.deleteMany({});
    await SystemConfig.deleteMany({});

    await SystemConfig.getConfig();

    // Create users
    const admin = await User.create({
      name: 'Admin Officer',
      email: 'admin_release@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'admin',
    });
    adminId = admin._id.toString();

    const worker1 = await User.create({
      name: 'Rahul Worker',
      email: 'rahul_release@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'worker',
      dutyStatus: 'ON_DUTY',
    });
    worker1Id = worker1._id.toString();

    const worker2 = await User.create({
      name: 'Aamir Worker',
      email: 'aamir_release@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'worker',
      dutyStatus: 'ON_DUTY',
    });
    worker2Id = worker2._id.toString();

    const citizen = await User.create({
      name: 'Citizen Jane',
      email: 'jane_release@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'citizen',
    });
    citizenId = citizen._id.toString();

    // Get tokens
    const resAdmin = await request(app).post('/api/auth/login').send({ email: 'admin_release@test.com', password: 'REDACTED_TEST_PASSWORD' });
    adminToken = resAdmin.body.accessToken;

    const resW1 = await request(app).post('/api/auth/login').send({ email: 'rahul_release@test.com', password: 'REDACTED_TEST_PASSWORD' });
    worker1Token = resW1.body.accessToken;

    const resW2 = await request(app).post('/api/auth/login').send({ email: 'aamir_release@test.com', password: 'REDACTED_TEST_PASSWORD' });
    worker2Token = resW2.body.accessToken;

    const resCit = await request(app).post('/api/auth/login').send({ email: 'jane_release@test.com', password: 'REDACTED_TEST_PASSWORD' });
    citizenToken = resCit.body.accessToken;
  }, 30000);

  afterAll(async () => {
    await mongoose.connection.close();
  });

  it('1. Setup assigned complaint and GVP for Worker 1', async () => {
    const complaint = await Complaint.create({
      citizen: citizenId,
      category: 'General Waste',
      description: 'Dadar Market waste',
      location: { type: 'Point', coordinates: [72.84, 19.01] },
      imageUrl: 'http://example.com/img.jpg',
      assignedWorker: worker1Id,
      status: 'Assigned',
      assignedBy: adminId,
      assignedAt: new Date(),
    });
    testComplaintId = complaint._id.toString();

    const gvp = await GVP.create({
      location: { type: 'Point', coordinates: [72.85, 19.02] },
      address: 'Marine Drive Spot',
      status: 'active',
      severity: 'High',
      complaintCount: 4,
      assignedWorker: worker1Id,
      assignedBy: adminId,
      assignedAt: new Date(),
    });
    testGvpId = gvp._id.toString();
  });

  it('2. Releasing without reason returns 400 Bad Request', async () => {
    const res = await request(app)
      .post(`/api/complaints/${testComplaintId}/release`)
      .set('Authorization', `Bearer ${worker1Token}`)
      .send({ reason: '' });

    expect(res.statusCode).toBe(400);
    expect(res.body.success).toBe(false);
    expect(res.body.error).toContain('Please provide a reason');
  });

  it('3. Releasing non-existent assignment returns 404 Not Found', async () => {
    const fakeId = new mongoose.Types.ObjectId().toString();
    const res = await request(app)
      .post(`/api/complaints/${fakeId}/release`)
      .set('Authorization', `Bearer ${worker1Token}`)
      .send({ reason: 'Safety concern' });

    expect(res.statusCode).toBe(404);
    expect(res.body.success).toBe(false);
  });

  it('4. Worker 2 attempting to release Worker 1 complaint returns 403 Forbidden', async () => {
    const res = await request(app)
      .post(`/api/complaints/${testComplaintId}/release`)
      .set('Authorization', `Bearer ${worker2Token}`)
      .send({ reason: 'Too far from location' });

    expect(res.statusCode).toBe(403);
    expect(res.body.success).toBe(false);
    expect(res.body.error).toContain('Not authorized');
  });

  it('5. Worker 1 releases assigned complaint with reason -> 200 OK & history updated', async () => {
    const res = await request(app)
      .post(`/api/complaints/${testComplaintId}/release`)
      .set('Authorization', `Bearer ${worker1Token}`)
      .send({ reason: 'Vehicle / equipment unavailable', details: 'Truck breakdown near Dadar' });

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.assignedWorker).toBeNull();
    expect(res.body.data.status).toBe('Submitted');

    const updated = await Complaint.findById(testComplaintId);
    expect(updated.assignedWorker).toBeNull();
    const lastHistory = updated.assignmentHistory[updated.assignmentHistory.length - 1];
    expect(lastHistory.action).toBe('RELEASED');
    expect(lastHistory.source).toBe('WORKER_RELEASE');
    expect(lastHistory.reason).toBe('Vehicle / equipment unavailable');
    expect(lastHistory.details).toBe('Truck breakdown near Dadar');
  });

  it('6. Released complaint reappears in available complaints pool for Worker 2', async () => {
    const res = await request(app)
      .get('/api/complaints/available')
      .set('Authorization', `Bearer ${worker2Token}`);

    expect(res.statusCode).toBe(200);
    const found = res.body.data.some((c) => c._id === testComplaintId);
    expect(found).toBe(true);
  });

  it('7. Worker 1 releases assigned GVP with reason -> 200 OK & history updated', async () => {
    const res = await request(app)
      .post(`/api/gvp/${testGvpId}/release`)
      .set('Authorization', `Bearer ${worker1Token}`)
      .send({ reason: 'Workload too high', details: 'Overwhelmed today' });

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.assignedWorker).toBeNull();
    expect(res.body.data.status).toBe('active');

    const updated = await GVP.findById(testGvpId);
    expect(updated.assignedWorker).toBeNull();
    const lastHistory = updated.assignmentHistory[updated.assignmentHistory.length - 1];
    expect(lastHistory.action).toBe('RELEASED');
    expect(lastHistory.reason).toBe('Workload too high');
  });

  it('8. Released GVP reappears in available GVPs pool for Worker 2', async () => {
    const res = await request(app)
      .get('/api/gvp/available')
      .set('Authorization', `Bearer ${worker2Token}`);

    expect(res.statusCode).toBe(200);
    const found = res.body.data.some((g) => g._id === testGvpId);
    expect(found).toBe(true);
  });

  it('9. Releasing already resolved complaint returns 409 Conflict', async () => {
    const resolvedComp = await Complaint.create({
      citizen: citizenId,
      category: 'Organic',
      description: 'Done task',
      location: { type: 'Point', coordinates: [72.84, 19.01] },
      imageUrl: 'http://example.com/img.jpg',
      assignedWorker: worker1Id,
      status: 'Resolved',
    });

    const res = await request(app)
      .post(`/api/complaints/${resolvedComp._id}/release`)
      .set('Authorization', `Bearer ${worker1Token}`)
      .send({ reason: 'Other', details: 'Trying to release resolved' });

    expect(res.statusCode).toBe(409);
    expect(res.body.success).toBe(false);
  });
});
