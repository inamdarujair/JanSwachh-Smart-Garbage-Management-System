const request = require('supertest');
const mongoose = require('mongoose');
const createApp = require('../src/app');
const User = require('../src/models/User');
const Complaint = require('../src/models/Complaint');
const GVP = require('../src/models/GVP');
const SystemConfig = require('../src/models/SystemConfig');

const TEST_MONGO_URI = process.env.TEST_MONGO_URI || 'mongodb://localhost:27017/sgms_test';

describe('Admin Released Assignments Management System (Phase 2)', () => {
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
      name: 'Admin Boss',
      email: 'admin_mgmt@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'admin',
    });
    adminId = admin._id.toString();

    const worker1 = await User.create({
      name: 'Worker One',
      email: 'worker1_mgmt@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'worker',
      dutyStatus: 'ON_DUTY',
    });
    worker1Id = worker1._id.toString();

    const worker2 = await User.create({
      name: 'Worker Two',
      email: 'worker2_mgmt@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'worker',
      dutyStatus: 'ON_DUTY',
    });
    worker2Id = worker2._id.toString();

    const citizen = await User.create({
      name: 'Citizen Bob',
      email: 'bob_mgmt@test.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'citizen',
    });
    citizenId = citizen._id.toString();

    // Get tokens
    const resAdmin = await request(app).post('/api/auth/login').send({ email: 'admin_mgmt@test.com', password: 'REDACTED_TEST_PASSWORD' });
    adminToken = resAdmin.body.accessToken;

    const resW1 = await request(app).post('/api/auth/login').send({ email: 'worker1_mgmt@test.com', password: 'REDACTED_TEST_PASSWORD' });
    worker1Token = resW1.body.accessToken;

    const resW2 = await request(app).post('/api/auth/login').send({ email: 'worker2_mgmt@test.com', password: 'REDACTED_TEST_PASSWORD' });
    worker2Token = resW2.body.accessToken;

    const resCit = await request(app).post('/api/auth/login').send({ email: 'bob_mgmt@test.com', password: 'REDACTED_TEST_PASSWORD' });
    citizenToken = resCit.body.accessToken;

    // Create complaint and GVP, then release them as Worker 1
    const complaint = await Complaint.create({
      citizen: citizenId,
      category: 'Hazardous',
      description: 'Chemical leak near station',
      location: { type: 'Point', coordinates: [72.84, 19.01] },
      imageUrl: 'http://example.com/chem.jpg',
      assignedWorker: worker1Id,
      status: 'Assigned',
    });
    testComplaintId = complaint._id.toString();

    await request(app)
      .post(`/api/complaints/${testComplaintId}/release`)
      .set('Authorization', `Bearer ${worker1Token}`)
      .send({ reason: 'Vehicle / equipment unavailable', details: 'Brake failure' });

    const gvp = await GVP.create({
      location: { type: 'Point', coordinates: [72.85, 19.02] },
      address: 'Central Market Spot',
      status: 'active',
      severity: 'High',
      complaintCount: 3,
      assignedWorker: worker1Id,
    });
    testGvpId = gvp._id.toString();

    await request(app)
      .post(`/api/gvp/${testGvpId}/release`)
      .set('Authorization', `Bearer ${worker1Token}`)
      .send({ reason: 'Safety concern', details: 'Unstable wall structure' });
  }, 30000);

  afterAll(async () => {
    await mongoose.connection.close();
  });

  it('1. Worker or Citizen accessing admin endpoints returns 403 Forbidden', async () => {
    const resW = await request(app)
      .get('/api/admin/released-assignments')
      .set('Authorization', `Bearer ${worker1Token}`);
    expect(resW.statusCode).toBe(403);

    const resC = await request(app)
      .get('/api/admin/released-assignments')
      .set('Authorization', `Bearer ${citizenToken}`);
    expect(resC.statusCode).toBe(403);
  });

  it('2. Admin gets released assignments list and live summary metrics', async () => {
    const res = await request(app)
      .get('/api/admin/released-assignments')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.summary).toBeDefined();
    expect(res.body.summary.totalReleased).toBe(2);
    expect(res.body.summary.pendingReview).toBe(2);
    expect(res.body.summary.complaintsReleased).toBe(1);
    expect(res.body.summary.gvpsReleased).toBe(1);
    expect(res.body.data.length).toBe(2);
  });

  it('3. Filtering by type=COMPLAINT returns only released complaints', async () => {
    const res = await request(app)
      .get('/api/admin/released-assignments?type=COMPLAINT')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.data.length).toBe(1);
    expect(res.body.data[0].type).toBe('COMPLAINT');
  });

  it('4. Admin rejects release without reason returns 400 Bad Request', async () => {
    const res = await request(app)
      .post(`/api/admin/released-assignments/${testComplaintId}/review`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'REJECT', type: 'COMPLAINT', reason: '' });

    expect(res.statusCode).toBe(400);
    expect(res.body.success).toBe(false);
    expect(res.body.error).toContain('requires a reason');
  });

  it('5. Admin approves GVP release -> reviewStatus updated to APPROVED', async () => {
    const res = await request(app)
      .post(`/api/admin/released-assignments/${testGvpId}/review`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'APPROVE', type: 'GVP' });

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.reviewStatus).toBe('APPROVED');

    const updated = await GVP.findById(testGvpId);
    expect(updated.reviewStatus).toBe('APPROVED');
  });

  it('6. Admin reassigns released complaint to Worker 2 -> ownership transferred', async () => {
    const res = await request(app)
      .post(`/api/admin/released-assignments/${testComplaintId}/reassign`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ newWorkerId: worker2Id, type: 'COMPLAINT' });

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);

    const updated = await Complaint.findById(testComplaintId);
    expect(updated.assignedWorker.toString()).toBe(worker2Id);
    expect(updated.status).toBe('Assigned');
    expect(updated.reviewStatus).toBe('REASSIGNED');
  });

  it('6b. Admin rejects release with reason -> task restored back to releasing worker', async () => {
    // Create another complaint and release it as Worker 1
    const compToReject = await Complaint.create({
      citizen: citizenId,
      category: 'Recyclables',
      description: 'Cartons piling up',
      location: { type: 'Point', coordinates: [72.84, 19.01] },
      imageUrl: 'http://example.com/box.jpg',
      assignedWorker: worker1Id,
      status: 'In Progress',
    });
    const compId = compToReject._id.toString();

    await request(app)
      .post(`/api/complaints/${compId}/release`)
      .set('Authorization', `Bearer ${worker1Token}`)
      .send({ reason: 'Personal emergency' });

    // Admin rejects release request with reason
    const res = await request(app)
      .post(`/api/admin/released-assignments/${compId}/review`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ action: 'REJECT', type: 'COMPLAINT', reason: 'Emergency resolved, please complete task' });

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.reviewStatus).toBe('REJECTED');

    const restored = await Complaint.findById(compId);
    expect(restored.assignedWorker.toString()).toBe(worker1Id);
    expect(restored.status).toBe('In Progress');
    expect(restored.reviewStatus).toBe('REJECTED');
  });

  it('7. Reassigning to a worker with 10 active tasks returns 400 Worker capacity reached', async () => {
    const config = await SystemConfig.getConfig();
    const maxCapacity = config.maxActiveTasksPerWorker;

    // Check how many tasks Worker 2 currently has
    const currentActive = await Complaint.countDocuments({ assignedWorker: worker2Id, status: { $ne: 'Resolved' } });
    const needToCreate = maxCapacity - currentActive;

    const complaintsToCreate = [];
    for (let i = 0; i < needToCreate; i++) {
      complaintsToCreate.push({
        citizen: citizenId,
        category: 'General Waste',
        description: `Capacity fill ${i}`,
        location: { type: 'Point', coordinates: [72.84, 19.01] },
        imageUrl: 'http://example.com/img.jpg',
        assignedWorker: worker2Id,
        status: 'Assigned',
      });
    }
    await Complaint.insertMany(complaintsToCreate);

    // Worker 2 now has exactly maxCapacity active tasks!
    const extraComplaint = await Complaint.create({
      citizen: citizenId,
      category: 'Organic',
      description: 'Extra complaint',
      location: { type: 'Point', coordinates: [72.84, 19.01] },
      imageUrl: 'http://example.com/img.jpg',
      assignedWorker: worker1Id,
      status: 'Submitted',
    });

    const res = await request(app)
      .post(`/api/admin/released-assignments/${extraComplaint._id}/reassign`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ newWorkerId: worker2Id, type: 'COMPLAINT' });

    expect(res.statusCode).toBe(400);
    expect(res.body.success).toBe(false);
    expect(res.body.error).toContain('Worker capacity reached');
  });

  it('8. Worker capacity explicitly respects the configured limit of 8 active tasks', async () => {
    // Set system config limit to 8
    const config = await SystemConfig.getConfig();
    config.maxActiveTasksPerWorker = 8;
    await config.save();

    // Reset Worker 1 complaints to exactly 7 active tasks
    await Complaint.deleteMany({ assignedWorker: worker1Id });
    const complaintsTo7 = [];
    for (let i = 0; i < 7; i++) {
      complaintsTo7.push({
        citizen: citizenId,
        category: 'General Waste',
        description: `Capacity test item ${i}`,
        location: { type: 'Point', coordinates: [72.84, 19.01] },
        imageUrl: 'http://example.com/item.jpg',
        assignedWorker: worker1Id,
        status: 'Assigned',
      });
    }
    await Complaint.insertMany(complaintsTo7);

    // Create 8th complaint and release it
    const task8 = await Complaint.create({
      citizen: citizenId,
      category: 'General Waste',
      description: '8th task item',
      location: { type: 'Point', coordinates: [72.84, 19.01] },
      imageUrl: 'http://example.com/item8.jpg',
      assignedWorker: worker2Id,
      status: 'Submitted',
    });

    // Reassigning 8th task to Worker 1 should SUCCEED (7 -> 8 tasks)
    const res8 = await request(app)
      .post(`/api/admin/released-assignments/${task8._id}/reassign`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ newWorkerId: worker1Id, type: 'COMPLAINT' });

    expect(res8.statusCode).toBe(200);
    expect(res8.body.success).toBe(true);

    // Create 9th complaint and attempt to reassign to Worker 1 (who now has 8 tasks)
    const task9 = await Complaint.create({
      citizen: citizenId,
      category: 'General Waste',
      description: '9th task item',
      location: { type: 'Point', coordinates: [72.84, 19.01] },
      imageUrl: 'http://example.com/item9.jpg',
      assignedWorker: worker2Id,
      status: 'Submitted',
    });

    const res9 = await request(app)
      .post(`/api/admin/released-assignments/${task9._id}/reassign`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ newWorkerId: worker1Id, type: 'COMPLAINT' });

    expect(res9.statusCode).toBe(400);
    expect(res9.body.success).toBe(false);
    expect(res9.body.error).toContain('Worker capacity reached');
    expect(res9.body.error).toContain('limit is 8');
  });
});
