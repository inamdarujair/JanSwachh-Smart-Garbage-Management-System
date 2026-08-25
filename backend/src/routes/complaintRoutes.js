const express = require('express');
const router = express.Router();
const upload = require('../middleware/upload');
const { protect, authorize } = require('../middleware/auth');
const {
  createComplaint,
  getComplaints,
  getAvailableComplaints,
  getComplaintById,
  updateComplaintStatus,
  assignWorker,
  claimComplaint,
  getAssignmentStats,
  getComplaintDensity,
  getPublicComplaintDensity,
  updateComplaint,
  deleteComplaint,
} = require('../controllers/complaintController');

// All complaint routes are protected
router.use(protect);

router.get('/available', getAvailableComplaints);
router.get('/assignment-stats', getAssignmentStats);
router.get('/density', authorize('admin'), getComplaintDensity);
router.get('/public-density', getPublicComplaintDensity);
router.post('/:id/claim', claimComplaint);

router.route('/')
  .post(upload.single('image'), createComplaint)
  .get(getComplaints);

router.route('/:id')
  .get(getComplaintById)
  .put(updateComplaint)
  .delete(deleteComplaint);

router.route('/:id/status')
  .put(updateComplaintStatus);

router.route('/:id/assign')
  .put(assignWorker);

module.exports = router;

