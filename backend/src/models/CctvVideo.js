const mongoose = require('mongoose');

const cctvVideoSchema = new mongoose.Schema(
  {
    fileName: {
      type: String,
      required: true,
      trim: true,
    },
    originalName: {
      type: String,
      required: true,
      trim: true,
    },
    fileSize: {
      type: Number,
      required: true,
    },
    mimeType: {
      type: String,
      required: true,
    },
    storagePath: {
      type: String,
      required: true,
    },
    cameraSource: {
      type: String,
      required: true,
      trim: true,
    },
    description: {
      type: String,
      default: '',
      trim: true,
    },
    associatedGvp: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'GVP',
      default: null,
    },
    status: {
      type: String,
      enum: ['staged', 'queued', 'processing', 'completed', 'failed'],
      default: 'staged',
    },
    processingError: {
      type: String,
      default: null,
    },
    retryCount: {
      type: Number,
      default: 0,
    },
    maxRetries: {
      type: Number,
      default: 3,
    },
    uploadedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },
    recordedAt: {
      type: Date,
      default: Date.now,
    },
    startedAt: {
      type: Date,
      default: null,
    },
    completedAt: {
      type: Date,
      default: null,
    },
    fps: {
      type: Number,
      default: null,
    },
    durationSeconds: {
      type: Number,
      default: null,
    },
    frameCount: {
      type: Number,
      default: null,
    },
  },
  {
    timestamps: true,
  }
);

cctvVideoSchema.index({ status: 1 });
cctvVideoSchema.index({ cameraSource: 1 });
cctvVideoSchema.index({ associatedGvp: 1 });
cctvVideoSchema.index({ createdAt: -1 });

module.exports = mongoose.model('CctvVideo', cctvVideoSchema);
