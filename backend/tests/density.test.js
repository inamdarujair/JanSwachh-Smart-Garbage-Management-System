/**
 * Complaint Density & Hotspot Map API Tests
 */

const request = require('supertest');
const mongoose = require('mongoose');
const createApp = require('../src/app');
const User = require('../src/models/User');
const Complaint = require('../src/models/Complaint');
const GVP = require('../src/models/GVP');

let app;
let adminToken, workerToken, citizenToken;
let adminId, workerId, citizenId;

beforeAll(async () => {
  if (mongoose.connection.readyState === 0) {
    const testMongoUri = process.env.MONGO_URI || 'mongodb://localhost:27017/sgms_test';
    await mongoose.connect(testMongoUri, { serverSelectionTimeoutMS: 5000 });
  }
  app = createApp();

  await User.deleteMany({ email: /density/ });
  await Complaint.deleteMany({ citizen: { $in: [adminId, workerId, citizenId].filter(Boolean) } });

  // 1. Create Admin
  const admin = await User.create({
    name: 'Density Admin',
    email: 'densityadmin@test.com',
    password: 'Password123!',
    role: 'admin',
  });
  adminId = admin._id.toString();

  // 2. Create Worker
  const worker = await User.create({
    name: 'Density Worker',
    email: 'densityworker@test.com',
    password: 'Password123!',
    role: 'worker',
  });
  workerId = worker._id.toString();

  // 3. Create Citizen
  const citizen = await User.create({
    name: 'Density Citizen',
    email: 'densitycitizen@test.com',
    password: 'Password123!',
    role: 'citizen',
  });
  citizenId = citizen._id.toString();

  // Login tokens
  const adminLogin = await request(app).post('/api/auth/login').send({ email: 'densityadmin@test.com', password: 'Password123!' });
  adminToken = adminLogin.body.accessToken;

  const workerLogin = await request(app).post('/api/auth/login').send({ email: 'densityworker@test.com', password: 'Password123!' });
  workerToken = workerLogin.body.accessToken;

  const citizenLogin = await request(app).post('/api/auth/login').send({ email: 'densitycitizen@test.com', password: 'Password123!' });
  citizenToken = citizenLogin.body.accessToken;
});

afterAll(async () => {
  await User.deleteMany({ email: /density/ });
  await Complaint.deleteMany({ description: { $regex: /Trash|issue|low|high|today|zero|valid|^[ABC]$/i } });
  await GVP.deleteMany({ notes: /density/i });
});

