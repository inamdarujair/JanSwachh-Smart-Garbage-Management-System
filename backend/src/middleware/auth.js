const jwt = require('jsonwebtoken');
const { JWT_SECRET } = require('../config/env');

/**
 * protect — verifies the JWT access token in the Authorization header.
 * Attaches decoded payload to req.user ({ id, role, email }).
 */
const protect = (req, res, next) => {
  const authHeader = req.headers.authorization;

  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return res.status(401).json({
      success: false,
      error: 'Not authenticated. Please log in.',
    });
  }

  const token = authHeader.split(' ')[1];

  try {
    const decoded = jwt.verify(token, JWT_SECRET);
    req.user = { id: decoded.id, role: decoded.role, email: decoded.email };
    next();
  } catch (err) {
    if (err.name === 'TokenExpiredError') {
      return res.status(401).json({
        success: false,
        error: 'Token expired. Please refresh your session.',
      });
    }
    return res.status(401).json({
      success: false,
      error: 'Invalid token. Please log in again.',
    });
  }
};

/**
 * authorize — restricts access to specific roles.
 * Must be used AFTER protect middleware.
 *
 * Usage: authorize('admin', 'worker')
 */
const authorize = (...roles) => {
  return (req, res, next) => {
    if (!req.user || !roles.includes(req.user.role)) {
      return res.status(403).json({
        success: false,
        error: `Access denied. Required role(s): ${roles.join(', ')}`,
      });
    }
    next();
  };
};

module.exports = { protect, authorize };
