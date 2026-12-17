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

      // Non-fatal startup probe for FastAPI AI Service
      const { getAiServiceUrl, getFromAi } = require('./config/aiClient');
      getFromAi('/health', {}, 3000)
        .then((aiHealth) => {
          console.log(
            `[AI] Connected to FastAPI AI Service (${getAiServiceUrl()}) | Gemini: ${aiHealth?.gemini_configured ? aiHealth.gemini_model : 'NOT CONFIGURED'}`
          );
        })
        .catch((err) => {
          console.warn(
            `[AI WARN] FastAPI AI Service unreachable at ${getAiServiceUrl()} (${err.code || err.message}). AI features require uvicorn running on port 8000.`
          );
        });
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

