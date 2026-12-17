const request = require('supertest');
const jwt = require('jsonwebtoken');
const mongoose = require('mongoose');
const createApp = require('../src/app');
const aiClient = require('../src/config/aiClient');
const QuizAttempt = require('../src/models/QuizAttempt');
const Verification = require('../src/models/Verification');

jest.mock('../src/config/aiClient', () => {
  const actual = jest.requireActual('../src/config/aiClient');
  return {
    ...actual,
    postToAi: jest.fn(),
    getFromAi: jest.fn(),
  };
});

describe('JANSwachh AI Routes & Integration Validation', () => {
  let app;
  let citizenToken;
  let workerToken;
  let adminToken;
  const originalSecret = process.env.JWT_SECRET;

  beforeAll(() => {
    process.env.JWT_SECRET = process.env.JWT_SECRET || 'test_jwt_secret_for_unit_suite';
    app = createApp();

    citizenToken = jwt.sign(
      { id: new mongoose.Types.ObjectId().toString(), role: 'citizen' },
      process.env.JWT_SECRET,
      { expiresIn: '1h' }
    );
    workerToken = jwt.sign(
      { id: new mongoose.Types.ObjectId().toString(), role: 'worker' },
      process.env.JWT_SECRET,
      { expiresIn: '1h' }
    );
    adminToken = jwt.sign(
      { id: new mongoose.Types.ObjectId().toString(), role: 'admin' },
      process.env.JWT_SECRET,
      { expiresIn: '1h' }
    );
  });

  afterAll(() => {
    process.env.JWT_SECRET = originalSecret;
    jest.restoreAllMocks();
  });

  beforeEach(() => {
    jest.clearAllMocks();
  });

  test('getAiServiceUrl resolves AI_SERVICE_URL, FASTAPI_URL, or 127.0.0.1:8000 (never 5001)', () => {
    const prevAi = process.env.AI_SERVICE_URL;
    const prevFast = process.env.FASTAPI_URL;
    delete process.env.AI_SERVICE_URL;
    delete process.env.FASTAPI_URL;

    expect(aiClient.getAiServiceUrl()).toBe('http://127.0.0.1:8000');

    process.env.FASTAPI_URL = 'http://localhost:8000/';
    expect(aiClient.getAiServiceUrl()).toBe('http://127.0.0.1:8000');

    process.env.AI_SERVICE_URL = 'http://127.0.0.1:8010/';
    expect(aiClient.getAiServiceUrl()).toBe('http://127.0.0.1:8010');

    if (prevAi !== undefined) process.env.AI_SERVICE_URL = prevAi;
    else delete process.env.AI_SERVICE_URL;
    if (prevFast !== undefined) process.env.FASTAPI_URL = prevFast;
    else delete process.env.FASTAPI_URL;
  });

  test('POST /api/chatbot rejects empty messages with 400', async () => {
    const res = await request(app).post('/api/chatbot').send({ message: '   ' });
    expect(res.statusCode).toBe(400);
    expect(res.body.success).toBe(false);
  });

  test('POST /api/chatbot forwards history and propagates 429 cleanly', async () => {
    aiClient.postToAi.mockResolvedValueOnce({
      success: true,
      reply: 'Please put plastic bottles in the dry recyclables bin.',
      detected_language: 'en',
      model_used: 'gemini-3.5-flash-lite',
    });

    const okRes = await request(app)
      .post('/api/chatbot')
      .send({
        message: 'Where do plastic bottles go?',
        history: [{ role: 'user', content: 'Hi' }],
      });
    expect(okRes.statusCode).toBe(200);
    expect(okRes.body.data.reply).toContain('dry recyclables');
    expect(aiClient.postToAi).toHaveBeenCalledWith(
      '/ai/chatbot',
      expect.objectContaining({
        message: 'Where do plastic bottles go?',
        history: [{ role: 'user', content: 'Hi' }],
      }),
      30000
    );

    aiClient.postToAi.mockRejectedValueOnce({
      response: { status: 429, data: { detail: 'Rate limit exceeded' } },
    });
    const rateRes = await request(app).post('/api/chatbot').send({ message: 'Hello?' });
    expect(rateRes.statusCode).toBe(429);
    expect(rateRes.body.error).toBe('Rate limit exceeded');
  });

  test('GET /api/quiz requires authentication and forwards difficulty/topic', async () => {
    const unauth = await request(app).get('/api/quiz');
    expect(unauth.statusCode).toBe(401);

    aiClient.getFromAi.mockResolvedValueOnce({
      success: true,
      difficulty: 'hard',
      topic: 'E-Waste',
      questions: [],
      model_used: 'gemini-3.5-flash-lite',
    });

    const res = await request(app)
      .get('/api/quiz?difficulty=hard&topic=E-Waste&count=5')
      .set('Authorization', `Bearer ${citizenToken}`);
    expect(res.statusCode).toBe(200);
    expect(aiClient.getFromAi).toHaveBeenCalledWith(
      '/ai/quiz',
      { difficulty: 'hard', topic: 'E-Waste', count: 5 },
      45000
    );
  });

  test('POST /api/quiz/submit calculates score and saves QuizAttempt', async () => {
    const fakeAttemptId = new mongoose.Types.ObjectId();
    const createSpy = jest.spyOn(QuizAttempt, 'create').mockResolvedValueOnce({
      _id: fakeAttemptId,
      difficulty: 'easy',
      topic: 'Recycling',
      totalQuestions: 2,
      correctAnswers: 1,
      scorePercentage: 50,
      createdAt: new Date(),
    });

    const res = await request(app)
      .post('/api/quiz/submit')
      .set('Authorization', `Bearer ${citizenToken}`)
      .send({
        difficulty: 'easy',
        topic: 'Recycling',
        questions: [
          { question: 'Q1', options: ['A', 'B', 'C', 'D'], correct_index: 1, explanation: 'Exp 1' },
          { question: 'Q2', options: ['A', 'B', 'C', 'D'], correct_index: 2, explanation: 'Exp 2' },
        ],
        answers: [1, 0],
      });

    expect(res.statusCode).toBe(201);
    expect(res.body.data.correctAnswers).toBe(1);
    expect(res.body.data.scorePercentage).toBe(50);
    expect(createSpy).toHaveBeenCalledTimes(1);
    createSpy.mockRestore();
  });

  test('POST /api/complaints/analyze rejects non-image uploads and forwards valid image buffer', async () => {
    const badFileRes = await request(app)
      .post('/api/complaints/analyze')
      .set('Authorization', `Bearer ${citizenToken}`)
      .attach('image', Buffer.from('not an image'), { filename: 'script.txt', contentType: 'text/plain' });
    expect(badFileRes.statusCode).toBe(400);

    aiClient.postToAi.mockResolvedValueOnce({
      success: true,
      waste_identified: true,
      garbage_type: 'Plastic bottles',
      category: 'Recyclables',
      severity: 'Medium',
      confidence: 0.91,
      unclear: false,
    });

    const okRes = await request(app)
      .post('/api/complaints/analyze')
      .set('Authorization', `Bearer ${citizenToken}`)
      .attach('image', Buffer.from([0xff, 0xd8, 0xff, 0xd9]), { filename: 'waste.jpg', contentType: 'image/jpeg' });

    expect(okRes.statusCode).toBe(200);
    expect(okRes.body.data.category).toBe('Recyclables');
    expect(aiClient.postToAi).toHaveBeenCalledWith(
      '/ai/analyze-garbage',
      expect.objectContaining({ image_base64: expect.any(String) }),
      45000
    );
  });

  test('PUT /api/verification/:id/manual-review enforces admin role and updates verification', async () => {
    const verId = new mongoose.Types.ObjectId().toString();
    const forbidden = await request(app)
      .put(`/api/verification/${verId}/manual-review`)
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ decision: 'approve' });
    expect(forbidden.statusCode).toBe(403);

    const mockDoc = {
      _id: verId,
      workerId: new mongoose.Types.ObjectId(),
      complaintId: null,
      gvpId: null,
      verified: false,
      status: 'needs_review',
      aiResult: 'pending',
      needsManualReview: true,
      remarks: 'Low confidence',
      save: jest.fn().mockResolvedValue(true),
    };
    const findSpy = jest.spyOn(Verification, 'findById').mockResolvedValueOnce(mockDoc);

    const ok = await request(app)
      .put(`/api/verification/${verId}/manual-review`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ decision: 'reject', note: 'Still dirty' });

    expect(ok.statusCode).toBe(200);
    expect(mockDoc.status).toBe('rejected');
    expect(mockDoc.verified).toBe(false);
    expect(mockDoc.needsManualReview).toBe(false);
    findSpy.mockRestore();
  });
});
