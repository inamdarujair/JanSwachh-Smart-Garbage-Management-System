const path = require('path');
const fs = require('fs');
const CctvVideo = require('../models/CctvVideo');
const CctvDetection = require('../models/CctvDetection');
const Complaint = require('../models/Complaint');
const GVP = require('../models/GVP');
const CctvJobService = require('../services/cctvJobService');

// @desc    Upload recorded CCTV video
// @route   POST /api/cctv/upload
// @access  Private (Admin only)
const uploadVideo = async (req, res, next) => {
  try {
    if (!req.file) {
      return res.status(400).json({ success: false, error: 'Please provide a video file to upload' });
    }

    const { cameraSource, description, associatedGvpId, triggerAnalyze } = req.body;
    if (!cameraSource || cameraSource.trim() === '') {
      // Clean up uploaded file if validation fails
      if (req.file.path && fs.existsSync(req.file.path)) {
        fs.unlinkSync(req.file.path);
      }
      return res.status(400).json({ success: false, error: 'Camera source name is required' });
    }

    let gvp = null;
    if (associatedGvpId) {
      gvp = await GVP.findById(associatedGvpId);
      if (!gvp) {
        if (req.file.path && fs.existsSync(req.file.path)) {
          fs.unlinkSync(req.file.path);
        }
        return res.status(400).json({ success: false, error: 'Associated GVP hotspot not found' });
      }
    }

    const shouldAnalyze = triggerAnalyze === 'true' || triggerAnalyze === true;

    const newVideo = await CctvVideo.create({
      fileName: req.file.filename,
      originalName: req.file.originalname,
      fileSize: req.file.size,
      mimeType: req.file.mimetype || 'video/mp4',
      storagePath: req.file.path,
      cameraSource: cameraSource.trim(),
      description: description ? description.trim() : '',
      associatedGvp: gvp ? gvp._id : null,
      status: shouldAnalyze ? 'queued' : 'staged',
      uploadedBy: req.user.id,
      recordedAt: new Date(),
    });

    if (shouldAnalyze) {
      CctvJobService.enqueueVideo(newVideo._id).catch((err) => {
        console.error('[CCTV CONTROLLER] Background enqueue error:', err.message);
      });
    }

    res.status(201).json({
      success: true,
      data: newVideo,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get all CCTV videos
// @route   GET /api/cctv/videos
// @access  Private (Admin only)
const getVideos = async (req, res, next) => {
  try {
    const filter = {};
    if (req.query.status) {
      filter.status = req.query.status;
    }
    if (req.query.cameraSource) {
      filter.cameraSource = new RegExp(req.query.cameraSource, 'i');
    }
    if (req.query.associatedGvp) {
      filter.associatedGvp = req.query.associatedGvp;
    }

    const videos = await CctvVideo.find(filter)
      .populate('associatedGvp', 'address severity')
      .populate('uploadedBy', 'name email')
      .sort({ createdAt: -1 })
      .lean();

    // Attach detection counts
    const videoIds = videos.map((v) => v._id);
    const detectionsCountMap = {};

    const detections = await CctvDetection.aggregate([
      { $match: { video: { $in: videoIds } } },
      { $group: { _id: '$video', count: { $sum: 1 } } },
    ]);

    detections.forEach((d) => {
      detectionsCountMap[d._id.toString()] = d.count;
    });

    const populatedVideos = videos.map((v) => ({
      ...v,
      id: v._id.toString(),
      incidentsCount: detectionsCountMap[v._id.toString()] || 0,
    }));

    res.status(200).json({
      success: true,
      count: populatedVideos.length,
      data: populatedVideos,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get single video by ID with its detections
// @route   GET /api/cctv/videos/:id
// @access  Private (Admin only)
const getVideoById = async (req, res, next) => {
  try {
    const video = await CctvVideo.findById(req.params.id)
      .populate('associatedGvp', 'address severity')
      .populate('uploadedBy', 'name email');

    if (!video) {
      return res.status(404).json({ success: false, error: 'CCTV video not found' });
    }

    const detections = await CctvDetection.find({ video: video._id })
      .populate('complaint', 'status priority')
      .sort({ timestampSeconds: 1 });

    res.status(200).json({
      success: true,
      data: {
        ...video.toObject(),
        id: video._id.toString(),
        detections,
      },
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Trigger analysis for a staged video
// @route   POST /api/cctv/videos/:id/analyze
// @access  Private (Admin only)
const triggerVideoAnalysis = async (req, res, next) => {
  try {
    const video = await CctvVideo.findById(req.params.id);
    if (!video) {
      return res.status(404).json({ success: false, error: 'Video not found' });
    }

    if (video.status === 'processing') {
      return res.status(400).json({ success: false, error: 'Video is already being processed' });
    }

    await CctvJobService.enqueueVideo(video._id);

    res.status(200).json({
      success: true,
      message: 'Video enqueued for surveillance analysis',
      data: {
        id: video._id.toString(),
        status: 'queued',
      },
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Delete CCTV video and associated records
// @route   DELETE /api/cctv/videos/:id
// @access  Private (Admin only)
const deleteVideo = async (req, res, next) => {
  try {
    const video = await CctvVideo.findById(req.params.id);
    if (!video) {
      return res.status(404).json({ success: false, error: 'Video not found' });
    }

    // Delete local storage file if present
    if (video.storagePath && fs.existsSync(video.storagePath)) {
      try {
        fs.unlinkSync(video.storagePath);
      } catch (e) {
        console.warn(`[CCTV CONTROLLER] Could not remove video file: ${e.message}`);
      }
    }

    // Delete associated detections and their snapshot images
    const detections = await CctvDetection.find({ video: video._id });
    for (const d of detections) {
      if (d.snapshotPath) {
        const fullSnapPath = path.resolve(__dirname, '../../storage/cctv_snapshots', path.basename(d.snapshotPath));
        if (fs.existsSync(fullSnapPath)) {
          try {
            fs.unlinkSync(fullSnapPath);
          } catch (e) {
            // ignore
          }
        }
      }
    }

    await CctvDetection.deleteMany({ video: video._id });
    await CctvVideo.findByIdAndDelete(video._id);

    res.status(200).json({
      success: true,
      message: 'Video and associated detections deleted successfully',
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get all CCTV detections
// @route   GET /api/cctv/detections
// @access  Private (Admin only)
const getDetections = async (req, res, next) => {
  try {
    const filter = {};
    if (req.query.category) {
      filter.category = req.query.category;
    }
    if (req.query.reviewStatus) {
      filter.reviewStatus = req.query.reviewStatus;
    }
    if (req.query.complaintStatus) {
      filter.complaintStatus = req.query.complaintStatus;
    }
    if (req.query.videoId) {
      filter.video = req.query.videoId;
    }
    if (req.query.incidentGroup) {
      filter.incidentGroup = req.query.incidentGroup;
    }
    if (req.query.startDate || req.query.endDate) {
      filter.createdAt = {};
      if (req.query.startDate) {
        filter.createdAt.$gte = new Date(req.query.startDate);
      }
      if (req.query.endDate) {
        filter.createdAt.$lte = new Date(req.query.endDate);
      }
    }
    if (req.query.search) {
      const searchRegex = new RegExp(req.query.search, 'i');
      filter.$or = [
        { cameraSource: searchRegex },
        { reviewNotes: searchRegex },
        { incidentGroup: searchRegex },
      ];
    }

    const page = Math.max(1, parseInt(req.query.page, 10) || 1);
    const limit = Math.min(100, Math.max(1, parseInt(req.query.limit, 10) || 20));
    const skip = (page - 1) * limit;

    const total = await CctvDetection.countDocuments(filter);

    let queryBuilder = CctvDetection.find(filter)
      .populate('video', 'originalName cameraSource recordedAt')
      .populate('associatedGvp', 'address severity location')
      .populate({
        path: 'complaint',
        select: 'status priority reviewStatus assignedWorker createdAt address',
        populate: { path: 'assignedWorker', select: 'name email phone' },
      })
      .sort({ createdAt: -1 });

    if (req.query.limit !== 'all') {
      queryBuilder = queryBuilder.skip(skip).limit(limit);
    }

    const detections = await queryBuilder.lean();

    const formatted = detections.map((d) => ({
      ...d,
      id: d._id.toString(),
    }));

    res.status(200).json({
      success: true,
      count: formatted.length,
      total,
      page,
      totalPages: Math.ceil(total / limit) || 1,
      data: formatted,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get grouped CCTV incidents
// @route   GET /api/cctv/incidents
// @access  Private (Admin only)
const getIncidents = async (req, res, next) => {
  try {
    const filter = {};
    if (req.query.category) {
      filter.category = req.query.category;
    }
    if (req.query.reviewStatus) {
      filter.reviewStatus = req.query.reviewStatus;
    }
    if (req.query.videoId) {
      filter.video = req.query.videoId;
    }
    if (req.query.startDate || req.query.endDate) {
      filter.createdAt = {};
      if (req.query.startDate) filter.createdAt.$gte = new Date(req.query.startDate);
      if (req.query.endDate) filter.createdAt.$lte = new Date(req.query.endDate);
    }

    const page = Math.max(1, parseInt(req.query.page, 10) || 1);
    const limit = Math.min(100, Math.max(1, parseInt(req.query.limit, 10) || 20));
    const skip = (page - 1) * limit;

    // Fetch all matching detections with populated metadata
    const detections = await CctvDetection.find(filter)
      .populate('video', 'originalName cameraSource recordedAt')
      .populate('associatedGvp', 'address severity location')
      .populate({
        path: 'complaint',
        select: 'status priority reviewStatus assignedWorker createdAt address',
        populate: { path: 'assignedWorker', select: 'name email phone' },
      })
      .sort({ timestampSeconds: 1 })
      .lean();

    // Group detections by incidentGroup (or fallback to synthetic group if missing)
    const groupsMap = new Map();
    for (const d of detections) {
      const gId = d.incidentGroup || `INC-${d.video?._id || d.video}-${d.category}-default`;
      if (!groupsMap.has(gId)) {
        groupsMap.set(gId, {
          groupId: gId,
          video: d.video,
          cameraSource: d.cameraSource,
          category: d.category,
          associatedGvp: d.associatedGvp,
          detectionCount: 0,
          peakConfidence: 0,
          startTimeSeconds: d.timestampSeconds,
          endTimeSeconds: d.timestampSeconds,
          snapshotPath: d.snapshotPath,
          reviewStatus: d.reviewStatus || 'UNDER_REVIEW',
          reviewedBy: d.reviewedBy,
          reviewedAt: d.reviewedAt,
          reviewNotes: d.reviewNotes,
          complaint: d.complaint,
          complaintStatus: d.complaintStatus || (d.complaint ? 'CREATED' : 'NONE'),
          createdAt: d.createdAt,
          frameDetections: [],
        });
      }

      const g = groupsMap.get(gId);
      g.detectionCount += 1;
      if (d.confidence > g.peakConfidence) {
        g.peakConfidence = d.confidence;
        if (d.snapshotPath) g.snapshotPath = d.snapshotPath;
      }
      g.startTimeSeconds = Math.min(g.startTimeSeconds, d.timestampSeconds);
      g.endTimeSeconds = Math.max(g.endTimeSeconds, d.timestampSeconds);
      // If any child is approved, mark the group approved; if child has complaint, use it
      if (d.complaint && !g.complaint) {
        g.complaint = d.complaint;
        g.complaintStatus = 'CREATED';
      }
      if (d.reviewStatus === 'APPROVED') {
        g.reviewStatus = 'APPROVED';
      } else if (d.reviewStatus === 'REJECTED' && g.reviewStatus !== 'APPROVED') {
        g.reviewStatus = 'REJECTED';
      }
      g.frameDetections.push({
        id: d._id.toString(),
        timestampSeconds: d.timestampSeconds,
        confidence: d.confidence,
        snapshotPath: d.snapshotPath,
        category: d.category,
        reviewStatus: d.reviewStatus,
      });
    }

    let incidentList = Array.from(groupsMap.values());

    // Filter by search query if provided
    if (req.query.search) {
      const q = req.query.search.toLowerCase();
      incidentList = incidentList.filter(
        (inc) =>
          inc.groupId.toLowerCase().includes(q) ||
          inc.cameraSource.toLowerCase().includes(q) ||
          inc.category.toLowerCase().includes(q) ||
          (inc.associatedGvp?.address && inc.associatedGvp.address.toLowerCase().includes(q))
      );
    }

    // Sort by latest createdAt
    incidentList.sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt));

    const total = incidentList.length;
    const paginated = incidentList.slice(skip, skip + limit);

    res.status(200).json({
      success: true,
      count: paginated.length,
      total,
      page,
      totalPages: Math.ceil(total / limit) || 1,
      data: paginated,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get detailed incident by groupId
// @route   GET /api/cctv/incidents/:groupId
// @access  Private (Admin only)
const getIncidentById = async (req, res, next) => {
  try {
    const { groupId } = req.params;

    let detections = await CctvDetection.find({ incidentGroup: groupId })
      .populate('video', 'originalName cameraSource recordedAt durationSeconds storagePath')
      .populate('associatedGvp', 'address severity location')
      .populate({
        path: 'complaint',
        select: 'status priority reviewStatus assignedWorker createdAt address location imageUrl description',
        populate: { path: 'assignedWorker', select: 'name email phone' },
      })
      .sort({ timestampSeconds: 1 })
      .lean();

    if (!detections || detections.length === 0) {
      if (groupId.startsWith('INC-') && groupId.endsWith('-default')) {
        const parts = groupId.split('-');
        if (parts.length >= 4) {
          const videoId = parts[1];
          const category = parts[2];
          const criteria = {
            video: videoId,
            category: category,
            $or: [{ incidentGroup: { $exists: false } }, { incidentGroup: null }, { incidentGroup: '' }, { incidentGroup: groupId }],
          };
          await CctvDetection.updateMany(criteria, { $set: { incidentGroup: groupId } });
          detections = await CctvDetection.find({ incidentGroup: groupId })
            .populate('video', 'originalName cameraSource recordedAt durationSeconds storagePath')
            .populate('associatedGvp', 'address severity location')
            .populate({
              path: 'complaint',
              select: 'status priority reviewStatus assignedWorker createdAt address location imageUrl description',
              populate: { path: 'assignedWorker', select: 'name email phone' },
            })
            .sort({ timestampSeconds: 1 })
            .lean();
        }
      }
    }

    if (!detections || detections.length === 0) {
      return res.status(404).json({ success: false, error: 'Incident group not found' });
    }

    const first = detections[0];
    const peakDetection = detections.reduce(
      (max, cur) => (cur.confidence > max.confidence ? cur : max),
      first
    );

    const linkedComplaint = detections.find((d) => d.complaint)?.complaint || null;

    const incidentDetail = {
      groupId,
      video: first.video,
      cameraSource: first.cameraSource,
      category: peakDetection.category,
      associatedGvp: first.associatedGvp,
      detectionCount: detections.length,
      peakConfidence: peakDetection.confidence,
      startTimeSeconds: detections[0].timestampSeconds,
      endTimeSeconds: detections[detections.length - 1].timestampSeconds,
      snapshotPath: peakDetection.snapshotPath || first.snapshotPath,
      reviewStatus: detections.some((d) => d.reviewStatus === 'APPROVED')
        ? 'APPROVED'
        : detections.every((d) => d.reviewStatus === 'REJECTED')
        ? 'REJECTED'
        : 'UNDER_REVIEW',
      reviewedBy: peakDetection.reviewedBy,
      reviewedAt: peakDetection.reviewedAt,
      reviewNotes: peakDetection.reviewNotes,
      complaint: linkedComplaint,
      complaintStatus: linkedComplaint ? 'CREATED' : first.complaintStatus || 'NONE',
      createdAt: first.createdAt,
      detections: detections.map((d) => ({
        ...d,
        id: d._id.toString(),
      })),
    };

    res.status(200).json({
      success: true,
      data: incidentDetail,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Review an entire grouped incident (Approve & Link or Dismiss)
// @route   PATCH /api/cctv/incidents/:groupId/review
// @access  Private (Admin only)
const reviewIncident = async (req, res, next) => {
  try {
    const { groupId } = req.params;
    const { reviewStatus, reviewNotes, createComplaint, location, priority } = req.body;

    if (!['APPROVED', 'REJECTED', 'UNDER_REVIEW'].includes(reviewStatus)) {
      return res.status(400).json({ success: false, error: 'Invalid reviewStatus value' });
    }

    let detections = await CctvDetection.find({ incidentGroup: groupId });
    if (!detections || detections.length === 0) {
      if (groupId.startsWith('INC-') && groupId.endsWith('-default')) {
        const parts = groupId.split('-');
        if (parts.length >= 4) {
          const videoId = parts[1];
          const category = parts[2];
          const criteria = {
            video: videoId,
            category: category,
            $or: [{ incidentGroup: { $exists: false } }, { incidentGroup: null }, { incidentGroup: '' }, { incidentGroup: groupId }],
          };
          await CctvDetection.updateMany(criteria, { $set: { incidentGroup: groupId } });
          detections = await CctvDetection.find({ incidentGroup: groupId });
        }
      }
    }

    if (!detections || detections.length === 0) {
      return res.status(404).json({ success: false, error: 'Incident group not found' });
    }

    const first = detections[0];
    const peakDetection = detections.reduce(
      (max, cur) => (cur.confidence > max.confidence ? cur : max),
      first
    );

    let linkedComplaint = null;

    // Check if any detection in group already has a linked complaint
    const preExisting = detections.find((d) => d.complaint);
    if (preExisting && preExisting.complaint) {
      linkedComplaint = await Complaint.findById(preExisting.complaint);
    }

    if (reviewStatus === 'APPROVED') {
      const shouldCreate = createComplaint !== false; // defaults to true for approved

      if (shouldCreate && !linkedComplaint) {
        const video = await CctvVideo.findById(first.video);
        if (video) {
          linkedComplaint = await CctvJobService.safeCreateDraftComplaint({
            video,
            detection: peakDetection,
            category: peakDetection.category,
            confidence: peakDetection.confidence,
            snapshotUrl: peakDetection.snapshotPath,
            customLocation: location,
            reviewerId: req.user.id,
            isApproved: true,
          });
        }
      }

      // Update all child detections in group atomically
      const updatePayload = {
        reviewStatus: 'APPROVED',
        reviewedBy: req.user.id,
        reviewedAt: new Date(),
      };
      if (reviewNotes !== undefined) updatePayload.reviewNotes = reviewNotes;
      if (linkedComplaint) {
        updatePayload.complaint = linkedComplaint._id;
        updatePayload.complaintStatus = 'CREATED';
      }

      await CctvDetection.updateMany({ incidentGroup: groupId }, { $set: updatePayload });

      if (linkedComplaint && priority) {
        const titleCasePriority = priority.charAt(0).toUpperCase() + priority.slice(1).toLowerCase();
        if (['Low', 'Medium', 'High', 'Urgent'].includes(titleCasePriority)) {
          linkedComplaint.priority = titleCasePriority;
          await linkedComplaint.save();
        }
      }
    } else if (reviewStatus === 'REJECTED') {
      await CctvDetection.updateMany(
        { incidentGroup: groupId },
        {
          $set: {
            reviewStatus: 'REJECTED',
            complaintStatus: 'REJECTED',
            reviewedBy: req.user.id,
            reviewedAt: new Date(),
            reviewNotes: reviewNotes || 'Dismissed by Admin',
          },
        }
      );
    } else {
      await CctvDetection.updateMany(
        { incidentGroup: groupId },
        {
          $set: {
            reviewStatus: 'UNDER_REVIEW',
            reviewNotes: reviewNotes || null,
          },
        }
      );
    }

    res.status(200).json({
      success: true,
      message: `Incident group ${groupId} successfully marked as ${reviewStatus}`,
      data: {
        groupId,
        reviewStatus,
        complaint: linkedComplaint,
      },
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Review a single detection
// @route   PATCH /api/cctv/detections/:id/review
// @access  Private (Admin only)
const reviewDetection = async (req, res, next) => {
  try {
    const { reviewStatus, reviewNotes, createComplaint, location, priority } = req.body;

    if (!['APPROVED', 'REJECTED', 'UNDER_REVIEW'].includes(reviewStatus)) {
      return res.status(400).json({ success: false, error: 'Invalid reviewStatus value' });
    }

    const detection = await CctvDetection.findById(req.params.id);
    if (!detection) {
      return res.status(404).json({ success: false, error: 'Detection not found' });
    }

    detection.reviewStatus = reviewStatus;
    detection.reviewedBy = req.user.id;
    detection.reviewedAt = new Date();
    if (reviewNotes !== undefined) {
      detection.reviewNotes = reviewNotes;
    }

    let linkedComplaint = null;
    if (detection.complaint) {
      linkedComplaint = await Complaint.findById(detection.complaint);
    }

    // If Admin explicitly requests creating a complaint upon approval
    if (reviewStatus === 'APPROVED' && (createComplaint || !detection.complaint)) {
      if (!linkedComplaint) {
        const video = await CctvVideo.findById(detection.video);
        if (video) {
          linkedComplaint = await CctvJobService.safeCreateDraftComplaint({
            video,
            detection,
            category: detection.category,
            confidence: detection.confidence,
            snapshotUrl: detection.snapshotPath,
            customLocation: location,
            reviewerId: req.user.id,
            isApproved: true,
          });

          if (linkedComplaint) {
            detection.complaint = linkedComplaint._id;
            detection.complaintStatus = 'CREATED';
          }
        }
      }
    } else if (reviewStatus === 'REJECTED') {
      detection.complaintStatus = 'REJECTED';
    }

    await detection.save();

    // If detection belongs to an incident group, sync status across siblings
    if (detection.incidentGroup) {
      const syncUpdate = {
        reviewStatus,
        reviewedBy: req.user.id,
        reviewedAt: new Date(),
      };
      if (linkedComplaint) {
        syncUpdate.complaint = linkedComplaint._id;
        syncUpdate.complaintStatus = 'CREATED';
      }
      await CctvDetection.updateMany(
        { incidentGroup: detection.incidentGroup, video: detection.video },
        { $set: syncUpdate }
      );
    }

    res.status(200).json({
      success: true,
      data: detection,
      complaint: linkedComplaint,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get truthful CCTV summary metrics
// @route   GET /api/cctv/stats
// @access  Private (Admin only)
const getCctvStats = async (req, res, next) => {
  try {
    const totalVideos = await CctvVideo.countDocuments({});
    const processedVideos = await CctvVideo.countDocuments({ status: 'completed' });
    const processingFailures = await CctvVideo.countDocuments({ status: 'failed' });

    const detectedIncidents = await CctvDetection.countDocuments({});
    const garbageAccumulation = await CctvDetection.countDocuments({ category: 'garbage_accumulation' });
    const potentialDumping = await CctvDetection.countDocuments({ category: 'potential_dumping' });

    const complaintsGenerated = await CctvDetection.countDocuments({
      complaintStatus: { $in: ['DRAFT', 'CREATED'] },
    });

    res.status(200).json({
      success: true,
      data: {
        totalVideos,
        processedVideos,
        detectedIncidents,
        processingFailures,
        garbageAccumulation,
        potentialDumping,
        complaintsGenerated,
      },
    });
  } catch (error) {
    next(error);
  }
};

module.exports = {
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
};
