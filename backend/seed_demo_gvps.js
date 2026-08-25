const mongoose = require('mongoose');
const GVP = require('./src/models/GVP');
require('dotenv').config();

const MONGO_URI = process.env.MONGO_URI || 'mongodb://localhost:27017/sgms';

const demoGVPs = [
  {
    address: 'Colaba Market Point, Colaba',
    location: { type: 'Point', coordinates: [72.8312, 18.9067] },
    severity: 'High',
    status: 'active',
    complaintCount: 8,
    notes: 'Demo GVP - Colaba',
  },
  {
    address: 'Fort Heritage Waste Spot, Fort',
    location: { type: 'Point', coordinates: [72.8340, 18.9322] },
    severity: 'Medium',
    status: 'active',
    complaintCount: 5,
    notes: 'Demo GVP - Fort',
  },
  {
    address: 'Marine Drive Promenade Dump, Marine Drive',
    location: { type: 'Point', coordinates: [72.8238, 18.9438] },
    severity: 'Low',
    status: 'active',
    complaintCount: 3,
    notes: 'Demo GVP - Marine Drive',
  },
  {
    address: 'Dadar Flower Market Waste Zone, Dadar',
    location: { type: 'Point', coordinates: [72.8427, 19.0178] },
    severity: 'Critical',
    status: 'active',
    complaintCount: 16,
    notes: 'Demo GVP - Dadar',
  },
  {
    address: 'Sion Circle Garbage Dump, Sion',
    location: { type: 'Point', coordinates: [72.8634, 19.0400] },
    severity: 'Medium',
    status: 'active',
    complaintCount: 6,
    notes: 'Demo GVP - Sion',
  },
  {
    address: 'Bandra Reclamation Waste Corner, Bandra West',
    location: { type: 'Point', coordinates: [72.8397, 19.0596] },
    severity: 'High',
    status: 'active',
    complaintCount: 11,
    notes: 'Demo GVP - Bandra',
  },
  {
    address: 'BKC City Park Alley Dump, BKC',
    location: { type: 'Point', coordinates: [72.8679, 19.0657] },
    severity: 'Low',
    status: 'active',
    complaintCount: 4,
    notes: 'Demo GVP - BKC',
  },
  {
    address: 'Kurla West Railway Market, Kurla',
    location: { type: 'Point', coordinates: [72.8804, 19.0650] },
    severity: 'Critical',
    status: 'active',
    complaintCount: 22,
    notes: 'Demo GVP - Kurla',
  },
  {
    address: 'Andheri SV Road Overflow, Andheri West',
    location: { type: 'Point', coordinates: [72.8467, 19.1197] },
    severity: 'Critical',
    status: 'active',
    complaintCount: 19,
    notes: 'Demo GVP - Andheri',
  },
  {
    address: 'Goregaon Station East Bin, Goregaon',
    location: { type: 'Point', coordinates: [72.8488, 19.1663] },
    severity: 'High',
    status: 'active',
    complaintCount: 12,
    notes: 'Demo GVP - Goregaon',
  },
  {
    address: 'Ghatkopar East Market Yard, Ghatkopar',
    location: { type: 'Point', coordinates: [72.9082, 19.0860] },
    severity: 'Medium',
    status: 'active',
    complaintCount: 7,
    notes: 'Demo GVP - Ghatkopar',
  },
  {
    address: 'Chembur Naka Junction Spot, Chembur',
    location: { type: 'Point', coordinates: [72.8943, 19.0623] },
    severity: 'High',
    status: 'active',
    complaintCount: 9,
    notes: 'Demo GVP - Chembur',
  },
  {
    address: 'Powai Lake Promenade Litter Point, Powai',
    location: { type: 'Point', coordinates: [72.9051, 19.1176] },
    severity: 'Low',
    status: 'active',
    complaintCount: 2,
    notes: 'Demo GVP - Powai',
  },
  {
    address: 'Vikhroli East Express Highway Margin, Vikhroli',
    location: { type: 'Point', coordinates: [72.9258, 19.1111] },
    severity: 'Medium',
    status: 'active',
    complaintCount: 6,
    notes: 'Demo GVP - Vikhroli',
  },
  {
    address: 'Matunga Circle Food Stalls Dump, Matunga',
    location: { type: 'Point', coordinates: [72.8553, 19.0269] },
    severity: 'Medium',
    status: 'active',
    complaintCount: 5,
    notes: 'Demo GVP - Matunga',
  },
  {
    address: 'Lower Parel Mill Compound Waste Spot, Lower Parel',
    location: { type: 'Point', coordinates: [72.8301, 19.0003] },
    severity: 'High',
    status: 'active',
    complaintCount: 10,
    notes: 'Demo GVP - Lower Parel',
  },
  {
    address: 'Wadala Truck Terminal Corner, Wadala',
    location: { type: 'Point', coordinates: [72.8576, 19.0189] },
    severity: 'Critical',
    status: 'active',
    complaintCount: 15,
    notes: 'Demo GVP - Wadala',
  },
  {
    address: 'Malad Link Road Overflow Zone, Malad West',
    location: { type: 'Point', coordinates: [72.8492, 19.1860] },
    severity: 'High',
    status: 'active',
    complaintCount: 14,
    notes: 'Demo GVP - Malad',
  },
];

async function seed() {
  try {
    await mongoose.connect(MONGO_URI);
    console.log('Connected to MongoDB for seeding demo GVPs...');

    // Clean existing demo GVPs by notes matching 'Demo GVP'
    await GVP.deleteMany({ notes: { $regex: /^Demo GVP/ } });
    console.log('Removed old demo GVPs.');

    const created = await GVP.create(demoGVPs);
    console.log(`Successfully seeded ${created.length} demo GVPs across Mumbai!`);
    process.exit(0);
  } catch (err) {
    console.error('Error seeding demo GVPs:', err);
    process.exit(1);
  }
}

seed();
