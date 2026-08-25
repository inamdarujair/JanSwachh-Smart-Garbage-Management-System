const request = require('supertest');
const createApp = require('../src/app');

describe('Health Check', () => {
  let app;

  beforeAll(() => {
    app = createApp();
  });

  test('GET /health returns 200 with ok status', async () => {
    const res = await request(app).get('/health');
    expect(res.statusCode).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.status).toBe('ok');
    expect(res.body.service).toBe('sgms-node-backend');
  });

  test('GET /health includes mongodb field', async () => {
    const res = await request(app).get('/health');
    expect(res.body).toHaveProperty('mongodb');
  });

  test('Unknown route returns 404', async () => {
    const res = await request(app).get('/api/nonexistent');
    expect(res.statusCode).toBe(404);
  });

});
