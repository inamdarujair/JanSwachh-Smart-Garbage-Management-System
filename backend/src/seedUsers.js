/**
 * Seed script — creates initial admin and worker accounts from environment variables.
 *
 * Usage:
 *   Set SEED_ADMIN_EMAIL, SEED_ADMIN_PASSWORD, SEED_WORKER_EMAIL, SEED_WORKER_PASSWORD
 *   in backend/.env (or shell environment), then run:
 *   node src/seedUsers.js
 *
 * Security:
 *   - No hardcoded fallback passwords.
 *   - Blocked in production unless ALLOW_SEED_IN_PRODUCTION=true is explicitly set.
 *   - Passwords are hashed automatically via the User model pre-save bcrypt hook.
 */

require('dotenv').config();
const mongoose = require('mongoose');
const User = require('./models/User');

const MONGO_URI = process.env.MONGO_URI;

const validateSeedConfig = () => {
  if (process.env.NODE_ENV === 'production' && process.env.ALLOW_SEED_IN_PRODUCTION !== 'true') {
    throw new Error('Seeding is disabled in production. Set ALLOW_SEED_IN_PRODUCTION=true only for controlled initial setup.');
  }
  if (!MONGO_URI) {
    throw new Error('MONGO_URI is required in environment variables.');
  }

  const users = [];
  const adminEmail = process.env.SEED_ADMIN_EMAIL?.trim();
  const adminPassword = process.env.SEED_ADMIN_PASSWORD;
  if (adminEmail || adminPassword) {
    if (!adminEmail || !adminPassword || adminPassword.length < 8) {
      throw new Error('SEED_ADMIN_EMAIL and SEED_ADMIN_PASSWORD (min 8 chars) are both required.');
    }
    users.push({
      name: process.env.SEED_ADMIN_NAME?.trim() || 'JanSwachh Admin',
      email: adminEmail,
      password: adminPassword,
      role: 'admin',
    });
  }

  const workerEmail = process.env.SEED_WORKER_EMAIL?.trim();
  const workerPassword = process.env.SEED_WORKER_PASSWORD;
  if (workerEmail || workerPassword) {
    if (!workerEmail || !workerPassword || workerPassword.length < 8) {
      throw new Error('SEED_WORKER_EMAIL and SEED_WORKER_PASSWORD (min 8 chars) are both required.');
    }
    users.push({
      name: process.env.SEED_WORKER_NAME?.trim() || 'Field Worker',
      email: workerEmail,
      password: workerPassword,
      role: 'worker',
    });
  }

  if (users.length === 0) {
    throw new Error(
      'No seed credentials configured. Set SEED_ADMIN_EMAIL/SEED_ADMIN_PASSWORD and/or SEED_WORKER_EMAIL/SEED_WORKER_PASSWORD in backend/.env.'
    );
  }

  return users;
};

const seed = async () => {
  try {
    const seedUsers = validateSeedConfig();
    console.log('[SEED] Connecting to MongoDB...');
    await mongoose.connect(MONGO_URI, { serverSelectionTimeoutMS: 8000 });
    console.log('[SEED] Connected.');

    for (const userData of seedUsers) {
      const existing = await User.findOne({ email: userData.email.toLowerCase() });
      if (existing) {
        console.log(`[SEED] Skipped existing ${userData.role}: ${userData.email}`);
      } else {
        await User.create(userData);
        console.log(`[SEED] Created ${userData.role}: ${userData.email}`);
      }
    }

    console.log('[SEED] Completed.');
  } catch (error) {
    console.error('[SEED ERROR]', error.message);
    process.exitCode = 1;
  } finally {
    if (mongoose.connection.readyState !== 0) {
      await mongoose.disconnect();
    }
    process.exit();
  }
};

seed();
