const express = require('express');
const router = express.Router();
const { protect } = require('../middleware/auth');
const {
  detectGVPs,
  getGVPs,
  getGVPWorkProgress,
  getAvailableGVPs,
  getGVPById,
  acceptGVP,
  rejectGVP,
  assignWorkerToGVP,
  claimGVP,
  getGVPConfig,
} = require('../controllers/gvpController');

// All GVP routes are protected
router.use(protect);

// Config & detection
router.get('/config', getGVPConfig);
router.post('/detect', detectGVPs);

// Available & claim
router.get('/available', getAvailableGVPs);
router.post('/:id/claim', claimGVP);

// Work Progress & CRUD
router.get('/:id/work-progress', getGVPWorkProgress);
router.get('/', getGVPs);
router.get('/:id', getGVPById);

// Lifecycle
router.put('/:id/accept', acceptGVP);
router.put('/:id/reject', rejectGVP);
router.put('/:id/assign', assignWorkerToGVP);

module.exports = router;
