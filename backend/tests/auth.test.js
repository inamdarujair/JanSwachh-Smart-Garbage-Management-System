const request = require('supertest');
const mongoose = require('mongoose');
const jwt = require('jsonwebtoken');
const createApp = require('../src/app');
const User = require('../src/models/User');

// Use test database
const TEST_MONGO_URI = process.env.TEST_MONGO_URI || 'mongodb://localhost:27017/sgms_test';
const JWT_SECRET = process.env.JWT_SECRET || 'unit_test_jwt_secret_placeholder';
const JWT_REFRESH_SECRET = process.env.JWT_REFRESH_SECRET || 'unit_test_refresh_secret_placeholder';

let app;

beforeAll(async () => {
  await mongoose.connect(TEST_MONGO_URI, { serverSelectionTimeoutMS: 5000 });
  app = createApp();
});

afterAll(async () => {
  await mongoose.connection.dropDatabase();
  await mongoose.disconnect();
});

beforeEach(async () => {
  await User.deleteMany({});
});

// ─────────────────────────────────────────────────────────────────────
// REGISTRATION
// ─────────────────────────────────────────────────────────────────────
describe('POST /api/auth/register', () => {
  test('registers a citizen with valid data', async () => {
    const res = await request(app).post('/api/auth/register').send({
      name: 'Test Citizen',
      email: 'citizen@test.com',
      password: 'Test@123',
    });

    expect(res.statusCode).toBe(201);
    expect(res.body.success).toBe(true);
    expect(res.body.user.role).toBe('citizen');
    expect(res.body.user.email).toBe('citizen@test.com');
    expect(res.body.accessToken).toBeDefined();
    expect(res.body.refreshToken).toBeDefined();
    // Password must NOT be returned
    expect(res.body.user.password).toBeUndefined();
  });

  test('forces role to citizen even if admin role is sent', async () => {
    const res = await request(app).post('/api/auth/register').send({
      name: 'Sneaky User',
      email: 'sneaky@test.com',
      password: 'Test@123',
      role: 'admin',
    });

    expect(res.statusCode).toBe(201);
    expect(res.body.user.role).toBe('citizen');
  });

  test('rejects duplicate email', async () => {
    await User.create({ name: 'Existing', email: 'dup@test.com', password: 'Test@123' });

    const res = await request(app).post('/api/auth/register').send({
      name: 'Dup User',
      email: 'dup@test.com',
      password: 'Test@123',
    });

    expect(res.statusCode).toBe(409);
    expect(res.body.success).toBe(false);
  });

  test('rejects missing fields', async () => {
    const res = await request(app).post('/api/auth/register').send({
      email: 'noname@test.com',
    });

    expect(res.statusCode).toBe(400);
    expect(res.body.success).toBe(false);
  });

  test('rejects weak password (< 6 chars)', async () => {
    const res = await request(app).post('/api/auth/register').send({
      name: 'Weak',
      email: 'weak@test.com',
      password: '123',
    });

    expect(res.statusCode).toBe(400);
    expect(res.body.success).toBe(false);
  });
});

// ─────────────────────────────────────────────────────────────────────
// LOGIN
// ─────────────────────────────────────────────────────────────────────
describe('POST /api/auth/login', () => {
  beforeEach(async () => {
    // Create one of each role
    await User.create({ name: 'Citizen', email: 'citizen@test.com', password: 'Test@123', role: 'citizen' });
    await User.create({ name: 'Worker', email: 'worker@test.com', password: 'Test@123', role: 'worker' });
    await User.create({ name: 'Admin', email: 'admin@test.com', password: 'Test@123', role: 'admin' });
  });

  test('citizen login succeeds', async () => {
    const res = await request(app).post('/api/auth/login').send({
      email: 'citizen@test.com',
      password: 'Test@123',
    });

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.user.role).toBe('citizen');
    expect(res.body.accessToken).toBeDefined();
    expect(res.body.refreshToken).toBeDefined();
  });

  test('worker login succeeds', async () => {
    const res = await request(app).post('/api/auth/login').send({
      email: 'worker@test.com',
      password: 'Test@123',
    });

    expect(res.statusCode).toBe(200);
    expect(res.body.user.role).toBe('worker');
  });

  test('admin login succeeds', async () => {
    const res = await request(app).post('/api/auth/login').send({
      email: 'admin@test.com',
      password: 'Test@123',
    });

    expect(res.statusCode).toBe(200);
    expect(res.body.user.role).toBe('admin');
  });

  test('rejects wrong password', async () => {
    const res = await request(app).post('/api/auth/login').send({
      email: 'citizen@test.com',
      password: 'WrongPassword',
    });

    expect(res.statusCode).toBe(401);
    expect(res.body.success).toBe(false);
    expect(res.body.error).toMatch(/Invalid email or password/);
  });

  test('rejects non-existent email', async () => {
    const res = await request(app).post('/api/auth/login').send({
      email: 'nouser@test.com',
      password: 'Test@123',
    });

    expect(res.statusCode).toBe(401);
    expect(res.body.success).toBe(false);
  });

  test('rejects missing fields', async () => {
    const res = await request(app).post('/api/auth/login').send({});

    expect(res.statusCode).toBe(400);
    expect(res.body.success).toBe(false);
  });

  test('rejects deactivated account', async () => {
    await User.updateOne({ email: 'citizen@test.com' }, { isActive: false });

    const res = await request(app).post('/api/auth/login').send({
      email: 'citizen@test.com',
      password: 'Test@123',
    });

    expect(res.statusCode).toBe(403);
    expect(res.body.error).toMatch(/deactivated/i);
  });
});