describe('GET /api/complaints/density - Security & Role Authorization', () => {
  test('Admin can access complaint density analytics (200 OK)', async () => {
    const res = await request(app)
      .get('/api/complaints/density')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data).toHaveProperty('totalComplaints');
    expect(res.body.data).toHaveProperty('zones');
  });

  test('Worker unauthorized access is blocked (403 Forbidden)', async () => {
    const res = await request(app)
      .get('/api/complaints/density')
      .set('Authorization', `Bearer ${workerToken}`);

    expect(res.statusCode).toBe(403);
    expect(res.body.success).toBe(false);
  });

  test('Citizen unauthorized access is blocked (403 Forbidden)', async () => {
    const res = await request(app)
      .get('/api/complaints/density')
      .set('Authorization', `Bearer ${citizenToken}`);

    expect(res.statusCode).toBe(403);
    expect(res.body.success).toBe(false);
  });

  test('Unauthenticated request is rejected (401 Unauthorized)', async () => {
    const res = await request(app).get('/api/complaints/density');
    expect(res.statusCode).toBe(401);
  });

  test('Citizen CAN access GET /api/complaints/public-density (200 OK) without PII', async () => {
    const res = await request(app)
      .get('/api/complaints/public-density')
      .set('Authorization', `Bearer ${citizenToken}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data).toHaveProperty('totalComplaints');
    expect(res.body.data).toHaveProperty('zones');
    // Ensure no admin internal fields like nearbyGvps or assignedWorkersCount exist in public endpoint
    if (res.body.data.zones.length > 0) {
      expect(res.body.data.zones[0]).not.toHaveProperty('nearbyGvps');
      expect(res.body.data.zones[0]).not.toHaveProperty('assignedWorkersCount');
    }
  });
});

describe('GET /api/complaints/density - Real Data Aggregation & Logic', () => {
  test('Empty complaint dataset returns zero counts and empty zones', async () => {
    await Complaint.deleteMany({});

    const res = await request(app)
      .get('/api/complaints/density')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.data.totalComplaints).toBe(0);
    expect(res.body.data.criticalHotspots).toBe(0);
    expect(res.body.data.highDensityAreas).toBe(0);
    expect(res.body.data.zones).toEqual([]);
  });

  test('Aggregates multiple complaints in same geographic area into a single zone', async () => {
    await Complaint.deleteMany({});

    const loc1 = [72.8777, 19.0760]; // Kurla West
    const loc2 = [72.8778, 19.0761]; // Nearby Kurla West

    await Complaint.create([
      { citizen: citizenId, category: 'General Waste', description: 'Trash 1', imageUrl: '/uploads/t1.jpg', location: { type: 'Point', coordinates: loc1 }, status: 'Submitted', priority: 'High' },
      { citizen: citizenId, category: 'General Waste', description: 'Trash 2', imageUrl: '/uploads/t2.jpg', location: { type: 'Point', coordinates: loc2 }, status: 'Submitted', priority: 'High' },
      { citizen: citizenId, category: 'Organic', description: 'Trash 3', imageUrl: '/uploads/t3.jpg', location: { type: 'Point', coordinates: loc1 }, status: 'Assigned', priority: 'Medium', assignedWorker: workerId },
    ]);

    const res = await request(app)
      .get('/api/complaints/density')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.data.totalComplaints).toBe(3);
    expect(res.body.data.zones.length).toBe(1);
    expect(res.body.data.zones[0].complaintCount).toBe(3);
    expect(res.body.data.zones[0].densityLevel).toBe('MODERATE');
    expect(res.body.data.zones[0].pendingCount).toBe(3);
  });

  test('Filters complaints by status correctly (pending, in_progress, resolved)', async () => {
    await Complaint.deleteMany({});

    const loc = [72.8777, 19.0760];
    await Complaint.create([
      { citizen: citizenId, category: 'General Waste', description: 'A', imageUrl: '/u/1.jpg', location: { type: 'Point', coordinates: loc }, status: 'Submitted' },
      { citizen: citizenId, category: 'General Waste', description: 'B', imageUrl: '/u/2.jpg', location: { type: 'Point', coordinates: loc }, status: 'In Progress' },
      { citizen: citizenId, category: 'General Waste', description: 'C', imageUrl: '/u/3.jpg', location: { type: 'Point', coordinates: loc }, status: 'Resolved' },
    ]);

    const pendingRes = await request(app).get('/api/complaints/density?status=pending').set('Authorization', `Bearer ${adminToken}`);
    expect(pendingRes.body.data.totalComplaints).toBe(1);

    const inProgressRes = await request(app).get('/api/complaints/density?status=in_progress').set('Authorization', `Bearer ${adminToken}`);
    expect(inProgressRes.body.data.totalComplaints).toBe(1);

    const resolvedRes = await request(app).get('/api/complaints/density?status=resolved').set('Authorization', `Bearer ${adminToken}`);
    expect(resolvedRes.body.data.totalComplaints).toBe(1);
  });

  test('Filters complaints by priority (Low, Medium, High, Critical)', async () => {
    await Complaint.deleteMany({});

    const loc = [72.8777, 19.0760];
    await Complaint.create([
      { citizen: citizenId, category: 'General Waste', description: 'Low issue', imageUrl: '/u/1.jpg', location: { type: 'Point', coordinates: loc }, priority: 'Low' },
      { citizen: citizenId, category: 'General Waste', description: 'High issue', imageUrl: '/u/2.jpg', location: { type: 'Point', coordinates: loc }, priority: 'High' },
    ]);

    const lowRes = await request(app).get('/api/complaints/density?priority=Low').set('Authorization', `Bearer ${adminToken}`);
    expect(lowRes.body.data.totalComplaints).toBe(1);

    const highRes = await request(app).get('/api/complaints/density?priority=High').set('Authorization', `Bearer ${adminToken}`);
    expect(highRes.body.data.totalComplaints).toBe(1);
  });

  test('Filters complaints by timeframe (today, 7days, 30days, all)', async () => {
    await Complaint.deleteMany({});

    const loc = [72.8777, 19.0760];
    await Complaint.create({
      citizen: citizenId,
      category: 'General Waste',
      description: 'Today issue',
      imageUrl: '/u/1.jpg',
      location: { type: 'Point', coordinates: loc },
      createdAt: new Date(),
    });

    const resToday = await request(app).get('/api/complaints/density?timeframe=today').set('Authorization', `Bearer ${adminToken}`);
    expect(resToday.body.data.totalComplaints).toBe(1);

    const resAll = await request(app).get('/api/complaints/density?timeframe=all').set('Authorization', `Bearer ${adminToken}`);
    expect(resAll.body.data.totalComplaints).toBe(1);
  });

  test('Handles zero or edge case location coordinates safely', async () => {
    await Complaint.deleteMany({});

    await Complaint.create([
      { citizen: citizenId, category: 'General Waste', description: 'Zero location', imageUrl: '/u/1.jpg', location: { type: 'Point', coordinates: [0, 0] } },
      { citizen: citizenId, category: 'General Waste', description: 'Valid location', imageUrl: '/u/2.jpg', location: { type: 'Point', coordinates: [72.8777, 19.0760] } },
    ]);

    const res = await request(app)
      .get('/api/complaints/density')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.data.totalComplaints).toBe(2);
    expect(res.body.data.zones.length).toBe(1); // [0,0] skipped safely
  });
});
