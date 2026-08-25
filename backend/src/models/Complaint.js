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
      enum: ['OFFICER', 'WORKER_SELF', null],
      default: null,
    },
    assignmentHistory: [
      {
        worker: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
        assignedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
        source: { type: String, enum: ['OFFICER', 'WORKER_SELF'] },
        assignedAt: { type: Date, default: Date.now },
        action: { type: String, enum: ['ASSIGNED', 'REASSIGNED', 'SELF_CLAIMED'] },
      },
    ],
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

const Complaint = mongoose.model('Complaint', complaintSchema);

module.exports = Complaint;
