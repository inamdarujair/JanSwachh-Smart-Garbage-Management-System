const express = require('express');
const router = express.Router();
const healthRouter = require('./health');
const authRouter = require('./auth');
const complaintRouter = require('./complaintRoutes');
const gvpRouter = require('./gvpRoutes');
const verificationRouter = require('./verificationRoutes');
const configRouter = require('./configRoutes');
const routeRouter = require('./routeRoutes');
const adminRouter = require('./adminRoutes');
const stubRouter = require('./stubRouter');
const chatbotRouter = require('./chatbotRoutes');
const quizRouter = require('./quizRoutes');
const cctvRouter = require('./cctvRoutes');
const { getAiServiceUrl } = require('../config/aiClient');
const { protect, authorize } = require('../middleware/auth');
const upload = require('../middleware/upload');
const User = require('../models/User');

// Health check (public)
router.use('/health', healthRouter);

// Auth (Phase 2)
router.use('/api/auth', authRouter);

// Admin Management
router.use('/api/admin', adminRouter);

// System Config
router.use('/api/config', configRouter);

// Verification (Phase 3)
router.use('/api/verification', verificationRouter);

// Users — protected profile endpoint (Phase 2)
router.get('/api/users/profile', protect, async (req, res, next) => {
  try {
    const user = await User.findById(req.user.id).lean();
    if (!user) {
      return res.status(404).json({ success: false, error: 'User not found' });
    }
    user.id = user._id.toString();
    delete user.password;

    if (user.role === 'worker') {
      const GVP = require('../models/GVP');
      const Complaint = require('../models/Complaint');
      const assignedGvpCount = await GVP.countDocuments({ assignedWorker: user._id });
      const activeGvpCount = await GVP.countDocuments({ assignedWorker: user._id, status: { $ne: 'resolved' } });
      const assignedComplaintCount = await Complaint.countDocuments({ assignedWorker: user._id });
      const completedTaskCount = await Complaint.countDocuments({ assignedWorker: user._id, status: 'Resolved' });
      const inProgressTaskCount = await Complaint.countDocuments({ assignedWorker: user._id, status: 'In Progress' });
      const pendingTaskCount = await Complaint.countDocuments({ assignedWorker: user._id, status: { $nin: ['Resolved', 'In Progress'] } });
      const totalTasks = assignedGvpCount + assignedComplaintCount;
      const completionRate = totalTasks > 0 ? Math.round((completedTaskCount / totalTasks) * 100) : 100;
      const activeTasks = pendingTaskCount + inProgressTaskCount + activeGvpCount;
      let workload = 'LOW';
      if (activeTasks >= 8) workload = 'HIGH';
      else if (activeTasks >= 4) workload = 'MEDIUM';

      user.experience = user.experience || 0;
      user.dutyStatus = user.dutyStatus || 'ON_DUTY';
      user.assignedGvpCount = assignedGvpCount;
      user.activeGvpCount = activeGvpCount;
      user.assignedComplaintCount = assignedComplaintCount;
      user.completedTaskCount = completedTaskCount;
      user.inProgressTaskCount = inProgressTaskCount;
      user.pendingTaskCount = pendingTaskCount;
      user.activeTasks = activeTasks;
      user.completionRate = completionRate;
      user.workload = workload;
    }

    res.status(200).json({ success: true, user });
  } catch (error) {
    next(error);
  }
});

// Admin-only: list all users
router.get('/api/users', protect, authorize('admin'), async (req, res, next) => {
  try {
    const filter = {};
    if (req.query.role) filter.role = req.query.role;
    const users = await User.find(filter).select('-password').sort({ createdAt: -1 }).lean();
    
    const GVP = require('../models/GVP');
    const Complaint = require('../models/Complaint');

    const usersWithCounts = await Promise.all(users.map(async (u) => {
      if (u.role === 'worker') {
        const assignedGvpCount = await GVP.countDocuments({ assignedWorker: u._id });
        const activeGvpCount = await GVP.countDocuments({ assignedWorker: u._id, status: { $ne: 'resolved' } });
        const assignedComplaintCount = await Complaint.countDocuments({ assignedWorker: u._id });
        const completedTaskCount = await Complaint.countDocuments({ assignedWorker: u._id, status: 'Resolved' });
        const inProgressTaskCount = await Complaint.countDocuments({ assignedWorker: u._id, status: 'In Progress' });
        const pendingTaskCount = await Complaint.countDocuments({ assignedWorker: u._id, status: { $nin: ['Resolved', 'In Progress'] } });
        const totalTasks = assignedGvpCount + assignedComplaintCount;
        const completionRate = totalTasks > 0 ? Math.round((completedTaskCount / totalTasks) * 100) : 100;
        const activeTasks = pendingTaskCount + inProgressTaskCount + activeGvpCount;
        let workload = 'LOW';
        if (activeTasks >= 8) workload = 'HIGH';
        else if (activeTasks >= 4) workload = 'MEDIUM';

        return {
          ...u,
          id: u._id.toString(),
          experience: u.experience || 0,
          assignedGvpCount,
          activeGvpCount,
          assignedComplaintCount,
          completedTaskCount,
          inProgressTaskCount,
          pendingTaskCount,
          activeTasks,
          completionRate,
          workload,
        };
      }
      return { ...u, id: u._id.toString() };
    }));

    res.status(200).json({ success: true, count: usersWithCounts.length, users: usersWithCounts });
  } catch (error) {
    next(error);
  }
});

