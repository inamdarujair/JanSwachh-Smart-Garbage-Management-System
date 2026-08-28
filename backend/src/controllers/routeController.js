const Route = require('../models/Route');
const GVP = require('../models/GVP');
const User = require('../models/User');
const { optimizeGvpRoute } = require('../services/routeOptimizationService');

/**
 * Generate unique Route ID (e.g. RT-2026-8491)
 */
function generateRouteId() {
  const randomNum = Math.floor(1000 + Math.random() * 9000);
  const year = new Date().getFullYear();
  return `RT-${year}-${randomNum}`;
}

// @desc    Calculate route optimization without creating persistent document
// @route   POST /api/routes/optimize
// @access  Private (Admin / Worker)
exports.optimizeRoute = async (req, res, next) => {
  try {
    const { workerId, gvpIds, startLocation } = req.body;

    if (!gvpIds || !Array.isArray(gvpIds) || gvpIds.length === 0) {
      return res.status(400).json({ success: false, error: 'Please select at least one GVP spot to optimize' });
    }

    // Fetch selected GVPs from MongoDB
    const gvps = await GVP.find({ _id: { $in: gvpIds } }).lean();
    if (gvps.length === 0) {
      return res.status(404).json({ success: false, error: 'No valid GVP records found for the selected IDs' });
    }

    // Determine start location: specified -> worker's location -> default Thane center
    let resolvedStart = [72.9800, 19.2080]; // Thane District Center default
    if (startLocation && Array.isArray(startLocation) && startLocation.length === 2) {
      resolvedStart = startLocation;
    } else if (workerId) {
      const worker = await User.findById(workerId).lean();
      if (worker && worker.location && worker.location.coordinates) {
        resolvedStart = worker.location.coordinates;
      }
    }

    const optimization = optimizeGvpRoute(resolvedStart, gvps);

    res.status(200).json({
      success: true,
      data: {
        totalStops: optimization.orderedGvps.length,
        totalDistance: optimization.totalDistance,
        estimatedDuration: optimization.estimatedDuration,
        startLocation: resolvedStart,
        orderedGvps: optimization.orderedGvps,
      },
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Create and assign new optimized route
// @route   POST /api/routes
// @access  Private (Admin)
exports.createRoute = async (req, res, next) => {
  try {
    const { workerId, gvpIds, startLocation, notes } = req.body;

    if (!workerId) {
      return res.status(400).json({ success: false, error: 'Please select a worker for this route' });
    }
    if (!gvpIds || !Array.isArray(gvpIds) || gvpIds.length === 0) {
      return res.status(400).json({ success: false, error: 'Please select at least one GVP for this route' });
    }

    const worker = await User.findById(workerId);
    if (!worker || worker.role !== 'worker') {
      return res.status(404).json({ success: false, error: 'Selected worker is invalid or not found' });
    }

    // Fetch GVPs
    const gvps = await GVP.find({ _id: { $in: gvpIds } });
    if (gvps.length === 0) {
      return res.status(404).json({ success: false, error: 'No valid GVP records found' });
    }

    let resolvedStart = [72.9800, 19.2080];
    if (startLocation && Array.isArray(startLocation) && startLocation.length === 2) {
      resolvedStart = startLocation;
    } else if (worker.location && worker.location.coordinates) {
      resolvedStart = worker.location.coordinates;
    }

    // Optimize sequence
    const optimization = optimizeGvpRoute(resolvedStart, gvps.map((g) => g.toObject()));

    const gvpStops = optimization.orderedGvps.map((item) => ({
      gvp: item.gvp._id,
      sequence: item.sequence,
      status: 'PENDING',
    }));

    const routeId = generateRouteId();

    const route = await Route.create({
      routeId,
      worker: worker._id,
      createdBy: req.user.id || req.user._id,
      gvpStops,
      startLocation: {
        type: 'Point',
        coordinates: resolvedStart,
      },
      totalDistance: optimization.totalDistance,
      estimatedDuration: optimization.estimatedDuration,
      status: 'ASSIGNED',
      assignedAt: new Date(),
      notes: notes || '',
    });

    // Update worker assignment on referenced GVPs
    await GVP.updateMany(
      { _id: { $in: gvpIds } },
      {
        $set: {
          assignedWorker: worker._id,
          assignedBy: req.user.id || req.user._id,
          assignedAt: new Date(),
          assignmentSource: 'OFFICER',
        },
      }
    );

    const populatedRoute = await Route.findById(route._id)
      .populate('worker', 'name email avatarUrl phone dutyStatus workload')
      .populate('createdBy', 'name email')
      .populate({
        path: 'gvpStops.gvp',
        select: 'address location severity status complaintCount notes',
      });

    res.status(201).json({
      success: true,
      message: 'Route created and assigned successfully',
      data: populatedRoute,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get all routes with optional filters
// @route   GET /api/routes
// @access  Private (Admin / Worker)
exports.getRoutes = async (req, res, next) => {
  try {
    const filter = {};

    // If user is worker, only return routes assigned to them
    if (req.user.role === 'worker') {
      filter.worker = req.user.id || req.user._id;
    } else if (req.query.workerId) {
      filter.worker = req.query.workerId;
    }

    if (req.query.status) {
      filter.status = req.query.status;
    }

    const routes = await Route.find(filter)
      .populate('worker', 'name email avatarUrl phone dutyStatus workload')
      .populate('createdBy', 'name email')
      .populate({
        path: 'gvpStops.gvp',
        select: 'address location severity status complaintCount notes',
      })
      .sort({ createdAt: -1 });

    res.status(200).json({
      success: true,
      count: routes.length,
      data: routes,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get active route for currently logged in worker
// @route   GET /api/routes/worker/active
// @access  Private (Worker)
exports.getWorkerActiveRoute = async (req, res, next) => {
  try {
    const route = await Route.findOne({
      worker: req.user.id || req.user._id,
      status: { $in: ['ASSIGNED', 'IN_PROGRESS'] },
    })
      .populate('worker', 'name email avatarUrl phone dutyStatus workload')
      .populate({
        path: 'gvpStops.gvp',
        select: 'address location severity status complaintCount notes',
      })
      .sort({ createdAt: -1 });

    if (!route) {
      return res.status(200).json({
        success: true,
        data: null,
        message: 'No active route assigned to worker',
      });
    }

    res.status(200).json({
      success: true,
      data: route,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Get single route by ID
// @route   GET /api/routes/:id
// @access  Private
exports.getRouteById = async (req, res, next) => {
  try {
    const route = await Route.findById(req.params.id)
      .populate('worker', 'name email avatarUrl phone dutyStatus workload')
      .populate('createdBy', 'name email')
      .populate({
        path: 'gvpStops.gvp',
        select: 'address location severity status complaintCount notes',
      });

    if (!route) {
      return res.status(404).json({ success: false, error: 'Route not found' });
    }

    res.status(200).json({
      success: true,
      data: route,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Worker starts active route
// @route   POST /api/routes/:id/start
// @access  Private (Worker)
exports.startRoute = async (req, res, next) => {
  try {
    const route = await Route.findById(req.params.id);
    if (!route) {
      return res.status(404).json({ success: false, error: 'Route not found' });
    }

    if (req.user.role === 'worker' && route.worker.toString() !== (req.user.id || req.user._id).toString()) {
      return res.status(403).json({ success: false, error: 'Not authorized to start this route' });
    }

    route.status = 'IN_PROGRESS';
    route.startedAt = route.startedAt || new Date();

    // Mark first stop as IN_PROGRESS if pending
    if (route.gvpStops.length > 0 && route.gvpStops[0].status === 'PENDING') {
      route.gvpStops[0].status = 'IN_PROGRESS';
      route.gvpStops[0].startedAt = new Date();
    }

    await route.save();

    const updatedRoute = await Route.findById(route._id)
      .populate('worker', 'name email avatarUrl phone')
      .populate({
        path: 'gvpStops.gvp',
        select: 'address location severity status complaintCount notes',
      });

    res.status(200).json({
      success: true,
      message: 'Route started successfully',
      data: updatedRoute,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Update individual GVP stop status on a route
// @route   POST /api/routes/:id/stops/:gvpId/status
// @access  Private (Worker / Admin)
exports.updateStopStatus = async (req, res, next) => {
  try {
    const { id, gvpId } = req.params;
    const { status, notes } = req.body;

    if (!['PENDING', 'IN_PROGRESS', 'COMPLETED', 'SKIPPED'].includes(status)) {
      return res.status(400).json({ success: false, error: 'Invalid stop status provided' });
    }

    const route = await Route.findById(id);
    if (!route) {
      return res.status(404).json({ success: false, error: 'Route not found' });
    }

    const stop = route.gvpStops.find((s) => s.gvp.toString() === gvpId || s._id.toString() === gvpId);
    if (!stop) {
      return res.status(404).json({ success: false, error: 'GVP stop not found in this route' });
    }

    stop.status = status;
    if (notes) stop.notes = notes;

    if (status === 'IN_PROGRESS') {
      stop.startedAt = stop.startedAt || new Date();
      route.status = 'IN_PROGRESS';
      route.startedAt = route.startedAt || new Date();
    } else if (status === 'COMPLETED') {
      stop.completedAt = new Date();
    }

    // Check if all stops are completed or skipped
    const allFinished = route.gvpStops.every((s) => s.status === 'COMPLETED' || s.status === 'SKIPPED');
    if (allFinished) {
      route.status = 'COMPLETED';
      route.completedAt = new Date();
    } else if (status === 'COMPLETED') {
      // Auto-advance next pending stop to IN_PROGRESS
      const currentIndex = route.gvpStops.findIndex((s) => s.gvp.toString() === gvpId || s._id.toString() === gvpId);
      if (currentIndex !== -1 && currentIndex + 1 < route.gvpStops.length) {
        if (route.gvpStops[currentIndex + 1].status === 'PENDING') {
          route.gvpStops[currentIndex + 1].status = 'IN_PROGRESS';
          route.gvpStops[currentIndex + 1].startedAt = new Date();
        }
      }
    }

    await route.save();

    const updatedRoute = await Route.findById(route._id)
      .populate('worker', 'name email avatarUrl phone')
      .populate({
        path: 'gvpStops.gvp',
        select: 'address location severity status complaintCount notes',
      });

    res.status(200).json({
      success: true,
      message: `Stop status updated to ${status}`,
      data: updatedRoute,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Reassign route to another worker
// @route   PUT /api/routes/:id/reassign
// @access  Private (Admin)
exports.reassignRoute = async (req, res, next) => {
  try {
    const { workerId } = req.body;
    if (!workerId) {
      return res.status(400).json({ success: false, error: 'Please select a new worker' });
    }

    const route = await Route.findById(req.params.id);
    if (!route) {
      return res.status(404).json({ success: false, error: 'Route not found' });
    }

    if (route.status === 'COMPLETED') {
      return res.status(400).json({ success: false, error: 'Completed routes cannot be reassigned' });
    }

    const worker = await User.findById(workerId);
    if (!worker || worker.role !== 'worker') {
      return res.status(404).json({ success: false, error: 'Selected worker is invalid' });
    }

    route.worker = worker._id;
    route.assignedAt = new Date();
    await route.save();

    const updatedRoute = await Route.findById(route._id)
      .populate('worker', 'name email avatarUrl phone')
      .populate({
        path: 'gvpStops.gvp',
        select: 'address location severity status complaintCount notes',
      });

    res.status(200).json({
      success: true,
      message: 'Route reassigned successfully',
      data: updatedRoute,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Cancel route
// @route   PUT /api/routes/:id/cancel
// @access  Private (Admin)
exports.cancelRoute = async (req, res, next) => {
  try {
    const route = await Route.findById(req.params.id);
    if (!route) {
      return res.status(404).json({ success: false, error: 'Route not found' });
    }

    route.status = 'CANCELLED';
    await route.save();

    res.status(200).json({
      success: true,
      message: 'Route cancelled successfully',
      data: route,
    });
  } catch (error) {
    next(error);
  }
};
