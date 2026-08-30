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
