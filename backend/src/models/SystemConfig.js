const mongoose = require('mongoose');

const systemConfigSchema = new mongoose.Schema(
  {
    key: {
      type: String,
      required: true,
      unique: true,
      default: 'default_config',
    },
    allowWorkerSelfAssignment: {
      type: Boolean,
      default: true,
    },
    maxActiveTasksPerWorker: {
      type: Number,
      default: 10,
    },
  },
  {
    timestamps: true,
  }
);

// Helper static method to get or initialize default system config
systemConfigSchema.statics.getConfig = async function () {
  let config = await this.findOne({ key: 'default_config' });
  if (!config) {
    config = await this.create({
      key: 'default_config',
      allowWorkerSelfAssignment: true,
      maxActiveTasksPerWorker: 10,
    });
  } else if (config.maxActiveTasksPerWorker === undefined || config.maxActiveTasksPerWorker === null) {
    config.maxActiveTasksPerWorker = 10;
    await config.save();
  }
  return config;
};

const SystemConfig = mongoose.model('SystemConfig', systemConfigSchema);

module.exports = SystemConfig;
