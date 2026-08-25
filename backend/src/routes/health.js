const express = require('express');
const router = express.Router();
const mongoose = require('mongoose');

/**
 * GET /health
 * Returns service status, MongoDB connection state, and uptime.
 */
router.get('/', (req, res) => {
  const mongoState = mongoose.connection.readyState;
  const mongoStatus = {
    0: 'disconnected',
    1: 'connected',
    2: 'connecting',
    3: 'disconnecting',
  }[mongoState] || 'unknown';

  res.status(200).json({
    success: true,
    status: 'ok',
    service: 'sgms-node-backend',
    version: '1.0.0',
    timestamp: new Date().toISOString(),
    uptime: Math.floor(process.uptime()),
    mongodb: mongoStatus,
    environment: process.env.NODE_ENV || 'development',
  });
});

module.exports = router;
