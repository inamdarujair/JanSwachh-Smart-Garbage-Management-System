const mongoose = require('mongoose');
const dns = require('dns');

// Fallback DNS servers for SRV resolution on Windows environments
try {
  dns.setDefaultResultOrder('ipv4first');
  dns.setServers(['8.8.8.8', '8.8.4.4', '1.1.1.1', '1.0.0.1']);
} catch (e) {
  // Ignore if custom DNS cannot be set
}

const connectDB = async () => {
  const uri = process.env.MONGO_URI;
  console.log(`MongoDB URI loaded: ${uri ? 'YES' : 'NO'}`);

  if (!uri) {
    throw new Error('MONGO_URI is missing from environment variables');
  }

  console.log('Connecting to MongoDB Atlas...');

  try {
    const conn = await mongoose.connect(uri, {
      serverSelectionTimeoutMS: 10000,
      connectTimeoutMS: 10000,
    });

    console.log(`MongoDB Connected: ${conn.connection.host}`);
    return conn;
  } catch (error) {
    console.error(`[DB ERROR] MongoDB connection error: ${error.message}`);
    throw error;
  }
};

module.exports = connectDB;

