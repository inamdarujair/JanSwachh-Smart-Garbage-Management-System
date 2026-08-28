const express = require('express');
const router = express.Router();
const {
  optimizeRoute,
  createRoute,
  getRoutes,
  getWorkerActiveRoute,
  getRouteById,
  startRoute,
  updateStopStatus,
  reassignRoute,
  cancelRoute,
} = require('../controllers/routeController');
const { protect, authorize } = require('../middleware/auth');

// All route routes are protected
router.use(protect);

router.post('/optimize', optimizeRoute);
router.get('/worker/active', getWorkerActiveRoute);
router.get('/', getRoutes);
router.post('/', authorize('admin'), createRoute);
router.get('/:id', getRouteById);
router.post('/:id/start', startRoute);
router.post('/:id/stops/:gvpId/status', updateStopStatus);
router.put('/:id/reassign', authorize('admin'), reassignRoute);
router.put('/:id/cancel', authorize('admin'), cancelRoute);

module.exports = router;
