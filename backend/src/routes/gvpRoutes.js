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
  releaseGVP,
} = require('../controllers/gvpController');

// All GVP routes are protected
router.use(protect);

// Config & detection
router.get('/config', getGVPConfig);
router.post('/detect', detectGVPs);

// Available & claim / release
router.get('/available', getAvailableGVPs);
router.post('/:id/claim', claimGVP);
router.post('/:id/release', releaseGVP);

// Work Progress & CRUD
router.get('/:id/work-progress', getGVPWorkProgress);
router.get('/', getGVPs);
router.get('/:id', getGVPById);

// Lifecycle
router.put('/:id/accept', acceptGVP);
router.put('/:id/reject', rejectGVP);
router.put('/:id/assign', assignWorkerToGVP);

module.exports = router;
