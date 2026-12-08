const Complaint = require('../models/Complaint');
const GVP = require('../models/GVP');
const User = require('../models/User');
const SystemConfig = require('../models/SystemConfig');

// Helper to extract release history entries
function extractReleaseData(doc, type) {
  const history = doc.assignmentHistory || [];
  // Find the latest release entry
  const releaseEntries = history.filter((h) => h.action === 'RELEASED' || h.source === 'WORKER_RELEASE');
  const latestRelease = releaseEntries.length > 0 ? releaseEntries[releaseEntries.length - 1] : null;

  const releasedWorker = latestRelease?.worker || doc.assignedWorker;
  const reason = latestRelease?.reason || 'Reason not specified';
  const details = latestRelease?.details || '';
  const releasedAt = latestRelease?.releasedAt || latestRelease?.assignedAt || doc.updatedAt;
  const previousStatus = latestRelease?.previousStatus || 'Assigned';

  // Review status audit fields stored on history item or doc
  const reviewStatus = doc.reviewStatus || latestRelease?.reviewStatus || 'UNDER_REVIEW'; // UNDER_REVIEW | APPROVED | REJECTED | REASSIGNED

  return {
    id: doc._id.toString(),
    assignmentId: doc._id.toString(),
    type: type, // 'COMPLAINT' or 'GVP'
    title: type === 'COMPLAINT' ? (doc.category || 'Complaint') : (doc.title || doc.address || 'GVP Hotspot'),
    category: doc.category || 'General Waste',
    description: doc.description || doc.address || '',
    address: doc.address || '',
    location: doc.location ? { latitude: doc.location.coordinates[1], longitude: doc.location.coordinates[0] } : null,
    imageUrl: doc.imageUrl || '',
    severity: doc.severity || doc.priority || 'Medium',
    releasedBy: releasedWorker,
    reason,
    details,
    releasedAt,
    previousStatus,
    currentStatus: doc.status,
    reviewStatus,
    reviewedBy: doc.reviewedBy || null,
    reviewedAt: doc.reviewedAt || null,
    reviewReason: doc.reviewReason || null,
    reassignedTo: doc.reassignedTo || null,
    reassignedAt: doc.reassignedAt || null,
    assignmentHistory: history,
    createdAt: doc.createdAt,
  };
}

