require('dotenv').config();
const createApp = require('./app');
const connectDB = require('./config/db');
const { PORT, HOST } = require('./config/env');

const startServer = async () => {
  try {
    // Connect to MongoDB Atlas (fatal if connection fails)
    await connectDB();

    // Initialize durable CCTV background processing worker
    const CctvJobService = require('./services/cctvJobService');
    CctvJobService.startWorker();

    const app = createApp();

    const server = app.listen(PORT, HOST, () => {
      console.log(`\n[SERVER] SGMS Node Backend running on port ${PORT}`);
      console.log(`   Environment : ${process.env.NODE_ENV || 'development'}`);
      console.log(`   Health check: http://localhost:${PORT}/health\n`);
    });

    // Graceful shutdown
    const shutdown = async (signal) => {
      console.log(`\n[WARN] ${signal} received. Shutting down gracefully...`);
      CctvJobService.stopWorker();
      server.close(() => {
        console.log('[SERVER] HTTP server closed.');
        process.exit(0);
      });
    };

    process.on('SIGTERM', () => shutdown('SIGTERM'));
    process.on('SIGINT', () => shutdown('SIGINT'));
  } catch (error) {
    console.error(`[FATAL] Server startup failed due to database connection error: ${error.message}`);
    process.exit(1);
  }
};

startServer();

