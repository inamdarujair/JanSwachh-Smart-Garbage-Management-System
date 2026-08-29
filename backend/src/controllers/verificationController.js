const Verification = require('../models/Verification');
const Complaint = require('../models/Complaint');
const GVP = require('../models/GVP');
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

    let complaint = await Complaint.findById(complaintId);
    let targetComplaintId = complaintId;

    if (!complaint) {
      // Check if complaintId is a GVP ID
      const gvp = await GVP.findById(complaintId);
      if (gvp) {
        if (!gvp.assignedWorker || gvp.assignedWorker.toString() !== req.user.id) {
          return res.status(403).json({ success: false, error: 'Not authorized for this GVP' });
        }
        if (gvp.sourceComplaints && gvp.sourceComplaints.length > 0) {
          targetComplaintId = gvp.sourceComplaints[0].toString();
          complaint = await Complaint.findById(targetComplaintId);
        } else {
          complaint = await Complaint.create({
            category: 'GVP Waste Collection',
            description: gvp.address || 'GVP Cleaning Operation',
            address: gvp.address || '',
            location: gvp.location,
            citizen: req.user.id,
            assignedWorker: req.user.id,
            status: 'Cleaning',
            priority: gvp.severity || 'Medium',
          });
          targetComplaintId = complaint._id.toString();
          gvp.sourceComplaints.push(complaint._id);
          await gvp.save();
        }
      } else {
        return res.status(404).json({ success: false, error: 'Complaint or GVP not found' });
      }
    }

    if (complaint && complaint.assignedWorker) {
      if (complaint.assignedWorker.toString() !== req.user.id) {
        const gvp = await GVP.findOne({ sourceComplaints: complaint._id, assignedWorker: req.user.id });
        if (!gvp) {
          return res.status(403).json({ success: false, error: 'Not authorized for this task' });
        }
      }
    }

    const imageUrl = getImageUrl(req);
    if (!imageUrl) {
      return res.status(400).json({ success: false, error: 'Please provide an image' });
    }

    // Update complaint status
    if (complaint) {
      complaint.status = 'Cleaning';
      await complaint.save();
    }

    // Check if verification already exists, if so update it, else create
    let verification = await Verification.findOne({ complaintId: targetComplaintId });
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
        complaintId: targetComplaintId,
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

    const { complaintId } = req.body;
    if (!complaintId) {
      return res.status(400).json({ success: false, error: 'Complaint ID is required' });
    }

    let verification = await Verification.findOne({ complaintId });
    if (!verification) {
      const gvp = await GVP.findById(complaintId);
      if (gvp && gvp.sourceComplaints && gvp.sourceComplaints.length > 0) {
        verification = await Verification.findOne({ complaintId: { $in: gvp.sourceComplaints } });
      }
    }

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

    let verification = await Verification.findOne({ complaintId });
    if (!verification) {
      const gvp = await GVP.findById(complaintId);
      if (gvp && gvp.sourceComplaints && gvp.sourceComplaints.length > 0) {
        verification = await Verification.findOne({ complaintId: { $in: gvp.sourceComplaints } });
      }
    }

    if (!verification || verification.afterImageUrl === 'pending') {
      return res.status(400).json({ success: false, error: 'Both before and after images must be uploaded' });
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
        complaint_id: verification.complaintId.toString(),
      }, { timeout: 10000 });
    } catch (aiError) {
      const errorMsg = aiError.response?.data?.detail || aiError.message;
      console.error('AI Service Error:', errorMsg);
      return res.status(500).json({ success: false, error: `Verification could not be completed: ${errorMsg}` });
    }

    const { cleaned, confidence_diff, garbage_before, garbage_after, note } = aiResponse.data;

    // Update Verification
    verification.aiResult = cleaned ? 'pass' : 'fail';
    verification.verified = cleaned;
    verification.confidence = confidence_diff || 0.0;
    verification.garbageBefore = garbage_before || 0;
    verification.garbageAfter = garbage_after || 0;
    verification.remarks = note || (cleaned ? 'Garbage substantially reduced.' : 'Garbage area still requires further cleaning.');
    await verification.save();

    // If cleaned, update Complaint status to Resolved and update matching active Route Stop
    if (cleaned) {
      const complaint = await Complaint.findById(verification.complaintId);
      if (complaint) {
        complaint.status = 'Resolved';
        await complaint.save();

        let gvp = await GVP.findOne({ sourceComplaints: complaint._id });
        if (!gvp) {
          gvp = await GVP.findById(verification.complaintId);
        }

        if (gvp) {
          const allComplaints = await Complaint.find({ _id: { $in: gvp.sourceComplaints } });
          const allResolved = allComplaints.length > 0 && allComplaints.every((c) => c.status === 'Resolved');
          if (allResolved) {
            gvp.status = 'resolved';
            await gvp.save();
          }

          // Mark active route stop for worker as COMPLETED
          const Route = require('../models/Route');
          const activeRoute = await Route.findOne({
            worker: req.user.id,
            status: { $in: ['ASSIGNED', 'IN_PROGRESS'] },
          });

          if (activeRoute) {
            const targetGvpId = gvp._id.toString();
            const stop = activeRoute.gvpStops.find(
              (s) => s.gvp.toString() === targetGvpId || s.gvp.toString() === complaint._id.toString()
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
                  (s) => s.gvp.toString() === targetGvpId || s.gvp.toString() === complaint._id.toString()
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
    let verification = await Verification.findOne({ complaintId });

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
