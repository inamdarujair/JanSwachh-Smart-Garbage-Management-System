const express = require('express');
const router = express.Router();
const { protect, authorize } = require('../middleware/auth');
const { uploadVideo: videoUploadMiddleware } = require('../middleware/videoUpload');
const {
  uploadVideo,
  getVideos,
  getVideoById,
  triggerVideoAnalysis,
  deleteVideo,
  getDetections,
  getIncidents,
  getIncidentById,
  reviewIncident,
  reviewDetection,
  getCctvStats,
} = require('../controllers/cctvController');

// All CCTV endpoints are strictly protected for Admin role
router.use(protect);
router.use(authorize('admin'));

// Summary Metrics
router.get('/stats', getCctvStats);

// Video Management
router.post('/upload', videoUploadMiddleware, uploadVideo);
router.get('/videos', getVideos);
router.get('/videos/:id', getVideoById);
router.post('/videos/:id/analyze', triggerVideoAnalysis);
router.delete('/videos/:id', deleteVideo);

// Detections & Single Review
router.get('/detections', getDetections);
router.patch('/detections/:id/review', reviewDetection);

// Grouped Incidents & Group Review
router.get('/incidents', getIncidents);
router.get('/incidents/:groupId', getIncidentById);
router.patch('/incidents/:groupId/review', reviewIncident);

module.exports = router;
