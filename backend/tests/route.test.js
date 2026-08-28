/**
 * Phase 2 — Smart Route Optimization & Assignment Tests
 */

const request = require('supertest');
const mongoose = require('mongoose');
const createApp = require('../src/app');
const User = require('../src/models/User');
const GVP = require('../src/models/GVP');
const Route = require('../src/models/Route');

let app;
let adminToken, workerToken;
let adminId, workerId;
let gvp1Id, gvp2Id, gvp3Id;

beforeAll(async () => {
  const testMongoUri = process.env.MONGO_URI || 'mongodb://localhost:27017/sgms_test_routes';
  await mongoose.connect(testMongoUri, { serverSelectionTimeoutMS: 5000 });
  app = createApp();

  await User.deleteMany({});
  await GVP.deleteMany({});
  await Route.deleteMany({});

  const admin = await User.create({
    name: 'Route Admin',
    email: 'routeadmin@test.com',
    password: 'Password123!',
    role: 'admin',
  });
  adminId = admin._id.toString();

  const worker = await User.create({
    name: 'Route Worker',
    email: 'routeworker@test.com',
    password: 'Password123!',
    role: 'worker',
    isOnDuty: true,
  });
  workerId = worker._id.toString();

  // Login tokens
  const adminLogin = await request(app).post('/api/auth/login').send({
    email: 'routeadmin@test.com',
    password: 'Password123!',
  });
  adminToken = adminLogin.body.accessToken;

  const workerLogin = await request(app).post('/api/auth/login').send({
    email: 'routeworker@test.com',
    password: 'Password123!',
  });
  workerToken = workerLogin.body.accessToken;

  // Create 3 Thane GVP test records
  const gvp1 = await GVP.create({
    address: 'Near Mari Aai Mandir, Kolshet, Thane',
    location: { type: 'Point', coordinates: [72.99218, 19.23790] },
    severity: 'Medium',
    status: 'active',
  });
  gvp1Id = gvp1._id.toString();

  const gvp2 = await GVP.create({
    address: 'Highland Garden Road, Dhokali, Thane',
    location: { type: 'Point', coordinates: [72.9849, 19.2243] },
    severity: 'High',
    status: 'active',
  });
  gvp2Id = gvp2._id.toString();

  const gvp3 = await GVP.create({
    address: 'Tembi Naka Market, Thane West',
    location: { type: 'Point', coordinates: [72.9780, 19.1980] },
    severity: 'Critical',
    status: 'active',
  });
  gvp3Id = gvp3._id.toString();
});

afterAll(async () => {
  await User.deleteMany({});
  await GVP.deleteMany({});
  await Route.deleteMany({});
  await mongoose.connection.close();
});

describe('Phase 2 — Route Optimization & Assignment Endpoints', () => {
  let createdRouteId;

  it('1. POST /api/routes/optimize - Should compute TSP+2-opt optimization without persisting', async () => {
    const res = await request(app)
      .post('/api/routes/optimize')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        workerId,
        gvpIds: [gvp1Id, gvp2Id, gvp3Id],
        startLocation: [72.9800, 19.2080],
      });

    expect(res.statusCode).toEqual(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.totalStops).toBe(3);
    expect(res.body.data.totalDistance).toBeGreaterThan(0);
    expect(res.body.data.estimatedDuration).toBeGreaterThan(0);
    expect(res.body.data.orderedGvps.length).toBe(3);
  });

  it('2. POST /api/routes - Should create and assign a new persistent route', async () => {
    const res = await request(app)
      .post('/api/routes')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        workerId,
        gvpIds: [gvp1Id, gvp2Id, gvp3Id],
        notes: 'Test Thane Route Assignment',
      });

    expect(res.statusCode).toEqual(201);
    expect(res.body.success).toBe(true);
    expect(res.body.data.routeId).toBeDefined();
    expect(res.body.data.worker._id).toBe(workerId);
    expect(res.body.data.gvpStops.length).toBe(3);
    expect(res.body.data.status).toBe('ASSIGNED');

    createdRouteId = (res.body.data._id || res.body.data.id).toString();
  });

  it('3. GET /api/routes - Should list all created routes for admin', async () => {
    const res = await request(app)
      .get('/api/routes')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(res.statusCode).toEqual(200);
    expect(res.body.success).toBe(true);
    expect(res.body.count).toBeGreaterThanOrEqual(1);
  });

  it('4. GET /api/routes/worker/active - Should fetch active route for worker', async () => {
    const res = await request(app)
      .get('/api/routes/worker/active')
      .set('Authorization', `Bearer ${workerToken}`);

    expect(res.statusCode).toEqual(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data).toBeDefined();
    expect(res.body.data._id).toBe(createdRouteId);
  });

  it('5. POST /api/routes/:id/start - Should start active route', async () => {
    const res = await request(app)
      .post(`/api/routes/${createdRouteId}/start`)
      .set('Authorization', `Bearer ${workerToken}`);

    expect(res.statusCode).toEqual(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.status).toBe('IN_PROGRESS');
    expect(res.body.data.gvpStops[0].status).toBe('IN_PROGRESS');
  });

  it('6. POST /api/routes/:id/stops/:gvpId/status - Should update stop status to COMPLETED', async () => {
    const res = await request(app)
      .post(`/api/routes/${createdRouteId}/stops/${gvp1Id}/status`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ status: 'COMPLETED', notes: 'Spot cleaned successfully' });

    expect(res.statusCode).toEqual(200);
    expect(res.body.success).toBe(true);
  });
});
