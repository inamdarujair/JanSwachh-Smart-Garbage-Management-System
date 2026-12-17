const Verification = require('../models/Verification');
const Complaint = require('../models/Complaint');
const GVP = require('../models/GVP');
const Route = require('../models/Route');
const { postToAi, formatAiError } = require('../config/aiClient');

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

// Shared helper to mark linked Complaint, GVP, and Route stop resolved once verification passes
const _resolveTaskAfterVerification = async (verification, workerId) => {
  if (verification.complaintId) {
    const complaint = await Complaint.findById(verification.complaintId);
    if (complaint) {
      complaint.status = 'Resolved';
      await complaint.save();
    }
  }

  let gvp = null;
  if (verification.gvpId) {
    gvp = await GVP.findById(verification.gvpId);
  } else if (verification.complaintId) {
    gvp = await GVP.findOne({ sourceComplaints: verification.complaintId });
  }

  if (gvp) {
    gvp.status = 'resolved';
    await gvp.save();

    if (gvp.sourceComplaints && gvp.sourceComplaints.length > 0) {
      await Complaint.updateMany(
        { _id: { $in: gvp.sourceComplaints } },
        { $set: { status: 'Resolved' } }
      );
    }

    const activeRoute = await Route.findOne({
      worker: workerId,
      status: { $in: ['ASSIGNED', 'IN_PROGRESS'] },
    });

    if (activeRoute) {
      const targetGvpId = gvp._id.toString();
      const stop = activeRoute.gvpStops.find(
        (s) =>
          s.gvp.toString() === targetGvpId ||
          (verification.complaintId && s.gvp.toString() === verification.complaintId.toString())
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
            (s) =>
              s.gvp.toString() === targetGvpId ||
              (verification.complaintId && s.gvp.toString() === verification.complaintId.toString())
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
      verification.status = 'pending';
      verification.verified = false;
      verification.needsManualReview = false;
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
    verification.status = 'pending';
    verification.verified = false;
    verification.needsManualReview = false;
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

    let aiData;
    try {
      const baseUrl = `${req.protocol}://${req.get('host')}`;
      const before_url = verification.beforeImageUrl.startsWith('http')
        ? verification.beforeImageUrl
        : `${baseUrl}${verification.beforeImageUrl}`;
      const after_url = verification.afterImageUrl.startsWith('http')
        ? verification.afterImageUrl
        : `${baseUrl}${verification.afterImageUrl}`;

      aiData = await postToAi(
        '/ai/verify',
        {
          before_url,
          after_url,
          complaint_id: (verification.complaintId || verification.gvpId || taskId).toString(),
        },
        45000
      );
    } catch (aiError) {
      const { status, message } = formatAiError(aiError, 'AI verification could not be completed');
      console.error('AI Verification Error:', message);
      return res.status(status).json({ success: false, error: message });
    }

    const cleaningSuccessful = Boolean(aiData.cleaning_successful ?? aiData.cleaned);
    const aiStatus = aiData.status || (cleaningSuccessful ? 'verified' : 'rejected');
    const needsManualReview = Boolean(aiData.needs_manual_review) || aiStatus === 'needs_review' || aiStatus === 'uncertain';
    const isVerified = cleaningSuccessful && aiStatus === 'verified' && !needsManualReview;

    verification.status = aiStatus;
    verification.aiResult = isVerified ? 'pass' : (needsManualReview ? 'pending' : 'fail');
    verification.verified = isVerified;
    verification.needsManualReview = needsManualReview || !isVerified;
    verification.estimatedReductionPercentage =
      aiData.estimated_reduction_percentage !== undefined ? aiData.estimated_reduction_percentage : null;
    verification.imagesComparable = aiData.images_comparable !== undefined ? Boolean(aiData.images_comparable) : true;
    verification.beforeAnalysis = aiData.before_analysis || '';
    verification.afterAnalysis = aiData.after_analysis || '';
    verification.explanation = aiData.explanation || aiData.note || '';
    verification.modelUsed = aiData.model_used || '';
    verification.confidence = aiData.confidence ?? aiData.confidence_diff ?? 0.0;
    verification.garbageBefore = aiData.garbage_before ?? 0;
    verification.garbageAfter = aiData.garbage_after ?? 0;
    verification.remarks =
      aiData.explanation ||
      aiData.note ||
      (isVerified ? 'Garbage substantially reduced.' : 'Area flagged for further cleaning or admin review.');
    await verification.save();

    if (isVerified) {
      await _resolveTaskAfterVerification(verification, req.user.id);
    }

    res.status(200).json({
      success: true,
      data: verification,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get verifications needing manual admin review
// @route   GET /api/verification/review-queue
// @access  Private (Admin only)
const getReviewQueue = async (req, res, next) => {
  try {
    const queue = await Verification.find({
      $or: [
        { needsManualReview: true },
        { status: { $in: ['needs_review', 'uncertain', 'rejected'] } },
      ],
    })
      .populate('workerId', 'name email')
      .populate('complaintId', 'category description address status')
      .populate('gvpId', 'title address status')
      .sort({ updatedAt: -1 })
      .limit(50);

    res.status(200).json({
      success: true,
      count: queue.length,
      data: queue,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Admin manual review for uncertain / low-confidence / rejected verification
// @route   PUT /api/verification/:id/manual-review
// @access  Private (Admin only)
const manualReviewVerification = async (req, res, next) => {
  try {
    const { decision, note } = req.body;
    if (!['approve', 'reject'].includes(decision)) {
      return res.status(400).json({ success: false, error: 'Decision must be "approve" or "reject"' });
    }

    const verification = await Verification.findById(req.params.id);
    if (!verification) {
      return res.status(404).json({ success: false, error: 'Verification record not found' });
    }

    const approved = decision === 'approve';
    verification.verified = approved;
    verification.status = approved ? 'verified' : 'rejected';
    verification.aiResult = approved ? 'pass' : 'fail';
    verification.needsManualReview = false;
    verification.manualReviewedBy = req.user.id;
    verification.manualReviewedAt = new Date();
    verification.manualReviewNote = (note || '').trim();
    if (verification.manualReviewNote) {
      verification.remarks = `${verification.remarks ? verification.remarks + ' | ' : ''}Admin Review: ${verification.manualReviewNote}`;
    }
    await verification.save();

    if (approved) {
      await _resolveTaskAfterVerification(verification, verification.workerId);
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
    const { complaintId } = req.params;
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
  getReviewQueue,
  manualReviewVerification,
  getVerification,
};
