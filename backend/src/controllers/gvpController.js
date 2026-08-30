const GVP = require('../models/GVP');
const Complaint = require('../models/Complaint');
const User = require('../models/User');
const SystemConfig = require('../models/SystemConfig');

// ─── Config — read from env or use defaults ──────────────────────────
const GVP_DETECTION_THRESHOLD = parseInt(process.env.GVP_DETECTION_THRESHOLD || '5', 10);
const GVP_DETECTION_RADIUS_METERS = parseInt(process.env.GVP_DETECTION_RADIUS_METERS || '200', 10);
const GVP_DETECTION_TIME_DAYS = parseInt(process.env.GVP_DETECTION_TIME_DAYS || '30', 10);

// @desc    Run GVP detection — find clusters of complaints and create recommended GVPs
// @route   POST /api/gvp/detect
// @access  Private (Admin only)
const detectGVPs = async (req, res, next) => {
  try {
    if (req.user.role !== 'admin') {
      return res.status(403).json({ success: false, error: 'Only admins can trigger GVP detection' });
    }

    const cutoffDate = new Date();
    cutoffDate.setDate(cutoffDate.getDate() - GVP_DETECTION_TIME_DAYS);

    const complaints = await Complaint.find({
      createdAt: { $gte: cutoffDate },
      status: { $ne: 'Resolved' },
    });

    if (complaints.length === 0) {
      return res.status(200).json({
        success: true,
        message: 'No recent complaints to analyse',
        detected: 0,
        data: [],
      });
    }

    const newGVPs = [];
    const processedComplaintIds = new Set();

    for (const complaint of complaints) {
      if (processedComplaintIds.has(complaint._id.toString())) continue;

      const nearbyComplaints = await Complaint.find({
        _id: { $ne: complaint._id },
        createdAt: { $gte: cutoffDate },
        location: {
          $nearSphere: {
            $geometry: complaint.location,
            $maxDistance: GVP_DETECTION_RADIUS_METERS,
          },
        },
      });

      const cluster = [complaint, ...nearbyComplaints];

      if (cluster.length >= GVP_DETECTION_THRESHOLD) {
        const clusterIds = cluster.map((c) => c._id.toString());

        const existingGVP = await GVP.findOne({
          status: { $in: ['recommended', 'active'] },
          location: {
            $nearSphere: {
              $geometry: complaint.location,
              $maxDistance: GVP_DETECTION_RADIUS_METERS,
            },
          },
        });

        if (!existingGVP) {
          const avgLng = cluster.reduce((sum, c) => sum + c.location.coordinates[0], 0) / cluster.length;
          const avgLat = cluster.reduce((sum, c) => sum + c.location.coordinates[1], 0) / cluster.length;

          let severity = 'Medium';
          if (cluster.length >= GVP_DETECTION_THRESHOLD * 3) severity = 'Critical';
          else if (cluster.length >= GVP_DETECTION_THRESHOLD * 2) severity = 'High';
          else if (cluster.length >= GVP_DETECTION_THRESHOLD) severity = 'Medium';

          const gvp = await GVP.create({
            location: {
              type: 'Point',
              coordinates: [avgLng, avgLat],
            },
            address: `Auto-detected cluster (${cluster.length} complaints)`,
            status: 'recommended',
            severity,
            sourceComplaints: cluster.map((c) => c._id),
            complaintCount: cluster.length,
          });

          newGVPs.push(gvp);
        }

        clusterIds.forEach((id) => processedComplaintIds.add(id));
      }
    }

    res.status(200).json({
      success: true,
      message: `Detection complete. ${newGVPs.length} new GVP(s) recommended.`,
      detected: newGVPs.length,
      config: {
        threshold: GVP_DETECTION_THRESHOLD,
        radiusMeters: GVP_DETECTION_RADIUS_METERS,
        timeDays: GVP_DETECTION_TIME_DAYS,
      },
      data: newGVPs,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get all GVPs (filterable by status or workerId for Admin, enriched with workProgress)
// @route   GET /api/gvp
// @access  Private
const getGVPs = async (req, res, next) => {
  try {
    let query = {};

    if (req.user.role === 'worker') {
      // Worker MUST see ONLY GVPs assigned to them (derived from JWT)
      query.assignedWorker = req.user.id;
    } else if (req.user.role === 'citizen') {
      query.status = 'active';
    } else if (req.user.role === 'admin') {
      if (req.query.workerId) {
        query.assignedWorker = req.query.workerId;
      }
    }

    if (req.query.status) {
      query.status = req.query.status;
    }

    const gvps = await GVP.find(query)
      .populate('assignedWorker', 'name email phone')
      .populate('reviewedBy', 'name email')
      .populate({
        path: 'sourceComplaints',
        populate: { path: 'citizen', select: 'name phone email' },
      })
      .sort({ createdAt: -1 });

    const gvpsWithProgress = await Promise.all(
      gvps.map(async (gvp) => {
        let complaints = [];
        if (gvp.sourceComplaints && gvp.sourceComplaints.length > 0) {
          complaints = await Complaint.find({ _id: { $in: gvp.sourceComplaints } }).select('status');
        } else if (gvp.location && gvp.location.coordinates) {
          try {
            complaints = await Complaint.find({
              location: {
                $nearSphere: {
                  $geometry: gvp.location,
                  $maxDistance: 2000,
                },
              },
            }).select('status');
          } catch (geoErr) {
            complaints = [];
          }
        }

        const resolved = complaints.filter((c) => c.status === 'Resolved').length;
        const inProgress = complaints.filter((c) => ['In Progress', 'Cleaning', 'Assigned'].includes(c.status)).length;
        const pending = complaints.filter((c) => ['Submitted', 'Pending'].includes(c.status)).length;
        const total = Math.max(gvp.complaintCount || 0, complaints.length);
        const percentage = total > 0 ? Math.round((resolved / total) * 100) : 0;

        const obj = gvp.toObject();
        obj.id = gvp._id.toString();
        obj.workProgress = {
          total,
          resolved,
          pending,
          inProgress,
          percentage,
        };
        return obj;
      })
    );

    res.status(200).json({
      success: true,
      count: gvpsWithProgress.length,
      data: gvpsWithProgress,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get detailed GVP work progress and complaint breakdown
// @route   GET /api/gvp/:id/work-progress
// @access  Private (Worker & Admin)
const getGVPWorkProgress = async (req, res, next) => {
  try {
    const gvp = await GVP.findById(req.params.id)
      .populate('assignedWorker', 'name email phone')
      .populate('assignedBy', 'name email')
      .populate('reviewedBy', 'name email');

    if (!gvp) {
      return res.status(404).json({ success: false, error: 'GVP not found' });
    }

    // Security check: Worker can ONLY view progress for GVP assigned to them
    if (req.user.role === 'worker') {
      if (!gvp.assignedWorker || gvp.assignedWorker._id.toString() !== req.user.id) {
        return res.status(403).json({ success: false, error: 'Not authorized to view work progress for this GVP' });
      }
    }

    // Fetch complaints: either from sourceComplaints array or nearby/assigned complaints
    let complaints = [];
    if (gvp.sourceComplaints && gvp.sourceComplaints.length > 0) {
      complaints = await Complaint.find({ _id: { $in: gvp.sourceComplaints } })
        .populate('citizen', 'name email phone')
        .populate('assignedWorker', 'name email phone')
        .sort({ createdAt: -1 });
    } else if (gvp.location && gvp.location.coordinates) {
      complaints = await Complaint.find({
        location: {
          $nearSphere: {
            $geometry: gvp.location,
            $maxDistance: 2000, // 2km radius
          },
        },
      })
        .populate('citizen', 'name email phone')
        .populate('assignedWorker', 'name email phone')
        .sort({ createdAt: -1 });
    }

    const resolved = complaints.filter((c) => c.status === 'Resolved').length;
    const inProgress = complaints.filter((c) => ['In Progress', 'Cleaning', 'Assigned'].includes(c.status)).length;
    const pending = complaints.filter((c) => ['Submitted', 'Pending'].includes(c.status)).length;
    const total = Math.max(gvp.complaintCount || 0, complaints.length);
    const percentage = total > 0 ? Math.round((resolved / total) * 100) : 0;

    res.status(200).json({
      success: true,
      data: {
        gvp: {
          id: gvp._id.toString(),
          _id: gvp._id,
          address: gvp.address,
          status: gvp.status,
          severity: gvp.severity,
          complaintCount: gvp.complaintCount,
          location: gvp.location,
          assignedWorker: gvp.assignedWorker,
          assignedBy: gvp.assignedBy,
          assignedAt: gvp.assignedAt,
          assignmentSource: gvp.assignmentSource,
        },
        progress: {
          total,
          resolved,
          pending,
          inProgress,
          percentage,
        },
        complaints: complaints.map((c) => ({
          id: c._id.toString(),
          _id: c._id,
          category: c.category,
          description: c.description,
          status: c.status,
          priority: c.priority,
          address: c.address,
          location: c.location,
          imageUrl: c.imageUrl,
          createdAt: c.createdAt,
          citizen: c.citizen
            ? {
                id: c.citizen._id.toString(),
                _id: c.citizen._id,
                name: c.citizen.name || 'Citizen',
                email: c.citizen.email || '',
                phone: c.citizen.phone || '+91 98765 43210',
              }
            : null,
        })),
      },
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get available unassigned active GVPs
// @route   GET /api/gvp/available
// @access  Private (Worker & Admin)
const getAvailableGVPs = async (req, res, next) => {
  try {
    const gvps = await GVP.find({
      status: 'active',
      assignedWorker: null,
    })
      .populate('reviewedBy', 'name email')
      .populate('sourceComplaints')
      .sort({ createdAt: -1 });

    res.status(200).json({
      success: true,
      count: gvps.length,
      data: gvps,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get single GVP by ID
// @route   GET /api/gvp/:id
// @access  Private
const getGVPById = async (req, res, next) => {
  try {
    const gvp = await GVP.findById(req.params.id)
      .populate('assignedWorker', 'name email phone')
      .populate('reviewedBy', 'name email')
      .populate({
        path: 'sourceComplaints',
        populate: { path: 'citizen', select: 'name phone email' },
      });

    if (!gvp) {
      return res.status(404).json({ success: false, error: 'GVP not found' });
    }

    res.status(200).json({ success: true, data: gvp });
  } catch (error) {
    next(error);
  }
};

// @desc    Accept a recommended GVP → active
// @route   PUT /api/gvp/:id/accept
// @access  Private (Admin only)
const acceptGVP = async (req, res, next) => {
  try {
    if (req.user.role !== 'admin') {
      return res.status(403).json({ success: false, error: 'Only admins can accept GVPs' });
    }

    const gvp = await GVP.findById(req.params.id);
    if (!gvp) {
      return res.status(404).json({ success: false, error: 'GVP not found' });
    }

    if (gvp.status !== 'recommended') {
      return res.status(400).json({
        success: false,
        error: `Cannot accept a GVP with status "${gvp.status}". Only recommended GVPs can be accepted.`,
      });
    }

    gvp.status = 'active';
    gvp.reviewedBy = req.user.id;
    gvp.reviewedAt = new Date();
    if (req.body.notes) gvp.notes = req.body.notes;

    await gvp.save();

    const populated = await GVP.findById(gvp._id)
      .populate('assignedWorker', 'name email')
      .populate('reviewedBy', 'name email');

    res.status(200).json({ success: true, data: populated });
  } catch (error) {
    next(error);
  }
};

// @desc    Reject a recommended GVP
// @route   PUT /api/gvp/:id/reject
// @access  Private (Admin only)
const rejectGVP = async (req, res, next) => {
  try {
    if (req.user.role !== 'admin') {
      return res.status(403).json({ success: false, error: 'Only admins can reject GVPs' });
    }

    const gvp = await GVP.findById(req.params.id);
    if (!gvp) {
      return res.status(404).json({ success: false, error: 'GVP not found' });
    }

    if (gvp.status !== 'recommended') {
      return res.status(400).json({
        success: false,
        error: `Cannot reject a GVP with status "${gvp.status}". Only recommended GVPs can be rejected.`,
      });
    }

    gvp.status = 'rejected';
    gvp.reviewedBy = req.user.id;
    gvp.reviewedAt = new Date();
    if (req.body.notes) gvp.notes = req.body.notes;

    await gvp.save();

    res.status(200).json({ success: true, data: gvp });
  } catch (error) {
    next(error);
  }
};

// @desc    Assign a worker to a GVP (Admin Officer Manual Assignment)
// @route   PUT /api/gvp/:id/assign
// @access  Private (Admin only)
const assignWorkerToGVP = async (req, res, next) => {
  try {
    if (req.user.role !== 'admin') {
      return res.status(403).json({ success: false, error: 'Only admins can assign workers to GVPs' });
    }

    const { workerId } = req.body;
    if (!workerId) {
      return res.status(400).json({ success: false, error: 'Please provide a workerId' });
    }

    const worker = await User.findById(workerId);
    if (!worker || worker.role !== 'worker') {
      return res.status(400).json({ success: false, error: 'Invalid worker ID' });
    }

    const gvp = await GVP.findById(req.params.id);
    if (!gvp) {
      return res.status(404).json({ success: false, error: 'GVP not found' });
    }

    if (gvp.status !== 'active') {
      return res.status(400).json({
        success: false,
        error: 'Only active GVPs can be assigned to workers',
      });
    }

    const isReassignmentToSameWorker = gvp.assignedWorker && gvp.assignedWorker.toString() === workerId.toString();

    if (!isReassignmentToSameWorker) {
      const config = await SystemConfig.getConfig();
      const activeComplaintsCount = await Complaint.countDocuments({
        assignedWorker: workerId,
        status: { $ne: 'Resolved' },
      });
      const activeGvpsCount = await GVP.countDocuments({
        assignedWorker: workerId,
        status: { $ne: 'resolved' },
        _id: { $ne: gvp._id },
      });
      const totalActiveTasks = activeComplaintsCount + activeGvpsCount;

      if (totalActiveTasks >= config.maxActiveTasksPerWorker) {
        return res.status(400).json({
          success: false,
          error: `Worker capacity reached. Worker already has ${totalActiveTasks} active tasks (max limit: ${config.maxActiveTasksPerWorker}).`,
        });
      }
    }

    const isReassignment = Boolean(gvp.assignedWorker);
    const action = isReassignment ? 'REASSIGNED' : 'ASSIGNED';

    gvp.assignedWorker = workerId;
    gvp.assignedBy = req.user.id;
    gvp.assignedAt = new Date();
    gvp.assignmentSource = 'OFFICER';
    gvp.assignmentHistory.push({
      worker: workerId,
      assignedBy: req.user.id,
      source: 'OFFICER',
      assignedAt: new Date(),
      action,
    });

    await gvp.save();

    const populated = await GVP.findById(gvp._id)
      .populate('assignedWorker', 'name email')
      .populate('reviewedBy', 'name email');

    res.status(200).json({ success: true, data: populated });
  } catch (error) {
    next(error);
  }
};

// @desc    Worker self-claim an unassigned active GVP (Atomic)
// @route   POST /api/gvp/:id/claim
// @access  Private (Worker only)
const claimGVP = async (req, res, next) => {
  try {
    if (req.user.role !== 'worker') {
      return res.status(403).json({ success: false, error: 'Only workers can self-claim GVPs' });
    }

    const worker = await User.findById(req.user.id);
    if (!worker || worker.isActive === false) {
      return res.status(403).json({ success: false, error: 'Account is deactivated' });
    }

    if (worker.dutyStatus === 'OFF_DUTY') {
      return res.status(400).json({
        success: false,
        error: 'You are currently OFF DUTY. Switch to ON DUTY to claim tasks.',
      });
    }

    const config = await SystemConfig.getConfig();
    if (!config.allowWorkerSelfAssignment) {
      return res.status(403).json({
        success: false,
        error: 'Worker self-assignment is currently disabled by Admin.',
      });
    }

    const activeComplaintsCount = await Complaint.countDocuments({
      assignedWorker: req.user.id,
      status: { $ne: 'Resolved' },
    });
    const activeGvpsCount = await GVP.countDocuments({
      assignedWorker: req.user.id,
      status: { $ne: 'resolved' },
    });
    const totalActiveTasks = activeComplaintsCount + activeGvpsCount;

    if (totalActiveTasks >= config.maxActiveTasksPerWorker) {
      return res.status(400).json({
        success: false,
        error: `Worker capacity reached. You have reached your active task limit (${config.maxActiveTasksPerWorker}). Complete an existing task before claiming another.`,
      });
    }

    const updatedGVP = await GVP.findOneAndUpdate(
      { _id: req.params.id, status: 'active', assignedWorker: null },
      {
        $set: {
          assignedWorker: req.user.id,
          assignedBy: req.user.id,
          assignedAt: new Date(),
          assignmentSource: 'WORKER_SELF',
        },
        $push: {
          assignmentHistory: {
            worker: req.user.id,
            assignedBy: req.user.id,
            source: 'WORKER_SELF',
            assignedAt: new Date(),
            action: 'SELF_CLAIMED',
          },
        },
      },
      { new: true }
    )
      .populate('assignedWorker', 'name email')
      .populate('reviewedBy', 'name email');

    if (!updatedGVP) {
      return res.status(409).json({
        success: false,
        error: 'This GVP task was already claimed by another worker or is no longer available.',
      });
    }

    res.status(200).json({
      success: true,
      message: 'GVP task claimed successfully.',
      data: updatedGVP,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get GVP detection config
// @route   GET /api/gvp/config
// @access  Private (Admin only)
const getGVPConfig = async (req, res, next) => {
  try {
    if (req.user.role !== 'admin') {
      return res.status(403).json({ success: false, error: 'Only admins can view GVP config' });
    }

    res.status(200).json({
      success: true,
      config: {
        threshold: GVP_DETECTION_THRESHOLD,
        radiusMeters: GVP_DETECTION_RADIUS_METERS,
        timeDays: GVP_DETECTION_TIME_DAYS,
      },
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Worker release/cancel assigned GVP
// @route   POST /api/gvp/:id/release
// @access  Private (Worker only)
const releaseGVP = async (req, res, next) => {
  try {
    if (req.user.role !== 'worker') {
      return res.status(403).json({ success: false, error: 'Only workers can release GVP assignments' });
    }

    const { reason, details } = req.body;

    if (!reason || typeof reason !== 'string' || !reason.trim()) {
      return res.status(400).json({ success: false, error: 'Please provide a reason for releasing this GVP assignment' });
    }

    const gvp = await GVP.findById(req.params.id);

    if (!gvp) {
      return res.status(404).json({ success: false, error: 'GVP not found' });
    }

    // Ownership check: task must be assigned to current worker
    if (!gvp.assignedWorker || gvp.assignedWorker.toString() !== req.user.id) {
      return res.status(403).json({ success: false, error: 'Not authorized to release this GVP' });
    }

    // Status check: cannot release resolved GVP
    if (gvp.status === 'resolved') {
      return res.status(409).json({ success: false, error: 'Cannot release an already resolved GVP task' });
    }

    const previousStatus = gvp.status;
    const releasedAt = new Date();

    gvp.assignedWorker = null;
    gvp.status = 'active';
    gvp.assignedBy = null;
    gvp.assignedAt = null;
    gvp.assignmentSource = 'WORKER_RELEASE';
    gvp.assignmentHistory.push({
      worker: req.user.id,
      assignedBy: req.user.id,
      source: 'WORKER_RELEASE',
      action: 'RELEASED',
      assignedAt: releasedAt,
      releasedAt,
      reason: reason.trim(),
      details: details ? details.trim() : '',
      previousStatus,
      currentStatus: 'active',
    });

    await gvp.save();

    const updatedGVP = await GVP.findById(gvp._id)
      .populate('assignedWorker', 'name email phone')
      .populate('reviewedBy', 'name email');

    res.status(200).json({
      success: true,
      message: 'GVP assignment released successfully',
      data: updatedGVP,
    });
  } catch (error) {
    next(error);
  }
};

module.exports = {
  detectGVPs,
  getGVPs,
  getGVPWorkProgress,
  getAvailableGVPs,
  getGVPById,
  acceptGVP,
  rejectGVP,
  assignWorkerToGVP,
  claimGVP,
  getGVPConfig,
  releaseGVP,
};
