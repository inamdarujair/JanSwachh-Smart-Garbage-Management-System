const mongoose = require('mongoose');

const verificationSchema = new mongoose.Schema(
  {
    complaintId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Complaint',
      default: null,
    },
    gvpId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'GVP',
      default: null,
    },
    workerId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },
    beforeImageUrl: {
      type: String,
      required: true,
    },
    afterImageUrl: {
      type: String,
      required: true,
    },
    aiResult: {
      type: String,
      enum: ['pass', 'fail', 'pending'],
      default: 'pending',
    },
    status: {
      type: String,
      enum: ['pending', 'verified', 'needs_review', 'rejected', 'uncertain'],
      default: 'pending',
    },
    estimatedReductionPercentage: {
      type: Number,
      default: null,
    },
    imagesComparable: {
      type: Boolean,
      default: true,
    },
    beforeAnalysis: {
      type: String,
      default: '',
    },
    afterAnalysis: {
      type: String,
      default: '',
    },
    explanation: {
      type: String,
      default: '',
    },
    needsManualReview: {
      type: Boolean,
      default: false,
    },
    modelUsed: {
      type: String,
      default: '',
    },
    manualReviewedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    manualReviewedAt: {
      type: Date,
      default: null,
    },
    manualReviewNote: {
      type: String,
      default: '',
    },
    confidence: {
      type: Number,
      default: 0.0,
    },
    garbageBefore: {
      type: Number,
      default: 0,
    },
    garbageAfter: {
      type: Number,
      default: 0,
    },
    verified: {
      type: Boolean,
      default: false,
    },
    remarks: {
      type: String,
      default: '',
    },
    cleaningStartedAt: {
      type: Date,
      default: null,
    },
    cleaningCompletedAt: {
      type: Date,
      default: null,
    },
  },
  {
    timestamps: true,
  }
);

module.exports = mongoose.model('Verification', verificationSchema);