// Admin Stats — Real MongoDB metrics calculation
router.get('/api/admin/stats', protect, authorize('admin'), async (req, res, next) => {
  try {
    const GVP = require('../models/GVP');
    const Complaint = require('../models/Complaint');
    const Verification = require('../models/Verification');

    const totalWorkers = await User.countDocuments({ role: 'worker' });
    const activeWorkers = await User.countDocuments({ role: 'worker', active: { $ne: false } });
    const totalGvps = await GVP.countDocuments({});
    const activeGvps = await GVP.countDocuments({ status: 'active' });
    const openComplaints = await Complaint.countDocuments({ status: { $ne: 'Resolved' } });
    const totalComplaints = await Complaint.countDocuments({});
    const resolvedComplaints = await Complaint.countDocuments({ status: 'Resolved' });

    const totalVerifications = await Verification.countDocuments({});
    const passedVerifications = await Verification.countDocuments({ $or: [{ verified: true }, { aiResult: 'pass' }] });

    let cleanlinessScore = 0;
    if (totalVerifications > 0) {
      cleanlinessScore = Math.round((passedVerifications / totalVerifications) * 100);
    } else if (totalComplaints > 0) {
      cleanlinessScore = Math.round((resolvedComplaints / totalComplaints) * 100);
    }

    const aiVerificationPassRate = totalVerifications > 0 ? Math.round((passedVerifications / totalVerifications) * 100) : 100;

    res.status(200).json({
      success: true,
      data: {
        totalGvps,
        activeGvps,
        totalComplaints,
        openComplaints,
        resolvedComplaints,
        totalWorkers,
        activeWorkers,
        cleanlinessScore,
        aiVerificationPassRate,
        totalVerifications,
        passedVerifications,
      },
    });
  } catch (error) {
    next(error);
  }
});

// Admin Recent Activity Endpoint
router.get('/api/admin/activity', protect, authorize('admin'), async (req, res, next) => {
  try {
    const Complaint = require('../models/Complaint');
    const GVP = require('../models/GVP');
    const Verification = require('../models/Verification');

    const recentComplaints = await Complaint.find().sort({ createdAt: -1 }).limit(4).lean();
    const recentVerifications = await Verification.find().sort({ createdAt: -1 }).limit(3).lean();
    const recentGvps = await GVP.find().sort({ updatedAt: -1 }).limit(3).lean();

    const activities = [];

    for (const c of recentComplaints) {
      activities.push({
        id: c._id.toString(),
        type: 'complaint',
        title: `Complaint '${c.category}' submitted`,
        description: c.description || 'New complaint logged',
        timestamp: c.createdAt,
        icon: 'report_rounded',
      });
    }

    for (const v of recentVerifications) {
      activities.push({
        id: v._id.toString(),
        type: 'verification',
        title: v.verified ? 'AI Verification Passed' : 'AI Verification Analyzed',
        description: v.remarks || (v.verified ? 'Garbage area cleaned and verified' : 'Verification failed'),
        timestamp: v.createdAt || v.updatedAt,
        icon: v.verified ? 'verified_rounded' : 'warning_rounded',
      });
    }

    for (const g of recentGvps) {
      activities.push({
        id: g._id.toString(),
        type: 'gvp',
        title: `GVP ${g.status.toUpperCase()} — ${g.title || 'Location'}`,
        description: `${g.complaintCount || 0} complaints associated`,
        timestamp: g.updatedAt || g.createdAt,
        icon: 'location_on_rounded',
      });
    }

    activities.sort((a, b) => new Date(b.timestamp) - new Date(a.timestamp));

    res.status(200).json({
      success: true,
      count: activities.length,
      data: activities.slice(0, 7),
    });
  } catch (error) {
    next(error);
  }
});

