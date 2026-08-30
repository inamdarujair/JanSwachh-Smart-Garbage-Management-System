const request = require('supertest');
const mongoose = require('mongoose');
const createApp = require('../src/app');
const User = require('../src/models/User');
const Complaint = require('../src/models/Complaint');
const GVP = require('../src/models/GVP');
const SystemConfig = require('../src/models/SystemConfig');

const TEST_MONGO_URI = process.env.TEST_MONGO_URI || 'mongodb://localhost:27017/sgms_test';

describe('Hybrid Task Assignment & Worker Isolation System', () => {
  let app;
  let adminToken, worker1Token, worker2Token, citizenToken;
  let adminId, worker1Id, worker2Id, citizenId;
  let testComplaintId, testGvpId;

  beforeAll(async () => {
    await mongoose.connect(TEST_MONGO_URI, { serverSelectionTimeoutMS: 5000 });
    app = createApp();

    // Clear collections
    await User.deleteMany({});
    await Complaint.deleteMany({});
    await GVP.deleteMany({});
    await SystemConfig.deleteMany({});

    // Ensure SystemConfig is initialized
    await SystemConfig.getConfig();

    // Create Admin
    const admin = await User.create({
      name: 'Admin Officer',
      email: 'officer_hybrid@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'admin',
    });
    adminId = admin._id.toString();

    // Create Worker 1 (ON_DUTY)
    const worker1 = await User.create({
      name: 'Rahul Sharma',
      email: 'rahul_hybrid@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'worker',
      dutyStatus: 'ON_DUTY',
    });
    worker1Id = worker1._id.toString();

    // Create Worker 2 (ON_DUTY)
    const worker2 = await User.create({
      name: 'Aamir Khan',
      email: 'aamir_hybrid@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'worker',
      dutyStatus: 'ON_DUTY',
    });
    worker2Id = worker2._id.toString();

    // Create Citizen
    const citizen = await User.create({
      name: 'Citizen Jane',
      email: 'jane_hybrid@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'citizen',
    });
    citizenId = citizen._id.toString();

    // Login users to get tokens
    const resAdmin = await request(app).post('/api/auth/login').send({ email: 'officer_hybrid@test.com', password: 'REDACTED_TEST_PASSWORD' });
    adminToken = resAdmin.body.accessToken;

    const resW1 = await request(app).post('/api/auth/login').send({ email: 'rahul_hybrid@test.com', password: 'REDACTED_TEST_PASSWORD' });
    worker1Token = resW1.body.accessToken;

    const resW2 = await request(app).post('/api/auth/login').send({ email: 'aamir_hybrid@test.com', password: 'REDACTED_TEST_PASSWORD' });
    worker2Token = resW2.body.accessToken;

    const resCit = await request(app).post('/api/auth/login').send({ email: 'jane_hybrid@test.com', password: 'REDACTED_TEST_PASSWORD' });
    citizenToken = resCit.body.accessToken;
  }, 30000);

  afterAll(async () => {
    await mongoose.connection.close();
  });

  it('1. Citizen creates an unassigned complaint', async () => {
    const res = await Complaint.create({
      citizen: citizenId,
      category: 'General Waste',
      description: 'Overflowing bin at Dadar',
      address: 'Dadar West, Mumbai',
      location: { type: 'Point', coordinates: [72.842, 19.0178] },
      imageUrl: 'https://res.cloudinary.com/demo/image/upload/sample.jpg',
    });
    testComplaintId = res._id.toString();
    expect(res.assignedWorker).toBeNull();
  });

  it('2. Worker can see available unassigned complaints', async () => {
    const res = await request(app)
      .get('/api/complaints/available')
      .set('Authorization', `Bearer ${worker1Token}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.length).toBeGreaterThanOrEqual(1);
    expect(res.body.data[0]._id).toBe(testComplaintId);
  });

  it('3. Worker self-claim updates ownership (Worker 1 claims test complaint)', async () => {
    const res = await request(app)
      .post(`/api/complaints/${testComplaintId}/claim`)
      .set('Authorization', `Bearer ${worker1Token}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.assignedWorker._id.toString()).toBe(worker1Id);
    expect(res.body.data.assignmentSource).toBe('WORKER_SELF');
    expect(res.body.data.assignmentHistory.length).toBe(1);
    expect(res.body.data.assignmentHistory[0].source).toBe('WORKER_SELF');
  });

  it('4. Claimed task disappears from available pool', async () => {
    const res = await request(app)
      .get('/api/complaints/available')
      .set('Authorization', `Bearer ${worker2Token}`);

    expect(res.statusCode).toBe(200);
    const found = res.body.data.some((c) => c._id === testComplaintId);
    expect(found).toBe(false);
  });

  it('5. Worker A gets ONLY Worker A complaints; Worker B gets ONLY Worker B complaints', async () => {
    // Worker 1 fetches complaints
    const resW1 = await request(app)
      .get('/api/complaints')
      .set('Authorization', `Bearer ${worker1Token}`);

    expect(resW1.statusCode).toBe(200);
    expect(resW1.body.data.every((c) => c.assignedWorker._id.toString() === worker1Id)).toBe(true);
    expect(resW1.body.data.some((c) => c._id === testComplaintId)).toBe(true);

    // Worker 2 fetches complaints -> should NOT see testComplaintId
    const resW2 = await request(app)
      .get('/api/complaints')
      .set('Authorization', `Bearer ${worker2Token}`);

    expect(resW2.statusCode).toBe(200);
    expect(resW2.body.data.some((c) => c._id === testComplaintId)).toBe(false);
  });

  it('6. Worker 2 cannot claim an already claimed complaint (Atomic concurrency check)', async () => {
    const res = await request(app)
      .post(`/api/complaints/${testComplaintId}/claim`)
      .set('Authorization', `Bearer ${worker2Token}`);

    expect(res.statusCode).toBe(409);
    expect(res.body.success).toBe(false);
    expect(res.body.error).toContain('already claimed');
  });

  it('7. Worker 2 cannot access or update Worker 1 assignment (Security rejection)', async () => {
    const resGet = await request(app)
      .get(`/api/complaints/${testComplaintId}`)
      .set('Authorization', `Bearer ${worker2Token}`);
    expect(resGet.statusCode).toBe(403);

    const resPut = await request(app)
      .put(`/api/complaints/${testComplaintId}/status`)
      .set('Authorization', `Bearer ${worker2Token}`)
      .send({ status: 'Cleaning' });
    expect(resPut.statusCode).toBe(403);
  });

  it('8. Admin assignment & reassignment changes worker visibility immediately', async () => {
    // Admin reassigns test complaint to Worker 2
    const resReassign = await request(app)
      .put(`/api/complaints/${testComplaintId}/assign`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ workerId: worker2Id });

    expect(resReassign.statusCode).toBe(200);
    expect(resReassign.body.data.assignedWorker._id.toString()).toBe(worker2Id);
    expect(resReassign.body.data.assignmentSource).toBe('OFFICER');

    // Worker 1 queries -> test complaint disappears
    const resW1 = await request(app)
      .get('/api/complaints')
      .set('Authorization', `Bearer ${worker1Token}`);
    expect(resW1.body.data.some((c) => c._id === testComplaintId)).toBe(false);

    // Worker 2 queries -> test complaint appears
    const resW2 = await request(app)
      .get('/api/complaints')
      .set('Authorization', `Bearer ${worker2Token}`);
    expect(resW2.body.data.some((c) => c._id === testComplaintId)).toBe(true);
  });

  it('9. OFF DUTY worker cannot self-claim tasks', async () => {
    const newComp = await Complaint.create({
      citizen: citizenId,
      category: 'Recyclables',
      description: 'Plastic bottles accumulation',
      address: 'Bandra West, Mumbai',
      location: { type: 'Point', coordinates: [72.83, 19.05] },
      imageUrl: 'https://res.cloudinary.com/demo/image/upload/sample.jpg',
    });

    await User.findByIdAndUpdate(worker1Id, { dutyStatus: 'OFF_DUTY' });

    const res = await request(app)
      .post(`/api/complaints/${newComp._id}/claim`)
      .set('Authorization', `Bearer ${worker1Token}`);

    expect(res.statusCode).toBe(400);
    expect(res.body.error).toContain('OFF DUTY');

    await User.findByIdAndUpdate(worker1Id, { dutyStatus: 'ON_DUTY' });
  });

  it('10. Worker cannot claim if active task limit is reached', async () => {
    const config = await SystemConfig.getConfig();
    config.maxActiveTasksPerWorker = 1;
    await config.save();

    const c1 = await Complaint.create({
      citizen: citizenId,
      category: 'Hazardous',
      description: 'Chemical waste',
      location: { type: 'Point', coordinates: [72.8, 19.0] },
      imageUrl: 'http://example.com/img.jpg',
    });

    const c2 = await Complaint.create({
      citizen: citizenId,
      category: 'Organic',
      description: 'Food waste',
      location: { type: 'Point', coordinates: [72.8, 19.0] },
      imageUrl: 'http://example.com/img.jpg',
    });

    const res1 = await request(app)
      .post(`/api/complaints/${c1._id}/claim`)
      .set('Authorization', `Bearer ${worker1Token}`);
    expect(res1.statusCode).toBe(200);

    const res2 = await request(app)
      .post(`/api/complaints/${c2._id}/claim`)
      .set('Authorization', `Bearer ${worker1Token}`);

    expect(res2.statusCode).toBe(400);
    expect(res2.body.error).toContain('active task limit');

    config.maxActiveTasksPerWorker = 8;
    await config.save();
  });

  it('10b. Admin can assign up to 8 tasks to the same worker; 9th task is rejected with capacity error', async () => {
    const config = await SystemConfig.getConfig();
    config.maxActiveTasksPerWorker = 8;
    await config.save();

    // Create a fresh worker for capacity testing
    const capWorker = await User.create({
      name: 'Capacity Test Worker',
      email: 'cap_worker@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'worker',
      dutyStatus: 'ON_DUTY',
    });
    const capWorkerId = capWorker._id.toString();

    // Create 9 complaints
    const complaints = [];
    for (let i = 1; i <= 9; i++) {
      const c = await Complaint.create({
        citizen: citizenId,
        category: 'General Waste',
        description: `Description for task ${i}`,
        location: { type: 'Point', coordinates: [72.8 + i * 0.001, 19.0 + i * 0.001] },
        imageUrl: 'http://example.com/img.jpg',
      });
      complaints.push(c);
    }

    // Assign tasks 1..8 -> all 8 accepted
    for (let i = 0; i < 8; i++) {
      const res = await request(app)
        .put(`/api/complaints/${complaints[i]._id}/assign`)
        .set('Authorization', `Bearer ${adminToken}`)
        .send({ workerId: capWorkerId });

      expect(res.statusCode).toBe(200);
      expect(res.body.success).toBe(true);
      expect(res.body.data.assignedWorker._id.toString()).toBe(capWorkerId);
    }

    // Assign 9th task -> rejected with 400 and clear worker capacity reached message
    const res9 = await request(app)
      .put(`/api/complaints/${complaints[8]._id}/assign`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ workerId: capWorkerId });

    expect(res9.statusCode).toBe(400);
    expect(res9.body.success).toBe(false);
    expect(res9.body.error.toLowerCase()).toContain('worker capacity reached');
  });

  it('11. GVP ownership isolation works (Worker 2 claims GVP)', async () => {
    const gvp = await GVP.create({
      location: { type: 'Point', coordinates: [72.85, 19.02] },
      address: 'Marine Drive Hotspot',
      status: 'active',
      severity: 'High',
      complaintCount: 5,
    });
    testGvpId = gvp._id.toString();

    // Worker 2 claims GVP
    const resClaim = await request(app)
      .post(`/api/gvp/${testGvpId}/claim`)
      .set('Authorization', `Bearer ${worker2Token}`);

    expect(resClaim.statusCode).toBe(200);
    expect(resClaim.body.data.assignedWorker._id.toString()).toBe(worker2Id);

    // Worker 2 GET /api/gvp -> sees GVP
    const resW2GVP = await request(app)
      .get('/api/gvp')
      .set('Authorization', `Bearer ${worker2Token}`);
    expect(resW2GVP.body.data.some((g) => g._id === testGvpId)).toBe(true);

    // Worker 1 GET /api/gvp -> DOES NOT see GVP
    const resW1GVP = await request(app)
      .get('/api/gvp')
      .set('Authorization', `Bearer ${worker1Token}`);
    expect(resW1GVP.body.data.some((g) => g._id === testGvpId)).toBe(false);
  });

  it('12. Existing Admin assignment remains functional for GVPs', async () => {
    const gvp2 = await GVP.create({
      location: { type: 'Point', coordinates: [72.86, 19.03] },
      address: 'Fort Heritage Spot',
      status: 'active',
      severity: 'Medium',
      complaintCount: 3,
    });

    // Admin assigns GVP2 to Worker 1
    const resAssign = await request(app)
      .put(`/api/gvp/${gvp2._id}/assign`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ workerId: worker1Id });

    expect(resAssign.statusCode).toBe(200);
    expect(resAssign.body.data.assignedWorker._id.toString()).toBe(worker1Id);

    // Worker 1 sees GVP2
    const resW1 = await request(app)
      .get('/api/gvp')
      .set('Authorization', `Bearer ${worker1Token}`);
    expect(resW1.body.data.some((g) => g._id === gvp2._id.toString())).toBe(true);

    // Worker 2 does NOT see GVP2
    const resW2 = await request(app)
      .get('/api/gvp')
      .set('Authorization', `Bearer ${worker2Token}`);
    expect(resW2.body.data.some((g) => g._id === gvp2._id.toString())).toBe(false);
  });

  it('13. Admin can fetch assignment statistics breakdown & history feed', async () => {
    const res = await request(app)
      .get('/api/complaints/assignment-stats')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.data.officerAssigned).toBeGreaterThanOrEqual(1);
    expect(res.body.data.workerSelfAssigned).toBeGreaterThanOrEqual(1);
    expect(res.body.data.activityFeed.length).toBeGreaterThanOrEqual(1);
  });
});
