const request = require('supertest');
const mongoose = require('mongoose');
const jwt = require('jsonwebtoken');
const createApp = require('../src/app');
const User = require('../src/models/User');
const Complaint = require('../src/models/Complaint');

describe('Complaint Edit & Delete API', () => {
  let app;
  let citizen1, citizen2, worker;
  let token1, token2;
  let submittedComplaint, assignedComplaint, inProgressComplaint, cleaningComplaint, resolvedComplaint;

  beforeAll(async () => {
    app = createApp();
    const mongoUri = process.env.TEST_MONGO_URI || 'mongodb://localhost:27017/sgms_test';
    if (mongoose.connection.readyState === 0) {
      await mongoose.connect(mongoUri);
    }
  });

  afterAll(async () => {
    await mongoose.connection.close();
  });

  beforeEach(async () => {
    await User.deleteMany({});
    await Complaint.deleteMany({});

    citizen1 = await User.create({
      name: 'Citizen One',
      email: 'citizen1@example.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'citizen',
    });

    citizen2 = await User.create({
      name: 'Citizen Two',
      email: 'citizen2@example.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'citizen',
    });

    worker = await User.create({
      name: 'Worker One',
      email: 'worker1@example.com',
      password: 'REDACTED_TEST_PASSWORD',
      role: 'worker',
    });

    token1 = jwt.sign({ id: citizen1._id, role: 'citizen' }, process.env.JWT_SECRET || 'secret', {
      expiresIn: '1d',
    });

    token2 = jwt.sign({ id: citizen2._id, role: 'citizen' }, process.env.JWT_SECRET || 'secret', {
      expiresIn: '1d',
    });

    submittedComplaint = await Complaint.create({
      citizen: citizen1._id,
      category: 'General Waste',
      description: 'Accumulated garbage near park gate',
      address: 'Park Street 10',
      location: { type: 'Point', coordinates: [72.85, 19.05] },
      imageUrl: '/uploads/sample_garbage.jpg',
      status: 'Submitted',
    });

    assignedComplaint = await Complaint.create({
      citizen: citizen1._id,
      assignedWorker: worker._id,
      category: 'Hazardous',
      description: 'Chemical waste bin overflowing',
      address: 'Industrial Area Lane 2',
      location: { type: 'Point', coordinates: [72.88, 19.08] },
      imageUrl: '/uploads/hazardous_sample.jpg',
      status: 'Assigned',
    });

    inProgressComplaint = await Complaint.create({
      citizen: citizen1._id,
      assignedWorker: worker._id,
      category: 'Organic',
      description: 'Wet waste pile',
      address: 'Market Yard Road',
      location: { type: 'Point', coordinates: [72.89, 19.09] },
      imageUrl: '/uploads/organic_sample.jpg',
      status: 'In Progress',
    });

    cleaningComplaint = await Complaint.create({
      citizen: citizen1._id,
      assignedWorker: worker._id,
      category: 'Recyclables',
      description: 'Cardboard stack',
      address: 'Station Road',
      location: { type: 'Point', coordinates: [72.90, 19.10] },
      imageUrl: '/uploads/recyclable_sample.jpg',
      status: 'Cleaning',
    });

    resolvedComplaint = await Complaint.create({
      citizen: citizen1._id,
      assignedWorker: worker._id,
      category: 'General Waste',
      description: 'Cleaned area complaint',
      address: 'Main Square',
      location: { type: 'Point', coordinates: [72.91, 19.11] },
      imageUrl: '/uploads/resolved_sample.jpg',
      status: 'Resolved',
    });
  });

  describe('PUT /api/complaints/:id (Edit Complaint)', () => {
    test('Citizen can update category, description, and location when status is Submitted, Assigned, In Progress, or Cleaning', async () => {
      // Test Submitted
      const res1 = await request(app)
        .put(`/api/complaints/${submittedComplaint._id}`)
        .set('Authorization', `Bearer ${token1}`)
        .send({
          category: 'Recyclables',
          description: 'Updated Submitted description',
          address: 'Uran, Maharashtra, India',
          latitude: 18.88,
          longitude: 72.95,
        });

      expect(res1.statusCode).toBe(200);
      expect(res1.body.success).toBe(true);
      expect(res1.body.data.category).toBe('Recyclables');
      expect(res1.body.data.description).toBe('Updated Submitted description');
      expect(res1.body.data.imageUrl).toBe('/uploads/sample_garbage.jpg');

      // Test Assigned
      const res2 = await request(app)
        .put(`/api/complaints/${assignedComplaint._id}`)
        .set('Authorization', `Bearer ${token1}`)
        .send({ description: 'Updated Assigned description' });

      expect(res2.statusCode).toBe(200);
      expect(res2.body.data.description).toBe('Updated Assigned description');

      // Test In Progress
      const res3 = await request(app)
        .put(`/api/complaints/${inProgressComplaint._id}`)
        .set('Authorization', `Bearer ${token1}`)
        .send({ description: 'Updated In Progress description' });

      expect(res3.statusCode).toBe(200);
      expect(res3.body.data.description).toBe('Updated In Progress description');

      // Test Cleaning
      const res4 = await request(app)
        .put(`/api/complaints/${cleaningComplaint._id}`)
        .set('Authorization', `Bearer ${token1}`)
        .send({ description: 'Updated Cleaning description' });

      expect(res4.statusCode).toBe(200);
      expect(res4.body.data.description).toBe('Updated Cleaning description');
    });

    test('Rejects editing if complaint status is Resolved', async () => {
      const res = await request(app)
        .put(`/api/complaints/${resolvedComplaint._id}`)
        .set('Authorization', `Bearer ${token1}`)
        .send({
          description: 'Attempting to change resolved complaint description',
        });

      expect(res.statusCode).toBe(400);
      expect(res.body.success).toBe(false);
      expect(res.body.error).toContain('resolved');
    });

    test('Rejects editing if user is not the complaint owner', async () => {
      const res = await request(app)
        .put(`/api/complaints/${submittedComplaint._id}`)
        .set('Authorization', `Bearer ${token2}`)
        .send({
          description: 'Citizen two trying to edit Citizen one complaint',
        });

      expect(res.statusCode).toBe(403);
      expect(res.body.success).toBe(false);
      expect(res.body.error).toContain('Not authorized');
    });
  });

  describe('DELETE /api/complaints/:id (Delete Complaint)', () => {
    test('Citizen can delete their own complaint when status is Submitted, Assigned, In Progress, or Cleaning', async () => {
      // Delete Assigned complaint
      const res = await request(app)
        .delete(`/api/complaints/${assignedComplaint._id}`)
        .set('Authorization', `Bearer ${token1}`);

      expect(res.statusCode).toBe(200);
      expect(res.body.success).toBe(true);

      const found = await Complaint.findById(assignedComplaint._id);
      expect(found).toBeNull();
    });

    test('Rejects deletion if complaint status is Resolved', async () => {
      const res = await request(app)
        .delete(`/api/complaints/${resolvedComplaint._id}`)
        .set('Authorization', `Bearer ${token1}`);

      expect(res.statusCode).toBe(400);
      expect(res.body.success).toBe(false);
      expect(res.body.error).toContain('resolved');

      const found = await Complaint.findById(resolvedComplaint._id);
      expect(found).not.toBeNull();
    });

    test('Rejects deletion if user is not the complaint owner', async () => {
      const res = await request(app)
        .delete(`/api/complaints/${submittedComplaint._id}`)
        .set('Authorization', `Bearer ${token2}`);

      expect(res.statusCode).toBe(403);
      expect(res.body.success).toBe(false);
      expect(res.body.error).toContain('Not authorized');
    });
  });
});
