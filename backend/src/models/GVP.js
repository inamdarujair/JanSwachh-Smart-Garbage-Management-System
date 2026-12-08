const mongoose = require('mongoose');

const gvpSchema = new mongoose.Schema(
  {
    // GeoJSON location for geospatial queries
    location: {
      type: {
        type: String,
        enum: ['Point'],
        required: true,
        default: 'Point',
      },
      coordinates: {
        type: [Number], // [longitude, latitude]
        required: true,
      },
    },

    // Human-readable address / label
    address: {
      type: String,
      default: '',
    },

    // Status lifecycle: recommended → active / rejected
    status: {
      type: String,
      enum: ['recommended', 'active', 'rejected', 'resolved'],
      default: 'recommended',
    },

    // Severity level assigned during detection
    severity: {
      type: String,
      enum: ['Low', 'Medium', 'High', 'Critical'],
      default: 'Medium',
    },

    // The complaints that triggered this GVP detection
    sourceComplaints: [
      {
        type: mongoose.Schema.Types.ObjectId,
        ref: 'Complaint',
      },
    ],

    // How many complaints fell within the detection radius
    complaintCount: {
      type: Number,
      default: 0,
    },

    // Direct worker assignment (Phase 4)
    assignedWorker: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },

    // Admin who accepted/rejected
    reviewedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },

    // Timestamp when admin reviewed
    reviewedAt: {
      type: Date,
      default: null,
    },

    // Optional admin notes
    notes: {
      type: String,
      default: '',
    },

    assignedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    assignedAt: {
      type: Date,
      default: null,
    },
    assignmentSource: {
      type: String,
      enum: ['OFFICER', 'WORKER_SELF', 'WORKER_RELEASE', null],
      default: null,
    },
    reviewStatus: {
      type: String,
      enum: ['UNDER_REVIEW', 'APPROVED', 'REJECTED', 'REASSIGNED'],
      default: 'UNDER_REVIEW',
    },
    reviewedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    reviewedAt: {
      type: Date,
      default: null,
    },
    reviewReason: {
      type: String,
      default: null,
    },
    reassignedTo: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    reassignedAt: {
      type: Date,
      default: null,
    },
    assignmentHistory: [
      {
        worker: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
        assignedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
        source: { type: String, enum: ['OFFICER', 'WORKER_SELF', 'WORKER_RELEASE'] },
        assignedAt: { type: Date, default: Date.now },
        releasedAt: { type: Date, default: null },
        action: { type: String, enum: ['ASSIGNED', 'REASSIGNED', 'SELF_CLAIMED', 'RELEASED'] },
        reason: { type: String, default: null },
        details: { type: String, default: null },
        previousStatus: { type: String, default: null },
        currentStatus: { type: String, default: null },
        reviewStatus: { type: String, enum: ['UNDER_REVIEW', 'APPROVED', 'REJECTED', 'REASSIGNED'], default: 'UNDER_REVIEW' },
        reviewedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
        reviewedAt: { type: Date, default: null },
        reviewReason: { type: String, default: null },
      },
    ],
  },
  {
    timestamps: true,
  }
);

// 2dsphere index for location-based queries
gvpSchema.index({ location: '2dsphere' });

// Indexes for fast status & worker lookups
gvpSchema.index({ status: 1 });
gvpSchema.index({ assignedWorker: 1 });
gvpSchema.index({ assignedWorker: 1, status: 1 });

const GVP = mongoose.model('GVP', gvpSchema);

module.exports = GVP;
