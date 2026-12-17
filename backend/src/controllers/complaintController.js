const Complaint = require('../models/Complaint');
const User = require('../models/User');
const SystemConfig = require('../models/SystemConfig');
const GVP = require('../models/GVP');
const { postToAi, formatAiError } = require('../config/aiClient');

// Helper haversine distance calculation in kilometers
function getHaversineDistanceKm(lat1, lon1, lat2, lon2) {
  const R = 6371; // Earth radius in km
  const dLat = (lat2 - lat1) * (Math.PI / 180);
  const dLon = (lon2 - lon1) * (Math.PI / 180);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(lat1 * (Math.PI / 180)) * Math.cos(lat2 * (Math.PI / 180)) * Math.sin(dLon / 2) * Math.sin(dLon / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return Math.round(R * c * 10) / 10;
}

// @desc    Create a new complaint
// @route   POST /api/complaints
// @access  Private (Citizen only)
const createComplaint = async (req, res, next) => {
  try {
    if (req.user.role !== 'citizen') {
      return res.status(403).json({ success: false, error: 'Only citizens can register complaints' });
    }

    const { category, description, latitude, longitude, address } = req.body;

    if (!category || !description || !latitude || !longitude) {
      return res.status(400).json({ success: false, error: 'Please provide all required fields' });
    }

    let imageUrl = '';
    if (req.file) {
      imageUrl = req.file.path.replace(/\\/g, '/');
      if (!imageUrl.startsWith('http')) {
        imageUrl = `/uploads/${req.file.filename}`;
      }
    } else {
      return res.status(400).json({ success: false, error: 'Please provide an image' });
    }

    let parsedAiAnalysis;
    if (req.body.aiAnalysis) {
      try {
        const rawAi = typeof req.body.aiAnalysis === 'string'
          ? JSON.parse(req.body.aiAnalysis)
          : req.body.aiAnalysis;
        if (rawAi && typeof rawAi === 'object') {
          parsedAiAnalysis = {
            wasteIdentified: rawAi.waste_identified ?? rawAi.wasteIdentified ?? null,
            garbageType: rawAi.garbage_type || rawAi.garbageType || '',
            cleanlinessAssessment: rawAi.cleanliness_assessment || rawAi.cleanlinessAssessment || '',
            severity: rawAi.severity || '',
            suggestedAction: rawAi.suggested_action || rawAi.suggestedAction || '',
            confidence: rawAi.confidence ?? null,
            unclear: Boolean(rawAi.unclear),
            modelUsed: rawAi.model_used || rawAi.modelUsed || '',
          };
        }
      } catch (_) {
        // Ignore malformed optional AI metadata so complaint creation never fails
      }
    }

    const complaint = await Complaint.create({
      citizen: req.user.id,
      category,
      description,
      address: address || '',
      location: {
        type: 'Point',
        coordinates: [parseFloat(longitude), parseFloat(latitude)],
      },
      imageUrl,
      ...(parsedAiAnalysis ? { aiAnalysis: parsedAiAnalysis } : {}),
    });

    res.status(201).json({
      success: true,
      data: complaint,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get complaints
// @route   GET /api/complaints
// @access  Private
const getComplaints = async (req, res, next) => {
  try {
    let query = {};

    if (req.user.role === 'citizen') {
      query.citizen = req.user.id;
    } else if (req.user.role === 'worker') {
      // Worker MUST see ONLY complaints assigned to them (derived from JWT)
      query.assignedWorker = req.user.id;
    } else if (req.user.role === 'admin') {
      if (req.query.workerId) {
        query.assignedWorker = req.query.workerId;
      }
      if (req.query.citizenId) {
        query.citizen = req.query.citizenId;
      }
    }

    if (req.query.status) {
      query.status = req.query.status;
    }

    if (req.query.sourceType) {
      query.sourceType = req.query.sourceType;
    }

    const complaints = await Complaint.find(query)
      .populate('citizen', 'name email phone')
      .populate('assignedWorker', 'name email phone')
      .populate('assignedBy', 'name email')
      .populate('cctvDetection', 'cameraSource category confidence timestampSeconds snapshotPath incidentGroup reviewStatus')
      .sort({ createdAt: -1 });

    res.status(200).json({
      success: true,
      count: complaints.length,
      data: complaints,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get available unassigned complaints for worker self-assignment
// @route   GET /api/complaints/available
// @access  Private (Worker & Admin)
const getAvailableComplaints = async (req, res, next) => {
  try {
    const { category, priority, lat, lng, sort } = req.query;

    const query = {
      assignedWorker: null,
      status: { $ne: 'Resolved' },
      $or: [
        { sourceType: { $ne: 'CCTV' } },
        { sourceType: 'CCTV', reviewStatus: 'APPROVED' },
      ],
    };

    if (category) query.category = category;
    if (priority) query.priority = priority;

    let complaints = await Complaint.find(query)
      .populate('citizen', 'name email phone')
      .sort({ createdAt: -1 })
      .lean();

    const workerLat = parseFloat(lat);
    const workerLng = parseFloat(lng);
    const hasWorkerCoords = !isNaN(workerLat) && !isNaN(workerLng);

    complaints = complaints.map((c) => {
      let distanceKm = null;
      if (hasWorkerCoords && c.location && c.location.coordinates && c.location.coordinates.length === 2) {
        const cLng = c.location.coordinates[0];
        const cLat = c.location.coordinates[1];
        distanceKm = getHaversineDistanceKm(workerLat, workerLng, cLat, cLng);
      }
      return {
        ...c,
        id: c._id.toString(),
        distanceKm,
      };
    });

    if (hasWorkerCoords && sort === 'distance') {
      complaints.sort((a, b) => (a.distanceKm ?? 9999) - (b.distanceKm ?? 9999));
    }

    res.status(200).json({
      success: true,
      count: complaints.length,
      data: complaints,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get single complaint
// @route   GET /api/complaints/:id
// @access  Private
const getComplaintById = async (req, res, next) => {
  try {
    const complaint = await Complaint.findById(req.params.id)
      .populate('citizen', 'name email phone')
      .populate('assignedWorker', 'name email')
      .populate('assignedBy', 'name email')
      .populate('cctvDetection', 'cameraSource category confidence timestampSeconds snapshotPath incidentGroup reviewStatus');

    if (!complaint) {
      return res.status(404).json({ success: false, error: 'Complaint not found' });
    }

    if (req.user.role === 'citizen' && complaint.citizen._id.toString() !== req.user.id) {
      return res.status(403).json({ success: false, error: 'Not authorized to access this complaint' });
    }

    if (
      req.user.role === 'worker' &&
      complaint.assignedWorker &&
      complaint.assignedWorker._id.toString() !== req.user.id
    ) {
      return res.status(403).json({ success: false, error: 'Not authorized to access this complaint' });
    }

    res.status(200).json({
      success: true,
      data: complaint,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Update complaint status
// @route   PUT /api/complaints/:id/status
// @access  Private (Worker/Admin)
const updateComplaintStatus = async (req, res, next) => {
  try {
    const { status } = req.body;

    if (!status) {
      return res.status(400).json({ success: false, error: 'Please provide a status' });
    }

    let complaint = await Complaint.findById(req.params.id);

    if (!complaint) {
      return res.status(404).json({ success: false, error: 'Complaint not found' });
    }

    if (req.user.role === 'worker') {
      if (!complaint.assignedWorker || complaint.assignedWorker.toString() !== req.user.id) {
        return res.status(403).json({ success: false, error: 'Not authorized to update this complaint' });
      }
    } else if (req.user.role !== 'admin') {
      return res.status(403).json({ success: false, error: 'Not authorized to update status' });
    }

    complaint.status = status;
    await complaint.save();

    res.status(200).json({
      success: true,
      data: complaint,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Assign worker to complaint (Admin / Officer Manual Assignment)
// @route   PUT /api/complaints/:id/assign
// @access  Private (Admin only)
const assignWorker = async (req, res, next) => {
  try {
    if (req.user.role !== 'admin') {
      return res.status(403).json({ success: false, error: 'Only admins can assign workers' });
    }

    const { workerId } = req.body;

    if (!workerId) {
      return res.status(400).json({ success: false, error: 'Please provide a workerId' });
    }

    const worker = await User.findById(workerId);
    if (!worker || worker.role !== 'worker') {
      return res.status(400).json({ success: false, error: 'Invalid worker ID' });
    }

    let complaint = await Complaint.findById(req.params.id);

    if (!complaint) {
      return res.status(404).json({ success: false, error: 'Complaint not found' });
    }

    const isReassignmentToSameWorker = complaint.assignedWorker && complaint.assignedWorker.toString() === workerId.toString();

    if (!isReassignmentToSameWorker) {
      const config = await SystemConfig.getConfig();
      const activeComplaintsCount = await Complaint.countDocuments({
        assignedWorker: workerId,
        status: { $ne: 'Resolved' },
        _id: { $ne: complaint._id },
      });
      const activeGvpsCount = await GVP.countDocuments({
        assignedWorker: workerId,
        status: { $ne: 'resolved' },
      });
      const totalActiveTasks = activeComplaintsCount + activeGvpsCount;

      if (totalActiveTasks >= config.maxActiveTasksPerWorker) {
        return res.status(400).json({
          success: false,
          error: `Worker capacity reached. Worker already has ${totalActiveTasks} active tasks (max limit: ${config.maxActiveTasksPerWorker}).`,
        });
      }
    }

    const isReassignment = Boolean(complaint.assignedWorker);
    const action = isReassignment ? 'REASSIGNED' : 'ASSIGNED';

    complaint.assignedWorker = workerId;
    complaint.status = 'Assigned';
    complaint.assignedBy = req.user.id;
    complaint.assignedAt = new Date();
    complaint.assignmentSource = 'OFFICER';
    complaint.assignmentHistory.push({
      worker: workerId,
      assignedBy: req.user.id,
      source: 'OFFICER',
      assignedAt: new Date(),
      action,
    });

    await complaint.save();

    complaint = await Complaint.findById(req.params.id)
      .populate('citizen', 'name email phone')
      .populate('assignedWorker', 'name email')
      .populate('assignedBy', 'name email');

    res.status(200).json({
      success: true,
      message: isReassignment ? 'Complaint reassigned successfully' : 'Complaint assigned successfully',
      data: complaint,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Worker self-claim an unassigned complaint (Atomic)
// @route   POST /api/complaints/:id/claim
// @access  Private (Worker only)
const claimComplaint = async (req, res, next) => {
  try {
    if (req.user.role !== 'worker') {
      return res.status(403).json({ success: false, error: 'Only workers can self-claim tasks' });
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

    // Atomic claim via findOneAndUpdate
    const updatedComplaint = await Complaint.findOneAndUpdate(
      {
        _id: req.params.id,
        assignedWorker: null,
        $or: [
          { sourceType: { $ne: 'CCTV' } },
          { sourceType: 'CCTV', reviewStatus: 'APPROVED' },
        ],
      },
      {
        $set: {
          assignedWorker: req.user.id,
          status: 'Assigned',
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
      .populate('citizen', 'name email phone')
      .populate('assignedWorker', 'name email');

    if (!updatedComplaint) {
      return res.status(409).json({
        success: false,
        error: 'This task was already claimed by another worker.',
      });
    }

    res.status(200).json({
      success: true,
      message: 'Task claimed successfully.',
      data: updatedComplaint,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get assignment statistics & history feed (Admin)
// @route   GET /api/complaints/assignment-stats
// @access  Private (Admin only)
const getAssignmentStats = async (req, res, next) => {
  try {
    const totalComplaints = await Complaint.countDocuments({});
    const officerAssigned = await Complaint.countDocuments({ assignmentSource: 'OFFICER' });
    const workerSelfAssigned = await Complaint.countDocuments({ assignmentSource: 'WORKER_SELF' });
    const unassigned = await Complaint.countDocuments({ assignedWorker: null });

    const complaintsWithHistory = await Complaint.find({ 'assignmentHistory.0': { $exists: true } })
      .populate('assignmentHistory.worker', 'name email')
      .populate('assignmentHistory.assignedBy', 'name email')
      .select('category description address assignmentHistory createdAt')
      .lean();

    const activityFeed = [];
    for (const c of complaintsWithHistory) {
      for (const historyItem of c.assignmentHistory || []) {
        const workerName = historyItem.worker?.name || 'Worker';
        const assignedByName = historyItem.assignedBy?.name || 'Officer';

        let description = '';
        if (historyItem.source === 'WORKER_SELF') {
          description = `${workerName} claimed '${c.category}' task`;
        } else {
          description = `${assignedByName} assigned '${c.category}' to ${workerName}`;
        }

        activityFeed.push({
          id: `${c._id}_${historyItem.assignedAt ? new Date(historyItem.assignedAt).getTime() : Date.now()}`,
          complaintId: c._id.toString(),
          category: c.category,
          workerName,
          assignedByName,
          source: historyItem.source,
          action: historyItem.action,
          description,
          assignedAt: historyItem.assignedAt || c.createdAt,
        });
      }
    }

    activityFeed.sort((a, b) => new Date(b.assignedAt) - new Date(a.assignedAt));

    res.status(200).json({
      success: true,
      data: {
        totalComplaints,
        officerAssigned,
        workerSelfAssigned,
        unassigned,
        activityFeed: activityFeed.slice(0, 10),
      },
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get complaint density & hotspot analytics
// @route   GET /api/complaints/density
// @access  Private (Admin only)
const getComplaintDensity = async (req, res, next) => {
  try {
    if (req.user.role !== 'admin') {
      return res.status(403).json({ success: false, error: 'Access denied. Required role: admin' });
    }

    const { status, priority, timeframe } = req.query;

    let filter = {};

    // 1. Status Filter
    if (status && status !== 'all') {
      if (status === 'pending') {
        filter.status = { $in: ['Submitted', 'Assigned'] };
      } else if (status === 'in_progress' || status === 'In Progress') {
        filter.status = { $in: ['In Progress', 'Cleaning'] };
      } else if (status === 'resolved' || status === 'Resolved') {
        filter.status = 'Resolved';
      } else {
        filter.status = status;
      }
    }

    // 2. Priority Filter
    if (priority && priority !== 'all') {
      if (priority === 'Critical') {
        filter.priority = 'High';
      } else {
        filter.priority = priority;
      }
    }

    // 3. Timeframe Filter
    if (timeframe && timeframe !== 'all' && timeframe !== 'all_time') {
      const now = new Date();
      let startDate;
      if (timeframe === 'today') {
        startDate = new Date(Date.now() - 24 * 60 * 60 * 1000);
      } else if (timeframe === '7days' || timeframe === 'last_7_days') {
        startDate = new Date();
        startDate.setDate(now.getDate() - 7);
      } else if (timeframe === '30days' || timeframe === 'last_30_days') {
        startDate = new Date();
        startDate.setDate(now.getDate() - 30);
      }
      if (startDate) {
        filter.createdAt = { $gte: startDate };
      }
    }

    // Fetch matching complaints from MongoDB
    const complaints = await Complaint.find(filter)
      .select('location priority status assignedWorker citizen createdAt address category')
      .lean();

    const totalComplaints = complaints.length;
    let unassignedComplaints = 0;

    // Fetch existing active/recommended GVPs for correlation
    const existingGvps = await GVP.find({}).lean();

    // Group complaints into spatial grid cells (~500m resolution -> 0.005 deg rounding)
    const gridMap = new Map();

    for (const c of complaints) {
      if (!c.assignedWorker) {
        unassignedComplaints++;
      }

      if (!c.location || !c.location.coordinates || c.location.coordinates.length < 2) {
        continue;
      }

      const lng = c.location.coordinates[0];
      const lat = c.location.coordinates[1];

      if (isNaN(lat) || isNaN(lng) || !isFinite(lat) || !isFinite(lng) || (lat === 0 && lng === 0)) {
        continue;
      }

      const gridLat = Math.round(lat * 200) / 200;
      const gridLng = Math.round(lng * 200) / 200;
      const key = `${gridLat.toFixed(4)}_${gridLng.toFixed(4)}`;

      if (!gridMap.has(key)) {
        gridMap.set(key, {
          gridLat,
          gridLng,
          lats: [],
          lngs: [],
          complaints: [],
          pendingCount: 0,
          inProgressCount: 0,
          resolvedCount: 0,
          lowCount: 0,
          mediumCount: 0,
          highCount: 0,
          criticalCount: 0,
          assignedWorkers: new Set(),
        });
      }

      const cell = gridMap.get(key);
      cell.lats.push(lat);
      cell.lngs.push(lng);
      cell.complaints.push(c);

      // Status breakdown
      if (['Submitted', 'Assigned'].includes(c.status)) {
        cell.pendingCount++;
      } else if (['In Progress', 'Cleaning'].includes(c.status)) {
        cell.inProgressCount++;
      } else if (c.status === 'Resolved') {
        cell.resolvedCount++;
      }

      // Priority breakdown
      if (c.priority === 'Low') cell.lowCount++;
      else if (c.priority === 'Medium') cell.mediumCount++;
      else if (c.priority === 'High') {
        cell.highCount++;
        cell.criticalCount++;
      }

      if (c.assignedWorker) {
        cell.assignedWorkers.add(c.assignedWorker.toString());
      }
    }

    const zones = [];
    let criticalHotspots = 0;
    let highDensityAreas = 0;

    for (const [key, cell] of gridMap.entries()) {
      const complaintCount = cell.complaints.length;
      const avgLat = cell.lats.reduce((a, b) => a + b, 0) / cell.lats.length;
      const avgLng = cell.lngs.reduce((a, b) => a + b, 0) / cell.lngs.length;

      let densityLevel = 'LOW';
      if (complaintCount >= 21 || cell.criticalCount >= 5) {
        densityLevel = 'CRITICAL';
        criticalHotspots++;
      } else if (complaintCount >= 11) {
        densityLevel = 'VERY_HIGH';
        highDensityAreas++;
      } else if (complaintCount >= 6) {
        densityLevel = 'HIGH';
        highDensityAreas++;
      } else if (complaintCount >= 3) {
        densityLevel = 'MODERATE';
      }

      // Correlate existing GVPs within 800m of zone centroid
      const nearbyGvps = existingGvps.filter((gvp) => {
        if (!gvp.location || !gvp.location.coordinates || gvp.location.coordinates.length < 2) return false;
        const dist = getHaversineDistanceKm(avgLat, avgLng, gvp.location.coordinates[1], gvp.location.coordinates[0]);
        return dist <= 0.8;
      });

      const sampleAddress =
        cell.complaints.find((c) => c.address && c.address.trim())?.address ||
        `Hotspot Area (${avgLat.toFixed(4)}, ${avgLng.toFixed(4)})`;

      zones.push({
        id: `zone_${key}`,
        areaName: sampleAddress,
        latitude: Math.round(avgLat * 100000) / 100000,
        longitude: Math.round(avgLng * 100000) / 100000,
        complaintCount,
        pendingCount: cell.pendingCount,
        inProgressCount: cell.inProgressCount,
        resolvedCount: cell.resolvedCount,
        lowCount: cell.lowCount,
        mediumCount: cell.mediumCount,
        highCount: cell.highCount,
        criticalCount: cell.criticalCount,
        densityLevel,
        nearbyGvpCount: nearbyGvps.length,
        nearbyGvps: nearbyGvps.map((g) => ({
          id: g._id.toString(),
          address: g.address || 'GVP Hotspot',
          status: g.status,
          severity: g.severity,
          complaintCount: g.complaintCount || 0,
        })),
        assignedWorkersCount: cell.assignedWorkers.size,
      });
    }

    zones.sort((a, b) => b.complaintCount - a.complaintCount);

    res.status(200).json({
      success: true,
      data: {
        totalComplaints,
        criticalHotspots,
        highDensityAreas,
        unassignedComplaints,
        lastUpdated: new Date().toISOString(),
        zones,
      },
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get anonymized public complaint density analytics (Citizen safe)
// @route   GET /api/complaints/public-density
// @access  Private (All authenticated users)
const getPublicComplaintDensity = async (req, res, next) => {
  try {
    const { status, timeframe } = req.query;

    let filter = {};

    // 1. Status Filter
    if (status && status !== 'all') {
      if (status === 'pending') {
        filter.status = { $in: ['Submitted', 'Assigned'] };
      } else if (status === 'in_progress' || status === 'In Progress') {
        filter.status = { $in: ['In Progress', 'Cleaning'] };
      } else if (status === 'resolved' || status === 'Resolved') {
        filter.status = 'Resolved';
      } else {
        filter.status = status;
      }
    }

    // 2. Timeframe Filter
    if (timeframe && timeframe !== 'all' && timeframe !== 'all_time') {
      const now = new Date();
      let startDate;
      if (timeframe === 'today') {
        startDate = new Date(Date.now() - 24 * 60 * 60 * 1000);
      } else if (timeframe === '7days' || timeframe === 'last_7_days') {
        startDate = new Date();
        startDate.setDate(now.getDate() - 7);
      } else if (timeframe === '30days' || timeframe === 'last_30_days') {
        startDate = new Date();
        startDate.setDate(now.getDate() - 30);
      }
      if (startDate) {
        filter.createdAt = { $gte: startDate };
      }
    }

    const complaints = await Complaint.find(filter)
      .select('location status address')
      .lean();

    const totalComplaints = complaints.length;
    let unresolvedComplaints = 0;
    const gridMap = new Map();

    for (const c of complaints) {
      if (['Submitted', 'Assigned', 'In Progress', 'Cleaning'].includes(c.status)) {
        unresolvedComplaints++;
      }

      if (!c.location || !c.location.coordinates || c.location.coordinates.length < 2) {
        continue;
      }

      const lng = c.location.coordinates[0];
      const lat = c.location.coordinates[1];

      if (isNaN(lat) || isNaN(lng) || !isFinite(lat) || !isFinite(lng) || (lat === 0 && lng === 0)) {
        continue;
      }

      const gridLat = Math.round(lat * 200) / 200;
      const gridLng = Math.round(lng * 200) / 200;
      const key = `${gridLat.toFixed(4)}_${gridLng.toFixed(4)}`;

      if (!gridMap.has(key)) {
        gridMap.set(key, {
          gridLat,
          gridLng,
          lats: [],
          lngs: [],
          complaints: [],
          pendingCount: 0,
          inProgressCount: 0,
          resolvedCount: 0,
        });
      }

      const cell = gridMap.get(key);
      cell.lats.push(lat);
      cell.lngs.push(lng);
      cell.complaints.push(c);

      if (['Submitted', 'Assigned'].includes(c.status)) {
        cell.pendingCount++;
      } else if (['In Progress', 'Cleaning'].includes(c.status)) {
        cell.inProgressCount++;
      } else if (c.status === 'Resolved') {
        cell.resolvedCount++;
      }
    }

    const zones = [];
    let criticalHotspots = 0;
    let highDensityAreas = 0;
    let maxComplaintCount = 0;

    for (const [key, cell] of gridMap.entries()) {
      const complaintCount = cell.complaints.length;
      if (complaintCount > maxComplaintCount) {
        maxComplaintCount = complaintCount;
      }

      const avgLat = cell.lats.reduce((a, b) => a + b, 0) / cell.lats.length;
      const avgLng = cell.lngs.reduce((a, b) => a + b, 0) / cell.lngs.length;

      let densityLevel = 'LOW';
      if (complaintCount >= 21) {
        densityLevel = 'CRITICAL';
        criticalHotspots++;
      } else if (complaintCount >= 11) {
        densityLevel = 'VERY_HIGH';
        highDensityAreas++;
      } else if (complaintCount >= 6) {
        densityLevel = 'HIGH';
        highDensityAreas++;
      } else if (complaintCount >= 3) {
        densityLevel = 'MODERATE';
      }

      const sampleAddress =
        cell.complaints.find((c) => c.address && c.address.trim())?.address ||
        `Area (${avgLat.toFixed(4)}, ${avgLng.toFixed(4)})`;

      zones.push({
        id: `public_zone_${key}`,
        areaName: sampleAddress,
        latitude: Math.round(avgLat * 100000) / 100000,
        longitude: Math.round(avgLng * 100000) / 100000,
        complaintCount,
        pendingCount: cell.pendingCount,
        inProgressCount: cell.inProgressCount,
        resolvedCount: cell.resolvedCount,
        densityLevel,
      });
    }

    zones.sort((a, b) => b.complaintCount - a.complaintCount);

    res.status(200).json({
      success: true,
      data: {
        totalComplaints,
        criticalHotspots,
        highDensityAreas,
        unresolvedComplaints,
        maxComplaintCount,
        lastUpdated: new Date().toISOString(),
        zones,
      },
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Update complaint (Citizen edit own complaint)
// @route   PUT /api/complaints/:id
// @access  Private (Citizen only - owner)
const updateComplaint = async (req, res, next) => {
  try {
    let complaint = await Complaint.findById(req.params.id);

    if (!complaint) {
      return res.status(404).json({ success: false, error: 'Complaint not found' });
    }

    // Ownership check: must be citizen who created the complaint or admin
    if (req.user.role === 'citizen' && complaint.citizen.toString() !== req.user.id) {
      return res.status(403).json({ success: false, error: 'Not authorized to update this complaint' });
    } else if (req.user.role !== 'citizen' && req.user.role !== 'admin') {
      return res.status(403).json({ success: false, error: 'Not authorized to update this complaint' });
    }

    // Status restriction check: allowed for Submitted, Assigned, In Progress, Cleaning. Blocked only when Resolved.
    const allowedStatuses = ['Submitted', 'Assigned', 'In Progress', 'Cleaning'];
    if (!allowedStatuses.includes(complaint.status) || complaint.status === 'Resolved') {
      return res.status(400).json({
        success: false,
        error: 'This complaint can no longer be edited or deleted because it has been resolved.',
      });
    }

    const { category, description, address, latitude, longitude } = req.body;

    if (category) {
      const allowedCategories = ['General Waste', 'Recyclables', 'Hazardous', 'Organic', 'Other'];
      if (!allowedCategories.includes(category)) {
        return res.status(400).json({ success: false, error: 'Invalid category' });
      }
      complaint.category = category;
    }

    if (description !== undefined) {
      if (!description.trim()) {
        return res.status(400).json({ success: false, error: 'Description cannot be empty' });
      }
      complaint.description = description.trim();
    }

    if (address !== undefined) {
      complaint.address = address;
    }

    if (latitude !== undefined && longitude !== undefined) {
      const lat = parseFloat(latitude);
      const lng = parseFloat(longitude);
      if (!isNaN(lat) && !isNaN(lng)) {
        complaint.location = {
          type: 'Point',
          coordinates: [lng, lat],
        };
      }
    }

    // Note: imageUrl, citizen, status, assignedWorker, etc., remain untouched!

    await complaint.save();

    complaint = await Complaint.findById(req.params.id)
      .populate('citizen', 'name email phone')
      .populate('assignedWorker', 'name email')
      .populate('assignedBy', 'name email');

    res.status(200).json({
      success: true,
      message: 'Complaint updated successfully',
      data: complaint,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Delete complaint (Citizen delete own complaint)
// @route   DELETE /api/complaints/:id
// @access  Private (Citizen only - owner)
const deleteComplaint = async (req, res, next) => {
  try {
    const complaint = await Complaint.findById(req.params.id);

    if (!complaint) {
      return res.status(404).json({ success: false, error: 'Complaint not found' });
    }

    // Ownership check: must be citizen who created the complaint or admin
    if (req.user.role === 'citizen' && complaint.citizen.toString() !== req.user.id) {
      return res.status(403).json({ success: false, error: 'Not authorized to delete this complaint' });
    } else if (req.user.role !== 'citizen' && req.user.role !== 'admin') {
      return res.status(403).json({ success: false, error: 'Not authorized to delete this complaint' });
    }

    // Status restriction check: allowed for Submitted, Assigned, In Progress, Cleaning. Blocked only when Resolved.
    const allowedStatuses = ['Submitted', 'Assigned', 'In Progress', 'Cleaning'];
    if (!allowedStatuses.includes(complaint.status) || complaint.status === 'Resolved') {
      return res.status(400).json({
        success: false,
        error: 'This complaint can no longer be edited or deleted because it has been resolved.',
      });
    }

    await complaint.deleteOne();

    res.status(200).json({
      success: true,
      message: 'Complaint deleted successfully',
      data: {},
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Worker release/cancel assigned complaint
// @route   POST /api/complaints/:id/release
// @access  Private (Worker only)
const releaseComplaint = async (req, res, next) => {
  try {
    if (req.user.role !== 'worker') {
      return res.status(403).json({ success: false, error: 'Only workers can release assignments' });
    }

    const { reason, details } = req.body;

    if (!reason || typeof reason !== 'string' || !reason.trim()) {
      return res.status(400).json({ success: false, error: 'Please provide a reason for releasing this assignment' });
    }

    const complaint = await Complaint.findById(req.params.id);

    if (!complaint) {
      return res.status(404).json({ success: false, error: 'Complaint not found' });
    }

    // Ownership check: task must be assigned to current worker
    if (!complaint.assignedWorker || complaint.assignedWorker.toString() !== req.user.id) {
      return res.status(403).json({ success: false, error: 'Not authorized to release this complaint' });
    }

    // Status check: cannot release resolved complaint
    if (complaint.status === 'Resolved') {
      return res.status(409).json({ success: false, error: 'Cannot release an already resolved complaint' });
    }

    const previousStatus = complaint.status;
    const releasedAt = new Date();

    complaint.assignedWorker = null;
    complaint.status = 'Submitted';
    complaint.assignedBy = null;
    complaint.assignedAt = null;
    complaint.assignmentSource = 'WORKER_RELEASE';
    complaint.assignmentHistory.push({
      worker: req.user.id,
      assignedBy: req.user.id,
      source: 'WORKER_RELEASE',
      action: 'RELEASED',
      assignedAt: releasedAt,
      releasedAt,
      reason: reason.trim(),
      details: details ? details.trim() : '',
      previousStatus,
      currentStatus: 'Submitted',
    });

    await complaint.save();

    const updatedComplaint = await Complaint.findById(complaint._id)
      .populate('citizen', 'name email phone');

    res.status(200).json({
      success: true,
      message: 'Complaint assignment released successfully',
      data: updatedComplaint,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Analyze uploaded garbage image via Gemini AI
// @route   POST /api/complaints/analyze
// @access  Private
const analyzeComplaintImage = async (req, res) => {
  try {
    const { imageUrl, description, categoryHint } = req.body || {};

    if (!req.file && !imageUrl && !description) {
      return res.status(400).json({
        success: false,
        error: 'Please provide an image or description for garbage analysis.',
      });
    }

    const payload = {
      description: description ? String(description).trim() : undefined,
      category_hint: categoryHint ? String(categoryHint).trim() : undefined,
    };

    if (req.file && req.file.buffer) {
      payload.image_base64 = req.file.buffer.toString('base64');
    } else if (imageUrl) {
      payload.image_url = String(imageUrl).trim();
    }

    const aiData = await postToAi('/ai/analyze-garbage', payload, 45000);

    res.status(200).json({
      success: true,
      data: aiData,
    });
  } catch (error) {
    const { status, message } = formatAiError(error, 'Garbage image analysis failed');
    console.error('AI Garbage Analysis Error:', message);
    res.status(status).json({ success: false, error: message });
  }
};

module.exports = {
  createComplaint,
  analyzeComplaintImage,
  getComplaints,
  getAvailableComplaints,
  getComplaintById,
  updateComplaintStatus,
  assignWorker,
  claimComplaint,
  getAssignmentStats,
  getComplaintDensity,
  getPublicComplaintDensity,
  updateComplaint,
  deleteComplaint,
  releaseComplaint,
};


