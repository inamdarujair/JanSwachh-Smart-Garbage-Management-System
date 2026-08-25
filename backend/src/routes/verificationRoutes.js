const express = require('express');
const router = express.Router();
const upload = require('../middleware/upload');
const { protect } = require('../middleware/auth');
const {
  uploadBeforeImage,
  uploadAfterImage,
  analyzeVerification,
  getVerification,
} = require('../controllers/verificationController');

// All verification routes are protected
router.use(protect);

router.post('/before', upload.single('image'), uploadBeforeImage);
router.post('/after', upload.single('image'), uploadAfterImage);
router.post('/analyze', analyzeVerification);
router.get('/:complaintId', getVerification);

module.exports = router;
