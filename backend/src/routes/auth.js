const express = require('express');
const router = express.Router();
const authController = require('../controllers/authController');
const { protect } = require('../middleware/auth');

// POST /api/auth/register  — Citizen self-registration
router.post('/register', authController.register);

// POST /api/auth/login  — All roles
router.post('/login', authController.login);

// POST /api/auth/refresh  — Refresh access token
router.post('/refresh', authController.refresh);

// POST /api/auth/logout  — Client-side token deletion
router.post('/logout', authController.logout);

// GET /api/auth/me  — Get current user profile (protected)
router.get('/me', protect, authController.getMe);

// PUT /api/auth/duty-status — Worker toggle ON_DUTY / OFF_DUTY
router.put('/duty-status', protect, authController.updateDutyStatus);

module.exports = router;
