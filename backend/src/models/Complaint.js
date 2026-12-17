const mongoose = require('mongoose');

const complaintSchema = new mongoose.Schema(
  {
    citizen: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },
    assignedWorker: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    category: {
      type: String,
      enum: ['General Waste', 'Recyclables', 'Hazardous', 'Organic', 'Other'],
      required: true,
    },
    description: {
      type: String,
      required: true,
    },
    address: {
      type: String,
      default: '',
    },
    location: {
      type: {
        type: String,
        enum: ['Point'],
        required: true,
        default: 'Point'
      },
      coordinates: {
        type: [Number], // [longitude, latitude]
        required: true,
      }
    },
    imageUrl: {
      type: String,
      required: true,
    },
    status: {
      type: String,
      enum: ['Submitted', 'Assigned', 'In Progress', 'Cleaning', 'Resolved'],
      default: 'Submitted',
    },
    priority: {
      type: String,
      enum: ['Low', 'Medium', 'High'],
      default: 'Medium',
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
    sourceType: {
      type: String,
      enum: ['CITIZEN', 'CCTV'],
      default: 'CITIZEN',
    },
    cctvDetection: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'CctvDetection',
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
    aiAnalysis: {
      wasteIdentified: { type: Boolean, default: null },
      garbageType: { type: String, default: '' },
      cleanlinessAssessment: { type: String, default: '' },
      severity: { type: String, default: '' },
      suggestedAction: { type: String, default: '' },
      confidence: { type: Number, default: null },
      unclear: { type: Boolean, default: false },
      modelUsed: { type: String, default: '' },
    },
  },
  {
    timestamps: true,
  }
);

// 2dsphere index for location-based queries
complaintSchema.index({ location: '2dsphere' });

// Indexes for fast worker-specific assignment lookups
complaintSchema.index({ assignedWorker: 1 });
complaintSchema.index({ assignedWorker: 1, status: 1 });
complaintSchema.index({ cctvDetection: 1 }, { sparse: true });
complaintSchema.index({ sourceType: 1 });

const Complaint = mongoose.model('Complaint', complaintSchema);

module.exports = Complaint;
