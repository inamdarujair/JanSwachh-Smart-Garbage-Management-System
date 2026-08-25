const mongoose = require('mongoose');
const User = require('./src/models/User');
const Complaint = require('./src/models/Complaint');
const GVP = require('./src/models/GVP');
require('dotenv').config();

const MONGO_URI = process.env.MONGO_URI || 'mongodb://localhost:27017/sgms';

async function run() {
  await mongoose.connect(MONGO_URI);
  console.log('Connected to DB');

  const citizen = await User.findOne({ role: 'citizen' }) || await User.create({
    name: 'Test Citizen', email: 'citizen@test.com', password: 'password', role: 'citizen'
  });
  const admin = await User.findOne({ role: 'admin' });

  // 1. Create 2 complaints at the same location (e.g. Gateway of India, Mumbai)
  const loc = { type: 'Point', coordinates: [72.8347, 18.9220] };
  console.log('Creating complaints...');
  await Complaint.create([
    { citizen: citizen._id, category: 'General Waste', description: 'Trash here', location: loc, imageUrl: 'test.jpg' },
    { citizen: citizen._id, category: 'Other', description: 'More trash', location: loc, imageUrl: 'test.jpg' }
  ]);

  // 2. Detect GVPs
  console.log('Detecting GVPs...');
  const gvpController = require('./src/controllers/gvpController');
  const reqDetect = { user: { id: admin._id, role: 'admin' } };
  const resDetect = { status: () => ({ json: (data) => console.log('Detect Result:', data.message) }) };
  await gvpController.detectGVPs(reqDetect, resDetect, (err) => console.error(err));

  // 3. Accept GVP
  console.log('Accepting GVP...');
  const recommendedGvp = await GVP.findOne({ status: 'recommended' });
  if (recommendedGvp) {
    const reqAccept = { user: { id: admin._id, role: 'admin' }, params: { id: recommendedGvp._id }, body: { notes: 'Auto accepted' } };
    const resAccept = { status: () => ({ json: (data) => console.log('Accept Result:', data.message) }) };
    await gvpController.acceptGVP(reqAccept, resAccept, (err) => console.error(err));
  } else {
    console.log('No recommended GVP found!');
  }

  console.log('Done!');
  process.exit(0);
}

run().catch(console.error);
