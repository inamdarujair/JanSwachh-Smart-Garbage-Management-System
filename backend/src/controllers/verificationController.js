const Verification = require('../models/Verification');
const Complaint = require('../models/Complaint');
const GVP = require('../models/GVP');
const Route = require('../models/Route');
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

// @desc    Upload 'before' cleaning photo for Complaint or GVP
// @route   POST /api/verification/before
// @access  Private (Worker only)
const uploadBeforeImage = async (req, res, next) => {
  try {
    if (req.user.role !== 'worker') {
      return res.status(403).json({ success: false, error: 'Only workers can upload cleaning photos' });
    }

    const taskId = req.body.complaintId || req.body.taskId || req.body.gvpId;
    if (!taskId) {
      return res.status(400).json({ success: false, error: 'Task ID is required' });
    }

    let complaint = await Complaint.findById(taskId);
    let gvp = null;

    if (!complaint) {
      gvp = await GVP.findById(taskId);
    }

    if (!complaint && !gvp) {
      return res.status(404).json({ success: false, error: 'Task not found' });
    }

    // Verify worker authorization and update task status
    if (complaint) {
      if (complaint.assignedWorker && complaint.assignedWorker.toString() !== req.user.id) {
        return res.status(403).json({ success: false, error: 'Not authorized for this complaint task' });
      }
      complaint.status = 'Cleaning';
      await complaint.save();
    }

    if (gvp) {
      if (gvp.assignedWorker && gvp.assignedWorker.toString() !== req.user.id) {
        return res.status(403).json({ success: false, error: 'Not authorized for this GVP task' });
      }
      gvp.status = 'active';
      await gvp.save();
    }

    const imageUrl = getImageUrl(req);
    if (!imageUrl) {
      return res.status(400).json({ success: false, error: 'Please provide an image' });
    }

    const query = complaint ? { complaintId: complaint._id } : { gvpId: gvp._id };
    let verification = await Verification.findOne(query);

    if (verification) {
      verification.beforeImageUrl = imageUrl;
      verification.aiResult = 'pending';
      verification.verified = false;
      if (!verification.cleaningStartedAt) {
        verification.cleaningStartedAt = new Date();
      }
      await verification.save();
    } else {
      verification = await Verification.create({
        complaintId: complaint ? complaint._id : null,
        gvpId: gvp ? gvp._id : null,
        workerId: req.user.id,
        beforeImageUrl: imageUrl,
        afterImageUrl: 'pending',
        cleaningStartedAt: new Date(),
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

    const taskId = req.body.complaintId || req.body.taskId || req.body.gvpId;
    if (!taskId) {
      return res.status(400).json({ success: false, error: 'Task ID is required' });
    }

    let verification = await Verification.findOne({
      $or: [{ complaintId: taskId }, { gvpId: taskId }],
    });

    if (!verification) {
      const gvp = await GVP.findById(taskId);
      if (gvp && gvp.sourceComplaints && gvp.sourceComplaints.length > 0) {
        verification = await Verification.findOne({ complaintId: { $in: gvp.sourceComplaints } });
      }
    }

    if (!verification) {
      return res.status(404).json({ success: false, error: 'Before image must be uploaded first' });
    }

    if (verification.workerId.toString() !== req.user.id) {
      return res.status(403).json({ success: false, error: 'Not authorized for this verification' });
    }

    const imageUrl = getImageUrl(req);
    if (!imageUrl) {
      return res.status(400).json({ success: false, error: 'Please provide an image' });
    }

    verification.afterImageUrl = imageUrl;
    verification.aiResult = 'pending';
    verification.verified = false;
    verification.cleaningCompletedAt = new Date();
    await verification.save();

    res.status(200).json({
      success: true,
      data: verification,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Analyze before/after images via Gemini AI
// @route   POST /api/verification/analyze
// @access  Private (Worker only)
const analyzeVerification = async (req, res, next) => {
  try {
    if (req.user.role !== 'worker') {
      return res.status(403).json({ success: false, error: 'Only workers can request analysis' });
    }

    const taskId = req.body.complaintId || req.body.taskId || req.body.gvpId;
    if (!taskId) {
      return res.status(400).json({ success: false, error: 'Task ID is required' });
    }

    let verification = await Verification.findOne({
      $or: [{ complaintId: taskId }, { gvpId: taskId }],
    });

    if (!verification) {
      const gvp = await GVP.findById(taskId);
      if (gvp && gvp.sourceComplaints && gvp.sourceComplaints.length > 0) {
        verification = await Verification.findOne({ complaintId: { $in: gvp.sourceComplaints } });
      }
    }

    if (!verification || verification.afterImageUrl === 'pending') {
      return res.status(400).json({ success: false, error: 'Both before and after images must be uploaded before AI verification' });
    }

    if (verification.workerId.toString() !== req.user.id) {
      return res.status(403).json({ success: false, error: 'Not authorized' });
    }

    // Call AI Service
    let aiResponse;
    try {
      const baseUrl = `${req.protocol}://${req.get('host')}`;
      const before_url = verification.beforeImageUrl.startsWith('http') ? verification.beforeImageUrl : `${baseUrl}${verification.beforeImageUrl}`;
      const after_url = verification.afterImageUrl.startsWith('http') ? verification.afterImageUrl : `${baseUrl}${verification.afterImageUrl}`;

      aiResponse = await axios.post(`${AI_SERVICE_URL}/ai/verify`, {
        before_url,
        after_url,
        complaint_id: (verification.complaintId || verification.gvpId || taskId).toString(),
      }, { timeout: 10000 });
    } catch (aiError) {
      const errorMsg = aiError.response?.data?.detail || aiError.message;
      console.error('AI Service Error:', errorMsg);
      return res.status(500).json({ success: false, error: `AI verification could not be completed: ${errorMsg}` });
    }

    const { cleaned, confidence_diff, garbage_before, garbage_after, note } = aiResponse.data;

    // Update Verification Record
    verification.aiResult = cleaned ? 'pass' : 'fail';
    verification.verified = cleaned;
    verification.confidence = confidence_diff || 0.0;
    verification.garbageBefore = garbage_before || 0;
    verification.garbageAfter = garbage_after || 0;
    verification.remarks = note || (cleaned ? 'Garbage substantially reduced.' : 'Garbage area still requires further cleaning.');
    await verification.save();

    // If cleaned, resolve task status & route stop
    if (cleaned) {
      // 1. Resolve Complaint if applicable
      if (verification.complaintId) {
        const complaint = await Complaint.findById(verification.complaintId);
        if (complaint) {
          complaint.status = 'Resolved';
          await complaint.save();
        }
      }

      // 2. Find target GVP
      let gvp = null;
      if (verification.gvpId) {
        gvp = await GVP.findById(verification.gvpId);
      } else if (verification.complaintId) {
        gvp = await GVP.findOne({ sourceComplaints: verification.complaintId });
      }

      if (gvp) {
        gvp.status = 'resolved';
        await gvp.save();

        // Also mark source complaints resolved
        if (gvp.sourceComplaints && gvp.sourceComplaints.length > 0) {
          await Complaint.updateMany(
            { _id: { $in: gvp.sourceComplaints } },
            { $set: { status: 'Resolved' } }
          );
        }

        // Mark matching route stop COMPLETED
        const activeRoute = await Route.findOne({
          worker: req.user.id,
          status: { $in: ['ASSIGNED', 'IN_PROGRESS'] },
        });

        if (activeRoute) {
          const targetGvpId = gvp._id.toString();
          const stop = activeRoute.gvpStops.find(
            (s) => s.gvp.toString() === targetGvpId || (verification.complaintId && s.gvp.toString() === verification.complaintId.toString())
          );

          if (stop && stop.status !== 'COMPLETED') {
            stop.status = 'COMPLETED';
            stop.completedAt = new Date();

            const allFinished = activeRoute.gvpStops.every(
              (s) => s.status === 'COMPLETED' || s.status === 'SKIPPED'
            );
            if (allFinished) {
              activeRoute.status = 'COMPLETED';
              activeRoute.completedAt = new Date();
            } else {
              activeRoute.status = 'IN_PROGRESS';
              const currentIndex = activeRoute.gvpStops.findIndex(
                (s) => s.gvp.toString() === targetGvpId || (verification.complaintId && s.gvp.toString() === verification.complaintId.toString())
              );
              if (currentIndex !== -1 && currentIndex + 1 < activeRoute.gvpStops.length) {
                if (activeRoute.gvpStops[currentIndex + 1].status === 'PENDING') {
                  activeRoute.gvpStops[currentIndex + 1].status = 'IN_PROGRESS';
                  activeRoute.gvpStops[currentIndex + 1].startedAt = new Date();
                }
              }
            }
            await activeRoute.save();
          }
        }
      }
    }

    res.status(200).json({
      success: true,
      data: verification,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get verification for a complaint or GVP
// @route   GET /api/verification/:complaintId
// @access  Private
const getVerification = async (req, res, next) => {
  try {
    const { complaintId } = req.params; // Can be complaintId or gvpId
    let verification = await Verification.findOne({
      $or: [{ complaintId }, { gvpId: complaintId }],
    });

    if (!verification) {
      const gvp = await GVP.findById(complaintId);
      if (gvp && gvp.sourceComplaints && gvp.sourceComplaints.length > 0) {
        verification = await Verification.findOne({ complaintId: { $in: gvp.sourceComplaints } });
      }
    }

    if (!verification) {
      return res.status(404).json({ success: false, error: 'Verification record not found' });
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