// ─────────────────────────────────────────────────────────────────────
// TOKEN REFRESH
// ─────────────────────────────────────────────────────────────────────
describe('POST /api/auth/refresh', () => {
  let refreshToken;

  beforeEach(async () => {
    await User.create({ name: 'Citizen', email: 'citizen@test.com', password: 'Test@123', role: 'citizen' });

    const res = await request(app).post('/api/auth/login').send({
      email: 'citizen@test.com',
      password: 'Test@123',
    });
    refreshToken = res.body.refreshToken;
  });

  test('refreshes token successfully', async () => {
    const res = await request(app).post('/api/auth/refresh').send({ refreshToken });

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.accessToken).toBeDefined();
    expect(res.body.refreshToken).toBeDefined();
  });

  test('rejects missing refresh token', async () => {
    const res = await request(app).post('/api/auth/refresh').send({});

    expect(res.statusCode).toBe(400);
  });

  test('rejects invalid refresh token', async () => {
    const res = await request(app).post('/api/auth/refresh').send({
      refreshToken: 'invalid.token.here',
    });

    expect(res.statusCode).toBe(401);
  });
});

// ─────────────────────────────────────────────────────────────────────
// PROTECTED ROUTES — GET /api/auth/me
// ─────────────────────────────────────────────────────────────────────
describe('GET /api/auth/me', () => {
  let accessToken;

  beforeEach(async () => {
    await User.create({ name: 'Citizen', email: 'citizen@test.com', password: 'Test@123', role: 'citizen' });

    const res = await request(app).post('/api/auth/login').send({
      email: 'citizen@test.com',
      password: 'Test@123',
    });
    accessToken = res.body.accessToken;
  });

  test('returns profile with valid token', async () => {
    const res = await request(app)
      .get('/api/auth/me')
      .set('Authorization', `Bearer ${accessToken}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.user.email).toBe('citizen@test.com');
    expect(res.body.user.password).toBeUndefined();
  });

  test('rejects request without token', async () => {
    const res = await request(app).get('/api/auth/me');

    expect(res.statusCode).toBe(401);
    expect(res.body.error).toMatch(/Not authenticated/);
  });

  test('rejects request with invalid token', async () => {
    const res = await request(app)
      .get('/api/auth/me')
      .set('Authorization', 'Bearer invalid.token.here');

    expect(res.statusCode).toBe(401);
  });

  test('rejects expired token', async () => {
    const expiredToken = jwt.sign(
      { id: 'someid', role: 'citizen', email: 'citizen@test.com' },
      JWT_SECRET,
      { expiresIn: '0s' }
    );

    const res = await request(app)
      .get('/api/auth/me')
      .set('Authorization', `Bearer ${expiredToken}`);

    expect(res.statusCode).toBe(401);
    expect(res.body.error).toMatch(/expired/i);
  });
});

// ─────────────────────────────────────────────────────────────────────
// ROLE-BASED AUTHORIZATION — GET /api/users (admin only)
// ─────────────────────────────────────────────────────────────────────
describe('GET /api/users (admin-only)', () => {
  let citizenToken, workerToken, adminToken;

  beforeEach(async () => {
    await User.create({ name: 'Citizen', email: 'citizen@test.com', password: 'Test@123', role: 'citizen' });
    await User.create({ name: 'Worker', email: 'worker@test.com', password: 'Test@123', role: 'worker' });
    await User.create({ name: 'Admin', email: 'admin@test.com', password: 'Test@123', role: 'admin' });

    const c = await request(app).post('/api/auth/login').send({ email: 'citizen@test.com', password: 'Test@123' });
    citizenToken = c.body.accessToken;

    const w = await request(app).post('/api/auth/login').send({ email: 'worker@test.com', password: 'Test@123' });
    workerToken = w.body.accessToken;

    const a = await request(app).post('/api/auth/login').send({ email: 'admin@test.com', password: 'Test@123' });
    adminToken = a.body.accessToken;
  });

  test('admin can list all users', async () => {
    const res = await request(app)
      .get('/api/users')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.count).toBe(3);
  });

  test('citizen cannot list all users', async () => {
    const res = await request(app)
      .get('/api/users')
      .set('Authorization', `Bearer ${citizenToken}`);

    expect(res.statusCode).toBe(403);
    expect(res.body.error).toMatch(/Access denied/);
  });

  test('worker cannot list all users', async () => {
    const res = await request(app)
      .get('/api/users')
      .set('Authorization', `Bearer ${workerToken}`);

    expect(res.statusCode).toBe(403);
  });
});

// ─────────────────────────────────────────────────────────────────────
// LOGOUT
// ─────────────────────────────────────────────────────────────────────
describe('POST /api/auth/logout', () => {
  test('returns success message', async () => {
    const res = await request(app).post('/api/auth/logout');

    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.message).toMatch(/Logged out/i);
  });

  test('regression: login -> logout -> login works', async () => {
    // 0. Create user
    await User.create({ name: 'Citizen', email: 'citizen@test.com', password: 'Test@123', role: 'citizen' });

    // 1. Initial login
    const login1 = await request(app).post('/api/auth/login').send({
      email: 'citizen@test.com',
      password: 'Test@123',
    });
    expect(login1.statusCode).toBe(200);
    expect(login1.body.accessToken).toBeDefined();

    // 2. Logout
    const logoutRes = await request(app)
      .post('/api/auth/logout')
      .set('Authorization', `Bearer ${login1.body.accessToken}`);
    expect(logoutRes.statusCode).toBe(200);

    // 3. Login again
    const login2 = await request(app).post('/api/auth/login').send({
      email: 'citizen@test.com',
      password: 'Test@123',
    });
    expect(login2.statusCode).toBe(200);
    expect(login2.body.accessToken).toBeDefined();
  });
});
