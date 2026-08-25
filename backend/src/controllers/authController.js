const mongoose = require('mongoose');
const jwt = require('jsonwebtoken');
const User = require('../models/User');
const {
  JWT_SECRET,
  JWT_REFRESH_SECRET,
  JWT_EXPIRES_IN,
  JWT_REFRESH_EXPIRES_IN,
} = require('../config/env');

// ─── Helper: generate token pair ───────────────────────────────────
const generateTokens = (user) => {
  const payload = { id: user._id, role: user.role, email: user.email };

  const accessToken = jwt.sign(payload, JWT_SECRET, {
    expiresIn: JWT_EXPIRES_IN,
  });

  const refreshToken = jwt.sign(payload, JWT_REFRESH_SECRET, {
    expiresIn: JWT_REFRESH_EXPIRES_IN,
  });

  return { accessToken, refreshToken };
};

// ─── Helper: sanitise user for response ────────────────────────────
const sanitiseUser = (user) => ({
  id: user._id,
  name: user.name,
  email: user.email,
  role: user.role,
  phone: user.phone || null,
  isActive: user.isActive,
  dutyStatus: user.dutyStatus || 'ON_DUTY',
  createdAt: user.createdAt,
});

// ═══════════════════════════════════════════════════════════════════
// POST /api/auth/register — Citizen self-registration only
// ═══════════════════════════════════════════════════════════════════
exports.register = async (req, res, next) => {
  try {
    if (mongoose.connection.readyState !== 1) {
      return res.status(503).json({
        success: false,
        error: 'Database connection is unavailable',
      });
    }
    const { name, email, password, phone } = req.body;

    // --- Validation ---
    if (!name || !email || !password) {
      return res.status(400).json({
        success: false,
        error: 'Name, email, and password are required',
      });
    }

    if (password.length < 6) {
      return res.status(400).json({
        success: false,
        error: 'Password must be at least 6 characters',
      });
    }

    // Check duplicate email
    const existing = await User.findOne({ email: email.toLowerCase() });
    if (existing) {
      return res.status(409).json({
        success: false,
        error: 'An account with this email already exists',
      });
    }

    // Create citizen account (role forced to 'citizen')
    const user = await User.create({
      name,
      email,
      password,
      phone: phone || null,
      role: 'citizen',
    });

    const tokens = generateTokens(user);

    res.status(201).json({
      success: true,
      message: 'Account created successfully',
      user: sanitiseUser(user),
      ...tokens,
    });
  } catch (error) {
    next(error);
  }
};

// ═══════════════════════════════════════════════════════════════════
// POST /api/auth/login — All roles
// ═══════════════════════════════════════════════════════════════════
exports.login = async (req, res, next) => {
  try {
    if (mongoose.connection.readyState !== 1) {
      return res.status(503).json({
        success: false,
        error: 'Database connection is unavailable',
      });
    }
    const { email, password } = req.body;


    // --- Validation ---
    if (!email || !password) {
      return res.status(400).json({
        success: false,
        error: 'Email and password are required',
      });
    }

    // Find user (include password for comparison)
    const user = await User.findOne({ email: email.toLowerCase() }).select(
      '+password'
    );
    if (!user) {
      return res.status(401).json({
        success: false,
        error: 'Invalid email or password',
      });
    }

    // Check if account is active
    if (!user.isActive) {
      return res.status(403).json({
        success: false,
        error: 'Account is deactivated. Contact an administrator.',
      });
    }

    // Compare password
    const isMatch = await user.comparePassword(password);
    if (!isMatch) {
      return res.status(401).json({
        success: false,
        error: 'Invalid email or password',
      });
    }

    const tokens = generateTokens(user);

    res.status(200).json({
      success: true,
      message: 'Login successful',
      user: sanitiseUser(user),
      ...tokens,
    });
  } catch (error) {
    next(error);
  }
};

// ═══════════════════════════════════════════════════════════════════
// POST /api/auth/refresh — Issue new access token
// ═══════════════════════════════════════════════════════════════════
exports.refresh = async (req, res, next) => {
  try {
    const { refreshToken } = req.body;

    if (!refreshToken) {
      return res.status(400).json({
        success: false,
        error: 'Refresh token is required',
      });
    }

    // Verify refresh token
    let decoded;
    try {
      decoded = jwt.verify(refreshToken, JWT_REFRESH_SECRET);
    } catch (err) {
      return res.status(401).json({
        success: false,
        error: 'Invalid or expired refresh token',
      });
    }

    // Ensure user still exists and is active
    const user = await User.findById(decoded.id);
    if (!user || !user.isActive) {
      return res.status(401).json({
        success: false,
        error: 'User no longer exists or is deactivated',
      });
    }

    // Issue fresh tokens
    const tokens = generateTokens(user);

    res.status(200).json({
      success: true,
      message: 'Token refreshed',
      user: sanitiseUser(user),
      ...tokens,
    });
  } catch (error) {
    next(error);
  }
};

// ═══════════════════════════════════════════════════════════════════
// POST /api/auth/logout — Client-side token deletion
// ═══════════════════════════════════════════════════════════════════
exports.logout = async (req, res) => {
  // Server-side token blacklisting deferred to a later phase.
  // The client clears tokens from secure storage.
  res.status(200).json({
    success: true,
    message: 'Logged out successfully',
  });
};

// ═══════════════════════════════════════════════════════════════════
// GET /api/auth/me — Get current user profile (protected)
// ═══════════════════════════════════════════════════════════════════
exports.getMe = async (req, res, next) => {
  try {
    const user = await User.findById(req.user.id);

    if (!user) {
      return res.status(404).json({
        success: false,
        error: 'User not found',
      });
    }

    res.status(200).json({
      success: true,
      user: sanitiseUser(user),
    });
  } catch (error) {
    next(error);
  }
};

// ═══════════════════════════════════════════════════════════════════
// PUT /api/auth/duty-status — Worker toggle ON_DUTY / OFF_DUTY
// ═══════════════════════════════════════════════════════════════════
exports.updateDutyStatus = async (req, res, next) => {
  try {
    const { dutyStatus } = req.body;
    if (!['ON_DUTY', 'OFF_DUTY'].includes(dutyStatus)) {
      return res.status(400).json({ success: false, error: 'dutyStatus must be ON_DUTY or OFF_DUTY' });
    }

    const user = await User.findById(req.user.id);
    if (!user) {
      return res.status(404).json({ success: false, error: 'User not found' });
    }

    user.dutyStatus = dutyStatus;
    await user.save();

    res.status(200).json({
      success: true,
      message: `Duty status updated to ${dutyStatus}`,
      user: sanitiseUser(user),
    });
  } catch (error) {
    next(error);
  }
};

