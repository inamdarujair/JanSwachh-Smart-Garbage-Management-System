const requiredEnvVars = ['PORT', 'MONGO_URI', 'JWT_SECRET'];

const validateEnv = () => {
  const missing = requiredEnvVars.filter((key) => !process.env[key]);
  if (missing.length > 0) {
    throw new Error(`Missing required environment variables: ${missing.join(', ')}`);
  }
};

module.exports = {
  PORT: process.env.PORT || 5000,
  HOST: process.env.HOST || '0.0.0.0',
  MONGO_URI: process.env.MONGO_URI || 'mongodb://localhost:27017/sgms',
  JWT_SECRET: process.env.JWT_SECRET,
  JWT_REFRESH_SECRET: process.env.JWT_REFRESH_SECRET,
  JWT_EXPIRES_IN: process.env.JWT_EXPIRES_IN || '15m',
  JWT_REFRESH_EXPIRES_IN: process.env.JWT_REFRESH_EXPIRES_IN || '7d',
  FASTAPI_URL: process.env.FASTAPI_URL || 'http://localhost:8000',
  NODE_ENV: process.env.NODE_ENV || 'development',
  // GVP Detection Config (Phase 4)
  GVP_DETECTION_THRESHOLD: parseInt(process.env.GVP_DETECTION_THRESHOLD || '5', 10),
  GVP_DETECTION_RADIUS_METERS: parseInt(process.env.GVP_DETECTION_RADIUS_METERS || '200', 10),
  GVP_DETECTION_TIME_DAYS: parseInt(process.env.GVP_DETECTION_TIME_DAYS || '30', 10),
  validateEnv,
};
