const request = require('supertest');
const mongoose = require('mongoose');
const createApp = require('../src/app');
const User = require('../src/models/User');
const Complaint = require('../src/models/Complaint');
const GVP = require('../src/models/GVP');
const SystemConfig = require('../src/models/SystemConfig');

const TEST_MONGO_URI = process.env.TEST_MONGO_URI || 'mongodb://localhost:27017/sgms_test';

describe('GVP Work Progress & Citizen Identity System', () => {
  let app;
  let adminToken, worker1Token, worker2Token, citizenToken;
  let adminId, worker1Id, worker2Id, citizenId;
  let testGvpId, complaint1Id, complaint2Id;

  beforeAll(async () => {
    await mongoose.connect(TEST_MONGO_URI, { serverSelectionTimeoutMS: 5000 });
    app = createApp();

    // Clear collections
    await User.deleteMany({});
    await Complaint.deleteMany({});
    await GVP.deleteMany({});
    await SystemConfig.deleteMany({});

    await SystemConfig.getConfig();

    // Create Admin
    const admin = await User.create({
      name: 'Admin Officer',
      email: 'admin_progress@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'admin',
    });
    adminId = admin._id.toString();

    // Create Worker 1
    const worker1 = await User.create({
      name: 'Ramesh Worker',
      email: 'ramesh_progress@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'worker',
      dutyStatus: 'ON_DUTY',
    });
    worker1Id = worker1._id.toString();

    // Create Worker 2
    const worker2 = await User.create({
      name: 'Suresh Worker',
      email: 'suresh_progress@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'worker',
      dutyStatus: 'ON_DUTY',
    });
    worker2Id = worker2._id.toString();

    // Create Citizen with phone number
    const citizen = await User.create({
      name: 'Aisha Khan',
      email: 'aisha_progress@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      phone: '+91 98765 43210',
      role: 'citizen',
    });
    citizenId = citizen._id.toString();

    // Logins
    const resAdmin = await request(app).post('/api/auth/login').send({ email: 'admin_progress@test.com', password: 'REDACTED_TEST_PASSWORD' });
    adminToken = resAdmin.body.accessToken;

    const resW1 = await request(app).post('/api/auth/login').send({ email: 'ramesh_progress@test.com', password: 'REDACTED_TEST_PASSWORD' });
    worker1Token = resW1.body.accessToken;

    const resW2 = await request(app).post('/api/auth/login').send({ email: 'suresh_progress@test.com', password: 'REDACTED_TEST_PASSWORD' });
    worker2Token = resW2.body.accessToken;

    const resCit = await request(app).post('/api/auth/login').send({ email: 'aisha_progress@test.com', password: 'REDACTED_TEST_PASSWORD' });
    citizenToken = resCit.body.accessToken;
  }, 30000);

  afterAll(async () => {
    await mongoose.connection.close();
  });

  it('1. Citizen creates complaints with location', async () => {
    const c1 = await Complaint.create({
      citizen: citizenId,
      category: 'General Waste',
      description: 'Dadar market dumping',
      address: 'Dadar Market, Mumbai',
      location: { type: 'Point', coordinates: [72.842, 19.0178] },
      imageUrl: 'https://res.cloudinary.com/demo/image/upload/sample.jpg',
      status: 'Assigned',
      assignedWorker: worker1Id,
    });
    complaint1Id = c1._id.toString();

    const c2 = await Complaint.create({
      citizen: citizenId,
      category: 'Organic',
      description: 'Vegetable waste dump',
      address: 'Dadar Station, Mumbai',
      location: { type: 'Point', coordinates: [72.843, 19.0179] },
      imageUrl: 'https://res.cloudinary.com/demo/image/upload/sample.jpg',
      status: 'Submitted',
      assignedWorker: worker1Id,
    });
    complaint2Id = c2._id.toString();

    expect(c1.citizen.toString()).toBe(citizenId);
    expect(c2.citizen.toString()).toBe(citizenId);
  });

  it('2. Create active GVP assigned to Worker 1 with source complaints', async () => {
    const gvp = await GVP.create({
      location: { type: 'Point', coordinates: [72.8425, 19.01785] },
      address: 'Dadar Flower Market Waste Zone',
      status: 'active',
      severity: 'High',
      sourceComplaints: [complaint1Id, complaint2Id],
      complaintCount: 2,
      assignedWorker: worker1Id,
      assignmentSource: 'OFFICER',
    });
    testGvpId = gvp._id.toString();
    expect(gvp.assignedWorker.toString()).toBe(worker1Id);
  });

  it('3. Worker 1 can view work progress of assigned GVP with correct metrics', async () => {
    const res = await request(app)
      .get(`/api/gvp/${testGvpId}/work-progress`)
      .set('Authorization', `Bearer ${worker1Token}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.progress.total).toBe(2);
    expect(res.body.data.progress.resolved).toBe(0);
    expect(res.body.data.progress.inProgress).toBe(1);
    expect(res.body.data.progress.pending).toBe(1);
    expect(res.body.data.progress.percentage).toBe(0);

    // Verify Citizen Identity is returned
    expect(res.body.data.complaints.length).toBe(2);
    expect(res.body.data.complaints[0].citizen.name).toBe('Aisha Khan');
    expect(res.body.data.complaints[0].citizen.phone).toBe('+91 98765 43210');
  });

  it('4. Worker 2 CANNOT view work progress of Worker 1 GVP (Security 403 Forbidden)', async () => {
    const res = await request(app)
      .get(`/api/gvp/${testGvpId}/work-progress`)
      .set('Authorization', `Bearer ${worker2Token}`);

    expect(res.statusCode).toBe(403);
    expect(res.body.success).toBe(false);
    expect(res.body.error).toContain('Not authorized');
  });

  it('5. Resolving a complaint increases GVP progress percentage', async () => {
    // Update complaint 1 status to Resolved
    await Complaint.findByIdAndUpdate(complaint1Id, { status: 'Resolved' });

    const res = await request(app)
      .get(`/api/gvp/${testGvpId}/work-progress`)
      .set('Authorization', `Bearer ${worker1Token}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.data.progress.resolved).toBe(1);
    expect(res.body.data.progress.percentage).toBe(50); // 1 of 2 resolved = 50%
  });

  it('6. Worker 1 receives citizen identity on authorized GET /api/complaints', async () => {
    const res = await request(app)
      .get('/api/complaints')
      .set('Authorization', `Bearer ${worker1Token}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.data.length).toBeGreaterThanOrEqual(1);
    const complaint = res.body.data.find((c) => c._id === complaint1Id);
    expect(complaint).toBeDefined();
    expect(complaint.citizen.name).toBe('Aisha Khan');
    expect(complaint.citizen.phone).toBe('+91 98765 43210');
  });

  it('7. Admin can view citizen information and GVP work progress', async () => {
    const resGvp = await request(app)
      .get(`/api/gvp/${testGvpId}/work-progress`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(resGvp.statusCode).toBe(200);
    expect(resGvp.body.data.progress.percentage).toBe(50);

    const resComp = await request(app)
      .get(`/api/complaints/${complaint1Id}`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(resComp.statusCode).toBe(200);
    expect(resComp.body.data.citizen.name).toBe('Aisha Khan');
  });
});
