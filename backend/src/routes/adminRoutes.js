const express = require('express');
const router = express.Router();
const { protect, authorize } = require('../middleware/auth');
const {
  getReleasedAssignments,
  getReleasedAssignmentById,
  reviewReleasedAssignment,
  reassignReleasedAssignment,
} = require('../controllers/adminReleaseController');

// All admin routes are protected and restricted to admin role
router.use(protect);
router.use(authorize('admin'));

router.get('/released-assignments', getReleasedAssignments);
router.get('/released-assignments/:id', getReleasedAssignmentById);
router.post('/released-assignments/:id/review', reviewReleasedAssignment);
router.post('/released-assignments/:id/reassign', reassignReleasedAssignment);

module.exports = router;
