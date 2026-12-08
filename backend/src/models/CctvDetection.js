const mongoose = require('mongoose');

const cctvDetectionSchema = new mongoose.Schema(
  {
    video: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'CctvVideo',
      required: true,
      index: true,
    },
    cameraSource: {
      type: String,
      required: true,
      trim: true,
    },
    associatedGvp: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'GVP',
      default: null,
      index: true,
    },
    category: {
      type: String,
      enum: ['garbage_accumulation', 'potential_dumping'],
      required: true,
    },
    confidence: {
      type: Number,
      required: true,
      min: 0.0,
      max: 1.0,
    },
    timestampSeconds: {
      type: Number,
      required: true,
    },
    frameNumber: {
      type: Number,
      default: null,
    },
    snapshotPath: {
      type: String,
      default: null,
    },
    rawModelResponse: {
      type: mongoose.Schema.Types.Mixed,
      default: null,
    },
    reviewStatus: {
      type: String,
      enum: ['UNDER_REVIEW', 'APPROVED', 'REJECTED'],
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
    reviewNotes: {
      type: String,
      default: null,
    },
    complaint: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Complaint',
      default: null,
    },
    complaintStatus: {
      type: String,
      enum: ['NONE', 'DRAFT', 'CREATED', 'REJECTED'],
      default: 'NONE',
    },
    incidentGroup: {
      type: String,
      default: null,
      index: true,
    },
    idempotencyKey: {
      type: String,
      unique: true,
      sparse: true,
    },
  },
  {
    timestamps: true,
  }
);

cctvDetectionSchema.index({ video: 1, incidentGroup: 1 });

cctvDetectionSchema.index({ video: 1, timestampSeconds: 1 });
cctvDetectionSchema.index({ category: 1 });
cctvDetectionSchema.index({ reviewStatus: 1 });
cctvDetectionSchema.index({ complaintStatus: 1 });
cctvDetectionSchema.index({ createdAt: -1 });

module.exports = mongoose.model('CctvDetection', cctvDetectionSchema);