// Admin System Health Endpoint
router.get('/api/admin/system-health', protect, authorize('admin'), async (req, res, next) => {
  try {
    const mongoose = require('mongoose');
    const axios = require('axios');

    const dbState = mongoose.connection.readyState;
    const mongoStatus = dbState === 1 ? 'Online' : 'Degraded';

    let aiStatus = 'Offline';
    let aiDetails = 'FastAPI Service unreachable';
    const AI_SERVICE_URL = getAiServiceUrl();
    try {
      const aiRes = await axios.get(`${AI_SERVICE_URL}/health`, { timeout: 2500 });
      if (aiRes.status === 200) {
        aiStatus = 'Online';
        aiDetails = 'FastAPI Microservice Active';
      }
    } catch (e) {
      aiDetails = 'AI service offline';
    }

    const geminiConfigured = Boolean(process.env.GEMINI_API_KEY || aiStatus === 'Online');
    const geminiStatus = geminiConfigured ? 'Online' : 'Degraded';
    const cloudinaryStatus = process.env.CLOUDINARY_CLOUD_NAME ? 'Online (Cloudinary)' : 'Online (Local Storage)';

    res.status(200).json({
      success: true,
      data: {
        backendApi: { status: 'Online', details: 'Express REST Server Active' },
        mongoDb: { status: mongoStatus, details: dbState === 1 ? 'MongoDB Atlas Connected' : 'Database Disconnected' },
        aiService: { status: aiStatus, details: aiDetails },
        gemini: { status: geminiStatus, details: 'Gemini Multimodal Vision API' },
        cloudinary: { status: 'Online', details: cloudinaryStatus },
      },
    });
  } catch (error) {
    next(error);
  }
});

// Update profile name / avatar
router.put('/api/users/profile', protect, async (req, res, next) => {
  try {
    const { name, avatarUrl } = req.body;
    const user = await User.findById(req.user.id);
    if (!user) {
      return res.status(404).json({ success: false, error: 'User not found' });
    }

    if (name) user.name = name;
    if (avatarUrl !== undefined) user.avatarUrl = avatarUrl;

    await user.save();

    const updatedUser = user.toObject();
    updatedUser.id = updatedUser._id.toString();
    delete updatedUser.password;

    res.status(200).json({ success: true, user: updatedUser });
  } catch (error) {
    next(error);
  }
});

// Upload profile photo
router.post('/api/users/profile/photo', protect, upload.single('photo'), async (req, res, next) => {
  try {
    if (!req.file) {
      return res.status(400).json({ success: false, error: 'Please upload an image file' });
    }
    const user = await User.findById(req.user.id);
    if (!user) {
      return res.status(404).json({ success: false, error: 'User not found' });
    }

    const imageUrl = req.file.path ? (req.file.path.startsWith('http') ? req.file.path : `/uploads/${req.file.filename}`) : `/uploads/${req.file.filename}`;
    user.avatarUrl = imageUrl;
    await user.save();

    const updatedUser = user.toObject();
    updatedUser.id = updatedUser._id.toString();
    delete updatedUser.password;

    res.status(200).json({ success: true, user: updatedUser });
  } catch (error) {
    next(error);
  }
});

// Remove profile photo
router.delete('/api/users/profile/photo', protect, async (req, res, next) => {
  try {
    const user = await User.findById(req.user.id);
    if (!user) {
      return res.status(404).json({ success: false, error: 'User not found' });
    }

    user.avatarUrl = null;
    await user.save();

    const updatedUser = user.toObject();
    updatedUser.id = updatedUser._id.toString();
    delete updatedUser.password;

    res.status(200).json({ success: true, user: updatedUser });
  } catch (error) {
    next(error);
  }
});

// Change Password
router.put('/api/users/change-password', protect, async (req, res, next) => {
  try {
    const bcrypt = require('bcryptjs');
    const { currentPassword, newPassword } = req.body;

    if (!currentPassword || !newPassword) {
      return res.status(400).json({ success: false, error: 'Please provide current and new password' });
    }
    if (newPassword.length < 6) {
      return res.status(400).json({ success: false, error: 'New password must be at least 6 characters long' });
    }

    const user = await User.findById(req.user.id);
    if (!user) {
      return res.status(404).json({ success: false, error: 'User not found' });
    }

    const isMatch = await bcrypt.compare(currentPassword, user.password);
    if (!isMatch) {
      return res.status(400).json({ success: false, error: 'Current password is incorrect' });
    }

    const salt = await bcrypt.genSalt(10);
    user.password = await bcrypt.hash(newPassword, salt);
    await user.save();

    res.status(200).json({ success: true, message: 'Password updated successfully' });
  } catch (error) {
    next(error);
  }
});

router.use('/api/complaints', complaintRouter);
router.use('/api/gvp', gvpRouter);
router.use('/api/gvps', gvpRouter);
router.use('/api/assignments', stubRouter('assignments', 'Phase 5'));
router.use('/api/routes', routeRouter);
router.use('/api/cctv', cctvRouter);
router.use('/api/weather', stubRouter('weather', 'Phase 7'));
router.use('/api/notifications', stubRouter('notifications', 'Phase 7'));
router.use('/api/analytics', stubRouter('analytics', 'Phase 10'));
router.use('/api/chatbot', chatbotRouter);
router.use('/api/quiz', quizRouter);

// 404 handler
router.use('*', (req, res) => {
  res.status(404).json({ success: false, error: `Route ${req.method} ${req.originalUrl} not found` });
});

module.exports = router;
