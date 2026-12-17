/**
 * Development helper script — seeds multiple worker accounts and assigns sample GVPs.
 *
 * Security:
 *   - Disabled in NODE_ENV=production.
 *   - Reads initial password from SEED_WORKER_PASSWORD (min 8 chars); never hardcodes passwords.
 *   - Does not overwrite existing users' passwords.
 */
require('dotenv').config();
const mongoose = require('mongoose');
const User = require('./src/models/User');
const GVP = require('./src/models/GVP');
const Complaint = require('./src/models/Complaint');
const connectDB = require('./src/config/db');

const workerTemplates = [
  { name: 'Worker One', email: 'worker1@example.local', experience: 5 },
  { name: 'Worker Two', email: 'worker2@example.local', experience: 3 },
  { name: 'Worker Three', email: 'worker3@example.local', experience: 4 },
  { name: 'Worker Four', email: 'worker4@example.local', experience: 2 },
  { name: 'Worker Five', email: 'worker5@example.local', experience: 3 },
];

async function seedMultiWorkers() {
  try {
    if (process.env.NODE_ENV === 'production') {
      throw new Error('seed_multi_workers.js is disabled when NODE_ENV=production.');
    }

    const workerPassword = process.env.SEED_WORKER_PASSWORD;
    if (!workerPassword || workerPassword.length < 8) {
      throw new Error('Set SEED_WORKER_PASSWORD (min 8 characters) in backend/.env before running this script.');
    }

    await connectDB();
    console.log('[SEED] Connected to MongoDB for multi-worker development seeding...');

    const createdWorkers = [];
    for (const template of workerTemplates) {
      let worker = await User.findOne({ email: template.email });
      if (!worker) {
        worker = await User.create({
          name: template.name,
          email: template.email,
          password: workerPassword,
          role: 'worker',
          experience: template.experience,
        });
        console.log(`[SEED] Created worker: ${worker.name} (${worker.email})`);
      } else {
        worker.role = 'worker';
        worker.experience = template.experience;
        worker.isActive = true;
        await worker.save();
        console.log(`[SEED] Preserved existing worker: ${worker.name} (${worker.email})`);
      }
      createdWorkers.push(worker);
    }

    const gvps = await GVP.find({ status: 'active' }).sort({ createdAt: 1 });
    console.log(`[SEED] Found ${gvps.length} active GVPs for sample worker assignment.`);

    if (gvps.length >= 18) {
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
        console.log(`[SEED] Assigned ${count} GVPs to ${createdWorkers[i].name}`);
      }
    }

    const citizen = await User.findOne({ role: 'citizen' });
    if (citizen && createdWorkers.length >= 3) {
      const existingW2 = await Complaint.find({ assignedWorker: createdWorkers[1]._id });
      if (existingW2.length === 0) {
        await Complaint.create({
          citizen: citizen._id,
          category: 'General Waste',
          description: 'Sample overflowing waste bin near Market Road',
          location: { type: 'Point', coordinates: [72.9796, 19.2122] },
          imageUrl: 'https://images.unsplash.com/photo-1530587191325-3db32d826c18?w=800',
          status: 'Assigned',
          assignedWorker: createdWorkers[1]._id,
        });
      }
    }

    console.log('[SEED] Multi-worker seeding completed successfully.');
    process.exit(0);
  } catch (err) {
    console.error('[SEED ERROR]', err.message);
    process.exit(1);
  } finally {
    if (mongoose.connection.readyState !== 0) {
      await mongoose.disconnect();
    }
  }
}

seedMultiWorkers();