// @desc    Get all released assignments with live summary stats & filters (Admin only)
// @route   GET /api/admin/released-assignments
// @access  Private (Admin only)
const getReleasedAssignments = async (req, res, next) => {
  try {
    const { search, type, workerId, reason, reviewStatus } = req.query;

    // 1. Fetch complaints with release history
    const complaints = await Complaint.find({
      $or: [
        { 'assignmentHistory.action': 'RELEASED' },
        { 'assignmentHistory.source': 'WORKER_RELEASE' },
        { assignmentSource: 'WORKER_RELEASE' },
      ],
    })
      .populate('citizen', 'name email phone')
      .populate('assignedWorker', 'name email phone')
      .populate('assignmentHistory.worker', 'name email phone')
      .populate('reviewedBy', 'name email')
      .populate('reassignedTo', 'name email phone')
      .lean();

    // 2. Fetch GVPs with release history
    const gvps = await GVP.find({
      $or: [
        { 'assignmentHistory.action': 'RELEASED' },
        { 'assignmentHistory.source': 'WORKER_RELEASE' },
        { assignmentSource: 'WORKER_RELEASE' },
      ],
    })
      .populate('assignedWorker', 'name email phone')
      .populate('assignmentHistory.worker', 'name email phone')
      .populate('reviewedBy', 'name email')
      .populate('reassignedTo', 'name email phone')
      .lean();

    // Format all released items
    let list = [
      ...complaints.map((c) => extractReleaseData(c, 'COMPLAINT')),
      ...gvps.map((g) => extractReleaseData(g, 'GVP')),
    ];

    // Compute live summary metrics BEFORE filtering
    const totalReleased = list.length;
    const pendingReview = list.filter((item) => item.reviewStatus === 'UNDER_REVIEW' || item.reviewStatus === 'Under Review').length;
    const complaintsReleased = list.filter((item) => item.type === 'COMPLAINT').length;
    const gvpsReleased = list.filter((item) => item.type === 'GVP').length;

    // Apply filtering
    if (type && type !== 'ALL') {
      list = list.filter((item) => item.type === type.toUpperCase());
    }

    if (workerId && workerId !== 'ALL') {
      list = list.filter((item) => {
        const wId = item.releasedBy?._id?.toString() || item.releasedBy?.id || item.releasedBy?.toString();
        return wId === workerId;
      });
    }

    if (reason && reason !== 'ALL') {
      list = list.filter((item) => item.reason.toLowerCase() === reason.toLowerCase());
    }

    if (reviewStatus && reviewStatus !== 'ALL') {
      const formattedStatus = reviewStatus.toUpperCase().replace(/\s+/g, '_');
      list = list.filter((item) => {
        const itemStatus = item.reviewStatus.toUpperCase().replace(/\s+/g, '_');
        return itemStatus === formattedStatus;
      });
    }

    if (search && search.trim()) {
      const q = search.trim().toLowerCase();
      list = list.filter((item) => {
        const titleMatch = item.title.toLowerCase().includes(q);
        const descMatch = item.description.toLowerCase().includes(q);
        const workerMatch = item.releasedBy?.name?.toLowerCase().includes(q);
        const reasonMatch = item.reason.toLowerCase().includes(q);
        return titleMatch || descMatch || workerMatch || reasonMatch;
      });
    }

    // Sort by releasedAt descending
    list.sort((a, b) => new Date(b.releasedAt) - new Date(a.releasedAt));

    res.status(200).json({
      success: true,
      summary: {
        totalReleased,
        pendingReview,
        complaintsReleased,
        gvpsReleased,
      },
      data: list,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get single released assignment details (Admin only)
// @route   GET /api/admin/released-assignments/:id
// @access  Private (Admin only)
const getReleasedAssignmentById = async (req, res, next) => {
  try {
    const { type } = req.query;
    const id = req.params.id;

    let doc = null;
    let assignmentType = type ? type.toUpperCase() : 'COMPLAINT';

    if (assignmentType === 'GVP') {
      doc = await GVP.findById(id)
        .populate('assignedWorker', 'name email phone')
        .populate('assignmentHistory.worker', 'name email phone')
        .populate('reviewedBy', 'name email')
        .populate('reassignedTo', 'name email phone')
        .lean();
    } else {
      doc = await Complaint.findById(id)
        .populate('citizen', 'name email phone')
        .populate('assignedWorker', 'name email phone')
        .populate('assignmentHistory.worker', 'name email phone')
        .populate('reviewedBy', 'name email')
        .populate('reassignedTo', 'name email phone')
        .lean();

      if (!doc) {
        // Try searching GVP if complaint not found
        doc = await GVP.findById(id)
          .populate('assignedWorker', 'name email phone')
          .populate('assignmentHistory.worker', 'name email phone')
          .populate('reviewedBy', 'name email')
          .populate('reassignedTo', 'name email phone')
          .lean();
        if (doc) assignmentType = 'GVP';
      }
    }

    if (!doc) {
      return res.status(404).json({ success: false, error: 'Released assignment not found' });
    }

    const formatted = extractReleaseData(doc, assignmentType);

    res.status(200).json({
      success: true,
      data: formatted,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Admin review (Approve / Reject) released assignment
// @route   POST /api/admin/released-assignments/:id/review
// @access  Private (Admin only)
const reviewReleasedAssignment = async (req, res, next) => {
  try {
    const { action, reason, type } = req.body; // action: 'APPROVE' | 'REJECT'

    if (!action || !['APPROVE', 'REJECT'].includes(action.toUpperCase())) {
      return res.status(400).json({ success: false, error: 'Valid action (APPROVE or REJECT) is required' });
    }

    if (action.toUpperCase() === 'REJECT' && (!reason || typeof reason !== 'string' || !reason.trim())) {
      return res.status(400).json({ success: false, error: 'Rejecting a release requires a reason' });
    }

    const isGVP = type && type.toUpperCase() === 'GVP';
    const Model = isGVP ? GVP : Complaint;

    let doc = await Model.findById(req.params.id);
    if (!doc && !type) {
      doc = await GVP.findById(req.params.id);
    }
    if (!doc && type) {
      // Fallback in case type parameter was inverted
      const AltModel = isGVP ? Complaint : GVP;
      doc = await AltModel.findById(req.params.id);
    }

    if (!doc) {
      return res.status(404).json({ success: false, error: 'Assignment not found' });
    }

    const reviewStatus = action.toUpperCase() === 'APPROVE' ? 'APPROVED' : 'REJECTED';

    doc.reviewStatus = reviewStatus;
    doc.reviewedBy = req.user.id;
    doc.reviewedAt = new Date();
    doc.reviewReason = reason ? reason.trim() : null;

    // Find the latest release entry
    let latestRelease = null;
    if (doc.assignmentHistory && doc.assignmentHistory.length > 0) {
      for (let i = doc.assignmentHistory.length - 1; i >= 0; i--) {
        if (doc.assignmentHistory[i].action === 'RELEASED') {
          doc.assignmentHistory[i].reviewStatus = reviewStatus;
          doc.assignmentHistory[i].reviewedBy = req.user.id;
          doc.assignmentHistory[i].reviewedAt = doc.reviewedAt;
          doc.assignmentHistory[i].reviewReason = doc.reviewReason;
          latestRelease = doc.assignmentHistory[i];
          break;
        }
      }
    }

    if (reviewStatus === 'APPROVED') {
      // Release is approved: assignment is confirmed unassigned and ready for reassignment
      doc.assignedWorker = null;
      doc.assignedBy = null;
      doc.assignedAt = null;
      if (doc.status !== 'Resolved' && doc.status !== 'resolved') {
        const isDocGvp = doc instanceof GVP || (!doc.citizen && doc.complaintCount !== undefined);
        doc.status = isDocGvp ? 'active' : 'Submitted';
      }
    } else if (reviewStatus === 'REJECTED') {
      // Release is rejected: task is restored back to the worker who requested release
      const workerToRestore = latestRelease?.worker;
      if (workerToRestore) {
        // Capacity check before assigning back to the worker
        const config = await SystemConfig.getConfig();
        const maxCapacity = config.maxActiveTasksPerWorker || 10;

        const activeComplaints = await Complaint.countDocuments({
          assignedWorker: workerToRestore,
          status: { $ne: 'Resolved' },
          _id: { $ne: doc._id },
        });
        const activeGvps = await GVP.countDocuments({
          assignedWorker: workerToRestore,
          status: { $ne: 'resolved' },
          _id: { $ne: doc._id },
        });
        const totalActive = activeComplaints + activeGvps;

        if (totalActive >= maxCapacity) {
          const restoringWorker = await User.findById(workerToRestore);
          const workerName = restoringWorker?.name || 'Worker';
          return res.status(400).json({
            success: false,
            error: `Cannot reject release. ${workerName} already has ${totalActive} active tasks (limit is ${maxCapacity}). Please reassign the task instead.`,
          });
        }

        const isDocGvp = doc instanceof GVP || (!doc.citizen && doc.complaintCount !== undefined);
        doc.assignedWorker = workerToRestore;
        doc.assignedBy = req.user.id;
        doc.assignedAt = new Date();
        doc.assignmentSource = 'OFFICER';
        doc.status = latestRelease.previousStatus || (isDocGvp ? 'active' : 'Assigned');

        doc.assignmentHistory.push({
          worker: workerToRestore,
          assignedBy: req.user.id,
          source: 'OFFICER',
          action: 'REASSIGNED',
          assignedAt: new Date(),
          reason: `Release rejected by Admin: ${reason.trim()}`,
          previousStatus: 'Submitted',
          currentStatus: doc.status,
          reviewStatus: 'REJECTED',
          reviewedBy: req.user.id,
          reviewedAt: doc.reviewedAt,
          reviewReason: doc.reviewReason,
        });
      }
    }

    await doc.save();

    res.status(200).json({
      success: true,
      message: `Assignment release ${reviewStatus.toLowerCase()} successfully`,
      data: {
        id: doc._id.toString(),
        reviewStatus,
        reviewedBy: req.user.id,
        reviewedAt: doc.reviewedAt,
        reviewReason: doc.reviewReason,
        assignedWorker: doc.assignedWorker,
        status: doc.status,
      },
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Admin reassign released assignment to a new worker with capacity check
// @route   POST /api/admin/released-assignments/:id/reassign
// @access  Private (Admin only)
const reassignReleasedAssignment = async (req, res, next) => {
  try {
    const { newWorkerId, type } = req.body;

    if (!newWorkerId) {
      return res.status(400).json({ success: false, error: 'Please select a worker for reassignment' });
    }

    const newWorker = await User.findById(newWorkerId);
    if (!newWorker || newWorker.role !== 'worker') {
      return res.status(404).json({ success: false, error: 'Target worker not found' });
    }

    // Capacity Check
    const config = await SystemConfig.getConfig();
    const maxCapacity = config.maxActiveTasksPerWorker || 10;

    const activeComplaints = await Complaint.countDocuments({
      assignedWorker: newWorkerId,
      status: { $ne: 'Resolved' },
    });
    const activeGvps = await GVP.countDocuments({
      assignedWorker: newWorkerId,
      status: { $ne: 'resolved' },
    });
    const totalActive = activeComplaints + activeGvps;

    if (totalActive >= maxCapacity) {
      return res.status(400).json({
        success: false,
        error: `Worker capacity reached. ${newWorker.name} already has ${totalActive} active tasks (limit is ${maxCapacity}).`,
      });
    }

    const isGVP = type && type.toUpperCase() === 'GVP';
    const Model = isGVP ? GVP : Complaint;

    let doc = await Model.findById(req.params.id);
    if (!doc && !type) {
      doc = await GVP.findById(req.params.id);
    }
    if (!doc && type) {
      const AltModel = isGVP ? Complaint : GVP;
      doc = await AltModel.findById(req.params.id);
    }

    if (!doc) {
      return res.status(404).json({ success: false, error: 'Assignment not found' });
    }

    const previousWorker = doc.assignedWorker;
    doc.assignedWorker = newWorkerId;
    doc.assignedBy = req.user.id;
    doc.assignedAt = new Date();
    doc.assignmentSource = 'OFFICER';
    const isDocGvp = doc instanceof GVP || (!doc.citizen && doc.complaintCount !== undefined);
    doc.status = isDocGvp ? 'active' : 'Assigned';
    doc.reviewStatus = 'REASSIGNED';
    doc.reassignedTo = newWorkerId;
    doc.reassignedAt = new Date();

    doc.assignmentHistory.push({
      worker: newWorkerId,
      assignedBy: req.user.id,
      source: 'OFFICER',
      action: 'REASSIGNED',
      assignedAt: new Date(),
      previousWorker,
      previousStatus: 'Submitted',
      currentStatus: doc.status,
      reviewStatus: 'REASSIGNED',
      reviewedBy: req.user.id,
      reviewedAt: new Date(),
    });

    await doc.save();

    res.status(200).json({
      success: true,
      message: `Assignment successfully reassigned to ${newWorker.name}`,
      data: doc,
    });
  } catch (error) {
    next(error);
  }
};

module.exports = {
  getReleasedAssignments,
  getReleasedAssignmentById,
  reviewReleasedAssignment,
  reassignReleasedAssignment,
};
