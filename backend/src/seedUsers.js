/**
 * Seed script — creates default admin and worker accounts.
 *
 * Usage:  node src/seedUsers.js
 *
 * Credentials are read from environment variables for security.
 * Falls back to development defaults if not set.
 *
 * Environment variables:
 *   SEED_ADMIN_EMAIL    (default: admin@sgms.com)
 *   SEED_ADMIN_PASSWORD (default: REDACTED_DEMO_PASSWORD)
 *   SEED_ADMIN_NAME     (default: SGMS Admin)
 *   SEED_WORKER_EMAIL   (default: worker@sgms.com)
 *   SEED_WORKER_PASSWORD(default: REDACTED_DEMO_PASSWORD)
 *   SEED_WORKER_NAME    (default: Default Worker)
 */

require('dotenv').config();
const mongoose = require('mongoose');
const User = require('./models/User');

const MONGO_URI = process.env.MONGO_URI || 'mongodb://localhost:27017/sgms';

const seedUsers = [
  {
    name: process.env.SEED_ADMIN_NAME || 'SGMS Admin',
    email: process.env.SEED_ADMIN_EMAIL || 'admin@sgms.com',
    password: process.env.SEED_ADMIN_PASSWORD || 'REDACTED_DEMO_PASSWORD',
    role: 'admin',
  },
  {
    name: process.env.SEED_WORKER_NAME || 'Default Worker',
    email: process.env.SEED_WORKER_EMAIL || 'worker@sgms.com',
    password: process.env.SEED_WORKER_PASSWORD || 'REDACTED_DEMO_PASSWORD',
    role: 'worker',
  },
];

const seed = async () => {
  try {
    console.log('[SEED] Connecting to MongoDB...');
    await mongoose.connect(MONGO_URI, { serverSelectionTimeoutMS: 5000 });
    console.log('[SEED] Connected.\n');

    for (const userData of seedUsers) {
      const existing = await User.findOne({ email: userData.email });
      if (existing) {
        console.log(`[SEED] ⏭  ${userData.role.toUpperCase()} already exists: ${userData.email}`);
      } else {
        await User.create(userData);
        console.log(`[SEED] ✅ ${userData.role.toUpperCase()} created: ${userData.email}`);
      }
    }

    console.log('\n[SEED] Done.');
  } catch (error) {
    console.error('[SEED ERROR]', error.message);
  } finally {
    await mongoose.disconnect();
    process.exit(0);
  }
};

seed();
