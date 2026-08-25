const SystemConfig = require('../models/SystemConfig');

// @desc    Get system settings
// @route   GET /api/config
// @access  Private (Authenticated users)
const getConfig = async (req, res, next) => {
  try {
    const config = await SystemConfig.getConfig();
    res.status(200).json({
      success: true,
      data: config,
    });
  } catch (error) {
    next(error);
  }
};

// @desc    Update system settings
// @route   PUT /api/config
// @access  Private (Admin only)
const updateConfig = async (req, res, next) => {
  try {
    if (req.user.role !== 'admin') {
      return res.status(403).json({ success: false, error: 'Only admins can update system settings' });
    }

    const { allowWorkerSelfAssignment, maxActiveTasksPerWorker } = req.body;
    const config = await SystemConfig.getConfig();

    if (typeof allowWorkerSelfAssignment === 'boolean') {
      config.allowWorkerSelfAssignment = allowWorkerSelfAssignment;
    }

    if (typeof maxActiveTasksPerWorker === 'number' && maxActiveTasksPerWorker > 0) {
      config.maxActiveTasksPerWorker = maxActiveTasksPerWorker;
    }

    await config.save();

    res.status(200).json({
      success: true,
      data: config,
    });
  } catch (error) {
    next(error);
  }
};

module.exports = {
  getConfig,
  updateConfig,
};
