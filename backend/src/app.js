require('dotenv').config();
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const path = require('path');
const routes = require('./routes/index');
const errorHandler = require('./middleware/errorHandler');

const createApp = () => {
  const app = express();

  // Security middleware
  app.use(helmet());
  app.use(cors({
    origin: process.env.NODE_ENV === 'production'
      ? process.env.ALLOWED_ORIGINS?.split(',') || []
      : '*',
    credentials: true,
  }));

  // Request parsing
  app.use(express.json({ limit: '10mb' }));
  app.use(express.urlencoded({ extended: true, limit: '10mb' }));

  // Logging
  if (process.env.NODE_ENV !== 'test') {
    app.use(morgan('dev'));
  }

  // Static files for local uploads fallback
  app.use('/uploads', express.static(path.join(__dirname, '../uploads')));
  app.use('/storage/cctv_snapshots', express.static(path.join(__dirname, '../storage/cctv_snapshots')));

  // Routes
  app.use('/', routes);

  // Global error handler (must be last)
  app.use(errorHandler);

  return app;
};

module.exports = createApp;


