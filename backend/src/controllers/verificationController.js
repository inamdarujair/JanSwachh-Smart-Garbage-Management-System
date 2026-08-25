const Verification = require('../models/Verification');
const Complaint = require('../models/Complaint');
const axios = require('axios');

// Configure AI service URL
const AI_SERVICE_URL = process.env.AI_SERVICE_URL || 'http://127.0.0.1:8000';

// Helper to extract image URL from multer upload
const getImageUrl = (req) => {
  if (!req.file) return null;
  let imageUrl = req.file.path;
  imageUrl = imageUrl.replace(/\\/g, '/');
  if (!imageUrl.startsWith('http')) {
    imageUrl = `/uploads/${req.file.filename}`;
  }
  return imageUrl;
};

// @desc    Upload 'before' cleaning photo
// @route   POST /api/verification/before
// @access  Private (Worker only)
const uploadBeforeImage = async (req, res, next) => {
  try {
    if (req.user.role !== 'worker') {
      return res.status(403).json({ success: false, error: 'Only workers can upload cleaning photos' });
    }

    const { complaintId } = req.body;
    if (!complaintId) {
      return res.status(400).json({ success: false, error: 'Complaint ID is required' });
    }

    const complaint = await Complaint.findById(complaintId);
    if (!complaint) {
      return res.status(404).json({ success: false, error: 'Complaint not found' });
    }

    if (complaint.assignedWorker.toString() !== req.user.id) {
      return res.status(403).json({ success: false, error: 'Not authorized for this complaint' });
    }

    const imageUrl = getImageUrl(req);
    if (!imageUrl) {
      return res.status(400).json({ success: false, error: 'Please provide an image' });
    }

    // Update complaint status
    complaint.status = 'Cleaning';
    await complaint.save();

    // Check if verification already exists, if so update it, else create
    let verification = await Verification.findOne({ complaintId });
    if (verification) {
      verification.beforeImageUrl = imageUrl;
      // Reset AI result if re-uploading
      verification.aiResult = 'pending';
      verification.verified = false;
      await verification.save();
    } else {
      verification = await Verification.create({
        complaintId,
        workerId: req.user.id,
        beforeImageUrl: imageUrl,
        afterImageUrl: 'pending', // Will be updated later
      });
    }

    res.status(200).json({
      success: true,
      data: verification,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Upload 'after' cleaning photo
// @route   POST /api/verification/after
// @access  Private (Worker only)
const uploadAfterImage = async (req, res, next) => {
  try {
    if (req.user.role !== 'worker') {
      return res.status(403).json({ success: false, error: 'Only workers can upload cleaning photos' });
    }

    const { complaintId } = req.body;
    if (!complaintId) {
      return res.status(400).json({ success: false, error: 'Complaint ID is required' });
    }

    const verification = await Verification.findOne({ complaintId });
    if (!verification) {
      return res.status(404).json({ success: false, error: 'Before image must be uploaded first' });
    }

    if (verification.workerId.toString() !== req.user.id) {
      return res.status(403).json({ success: false, error: 'Not authorized' });
    }

    const imageUrl = getImageUrl(req);
    if (!imageUrl) {
      return res.status(400).json({ success: false, error: 'Please provide an image' });
    }

    verification.afterImageUrl = imageUrl;
    verification.aiResult = 'pending'; // Reset AI result
    verification.verified = false;
    await verification.save();

    res.status(200).json({
      success: true,
      data: verification,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Analyze before/after images via AI
// @route   POST /api/verification/analyze
// @access  Private (Worker only)
const analyzeVerification = async (req, res, next) => {
  try {
    if (req.user.role !== 'worker') {
      return res.status(403).json({ success: false, error: 'Only workers can request analysis' });
    }

    const { complaintId } = req.body;
    if (!complaintId) {
      return res.status(400).json({ success: false, error: 'Complaint ID is required' });
    }

    const verification = await Verification.findOne({ complaintId });
    if (!verification || verification.afterImageUrl === 'pending') {
      return res.status(400).json({ success: false, error: 'Both before and after images must be uploaded' });
    }

    if (verification.workerId.toString() !== req.user.id) {
      return res.status(403).json({ success: false, error: 'Not authorized' });
    }

    // Call AI Service
    let aiResponse;
    try {
      // In local development, if URLs are relative paths, they need the base URL of the node server
      // For Cloudinary URLs, this works natively.
      const baseUrl = `${req.protocol}://${req.get('host')}`;
      const before_url = verification.beforeImageUrl.startsWith('http') ? verification.beforeImageUrl : `${baseUrl}${verification.beforeImageUrl}`;
      const after_url = verification.afterImageUrl.startsWith('http') ? verification.afterImageUrl : `${baseUrl}${verification.afterImageUrl}`;

      aiResponse = await axios.post(`${AI_SERVICE_URL}/ai/verify`, {
        before_url,
        after_url,
        complaint_id: complaintId
      });
    } catch (aiError) {
      const errorMsg = aiError.response?.data?.detail || aiError.message;
      console.error('AI Service Error:', errorMsg);
      return res.status(500).json({ success: false, error: `AI Service analysis failed: ${errorMsg}` });
    }

    const { success, cleaned, confidence_diff, garbage_before, garbage_after, note } = aiResponse.data;

    // Update Verification
    verification.aiResult = cleaned ? 'pass' : 'fail';
    verification.verified = cleaned;
    verification.confidence = confidence_diff;
    verification.garbageBefore = garbage_before || 0;
    verification.garbageAfter = garbage_after || 0;
    verification.remarks = note;
    await verification.save();

    // If cleaned, update Complaint status to Resolved
    if (cleaned) {
      const complaint = await Complaint.findById(complaintId);
      complaint.status = 'Resolved';
      await complaint.save();
    }

    res.status(200).json({
      success: true,
      data: verification,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get verification for a complaint
// @route   GET /api/verification/:complaintId
// @access  Private
const getVerification = async (req, res, next) => {
  try {
    const { complaintId } = req.params;
    const verification = await Verification.findOne({ complaintId });

    if (!verification) {
      return res.status(404).json({ success: false, error: 'Verification not found for this complaint' });
    }

    res.status(200).json({
      success: true,
      data: verification,
    });
  } catch (error) {
    next(error);
  }
};

module.exports = {
  uploadBeforeImage,
  uploadAfterImage,
  analyzeVerification,
  getVerification,
};
