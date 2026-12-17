/**
 * Development helper script — generates sample complaints and triggers GVP detection.
 * Disabled in NODE_ENV=production. Requires existing citizen and admin accounts in MongoDB.
 */
require('dotenv').config();
const mongoose = require('mongoose');
const User = require('./src/models/User');
const Complaint = require('./src/models/Complaint');
const GVP = require('./src/models/GVP');

const MONGO_URI = process.env.MONGO_URI;

async function run() {
  if (process.env.NODE_ENV === 'production') {
    throw new Error('generate_gvp.js cannot run in NODE_ENV=production.');
  }
  if (!MONGO_URI) {
    throw new Error('MONGO_URI is required.');
  }

  await mongoose.connect(MONGO_URI, { serverSelectionTimeoutMS: 8000 });
  console.log('[GVP GEN] Connected to DB');

  const citizen = await User.findOne({ role: 'citizen' });
  const admin = await User.findOne({ role: 'admin' });
  if (!citizen || !admin) {
    throw new Error('Existing citizen and admin accounts are required. Run seedUsers.js or register a citizen first.');
  }

  const loc = { type: 'Point', coordinates: [72.9796, 19.2122] };
  console.log('[GVP GEN] Creating sample complaints...');
  await Complaint.create([
    { citizen: citizen._id, category: 'General Waste', description: 'Sample waste spot A', location: loc, imageUrl: '/uploads/sample.jpg' },
    { citizen: citizen._id, category: 'Other', description: 'Sample waste spot B', location: loc, imageUrl: '/uploads/sample.jpg' },
  ]);

  const gvpController = require('./src/controllers/gvpController');
  const reqDetect = { user: { id: admin._id, role: 'admin' } };
  const resDetect = { status: () => ({ json: (data) => console.log('[GVP GEN] Detect Result:', data.message) }) };
  await gvpController.detectGVPs(reqDetect, resDetect, (err) => console.error(err));

  const recommendedGvp = await GVP.findOne({ status: 'recommended' });
  if (recommendedGvp) {
    const reqAccept = { user: { id: admin._id, role: 'admin' }, params: { id: recommendedGvp._id }, body: { notes: 'Auto accepted sample' } };
    const resAccept = { status: () => ({ json: (data) => console.log('[GVP GEN] Accept Result:', data.message) }) };
    await gvpController.acceptGVP(reqAccept, resAccept, (err) => console.error(err));
  }

  await mongoose.disconnect();
  console.log('[GVP GEN] Done.');
  process.exit(0);
}

run().catch((err) => {
  console.error('[GVP GEN ERROR]', err.message);
  process.exit(1);
});
