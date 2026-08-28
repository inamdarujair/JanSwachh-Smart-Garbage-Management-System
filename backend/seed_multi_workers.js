const mongoose = require('mongoose');
const User = require('./src/models/User');
const GVP = require('./src/models/GVP');
const Complaint = require('./src/models/Complaint');
require('dotenv').config();

const MONGO_URI = process.env.MONGO_URI || 'mongodb://localhost:27017/sgms';

const workersData = [
  { name: 'Default Worker', email: 'worker@sgms.com', password: 'REDACTED_DEMO_PASSWORD', role: 'worker', experience: 5 },
  { name: 'Rahul Sharma', email: 'rahul.worker@sgms.com', password: 'REDACTED_DEMO_PASSWORD', role: 'worker', experience: 3 },
  { name: 'Aamir Khan', email: 'aamir.worker@sgms.com', password: 'REDACTED_DEMO_PASSWORD', role: 'worker', experience: 4 },
  { name: 'Priya Patil', email: 'priya.worker@sgms.com', password: 'REDACTED_DEMO_PASSWORD', role: 'worker', experience: 2 },
  { name: 'Sneha Joshi', email: 'sneha.worker@sgms.com', password: 'REDACTED_DEMO_PASSWORD', role: 'worker', experience: 3 },
];

const connectDB = require('./src/config/db');

async function seedMultiWorkers() {
  try {
    await connectDB();
    console.log('Connected to MongoDB for Multi-Worker seeding...');

    // 1. Seed or find workers
    const createdWorkers = [];
    for (const wData of workersData) {
      let worker = await User.findOne({ email: wData.email });
      if (!worker) {
        worker = await User.create(wData);
        console.log(`Created worker: ${worker.name} (${worker.email})`);
      } else {
        // Ensure password, experience, and role are set correctly if existing
        worker.password = wData.password;
        worker.role = 'worker';
        worker.experience = wData.experience;
        worker.isActive = true;
        await worker.save();
        console.log(`Updated worker: ${worker.name} (${worker.email})`);
      }
      createdWorkers.push(worker);
    }

    // 2. Fetch active GVPs and distribute them among workers
    const gvps = await GVP.find({ status: 'active' }).sort({ createdAt: 1 });
    console.log(`Found ${gvps.length} active Thane GVPs for sample worker assignment.`);

    if (gvps.length >= 18) {
      // Distribution: 4, 4, 3, 4, 3
      const distribution = [4, 4, 3, 4, 3];
      let currentGvpIdx = 0;

      for (let i = 0; i < createdWorkers.length; i++) {
        const count = distribution[i];
        const workerId = createdWorkers[i]._id;
        for (let j = 0; j < count; j++) {
          if (currentGvpIdx < gvps.length) {
            gvps[currentGvpIdx].assignedWorker = workerId;
            await gvps[currentGvpIdx].save();
            currentGvpIdx++;
          }
        }
        console.log(`Assigned ${count} GVPs to ${createdWorkers[i].name}`);
      }
    }

    // 3. Ensure a citizen exists and seed initial complaints assigned to workers for task testing
    let citizen = await User.findOne({ role: 'citizen' });
    if (!citizen) {
      citizen = await User.create({
        name: 'Test Citizen',
        email: 'citizen@test.com',
        password: 'REDACTED_TEST_PASSWORD',
        role: 'citizen',
      });
    }

    // Create sample complaints for Rahul and Aamir if not already existing
    const existingRahulComplaints = await Complaint.find({ assignedWorker: createdWorkers[1]._id });
    if (existingRahulComplaints.length === 0) {
      await Complaint.create({
        citizen: citizen._id,
        category: 'General Waste',
        description: 'Garbage overflowing near Bandra Reclamation Market',
        location: { type: 'Point', coordinates: [72.8397, 19.0596] },
        imageUrl: 'https://images.unsplash.com/photo-1530587191325-3db32d826c18?w=800',
        status: 'Assigned',
        assignedWorker: createdWorkers[1]._id,
      });
      console.log('Created sample complaint for Rahul Sharma');
    }

    const existingAamirComplaints = await Complaint.find({ assignedWorker: createdWorkers[2]._id });
    if (existingAamirComplaints.length === 0) {
      await Complaint.create({
        citizen: citizen._id,
        category: 'General Waste',
        description: 'Trash accumulated behind Kurla Railway Station',
        location: { type: 'Point', coordinates: [72.8804, 19.0650] },
        imageUrl: 'https://images.unsplash.com/photo-1605600659908-0ef719419d41?w=800',
        status: 'Assigned',
        assignedWorker: createdWorkers[2]._id,
      });
      console.log('Created sample complaint for Aamir Khan');
    }

    console.log('Multi-Worker seeding completed successfully!');
    process.exit(0);
  } catch (err) {
    console.error('Error seeding multi-workers:', err);
    process.exit(1);
  }
}

seedMultiWorkers();
