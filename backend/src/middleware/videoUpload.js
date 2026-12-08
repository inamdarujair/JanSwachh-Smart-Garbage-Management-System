const multer = require('multer');
const path = require('path');
const fs = require('fs');
const crypto = require('crypto');

// Dedicated, private storage path for CCTV surveillance videos (isolated from public uploads)
const cctvStorageDir = path.resolve(__dirname, '../../storage/cctv_videos');
if (!fs.existsSync(cctvStorageDir)) {
  fs.mkdirSync(cctvStorageDir, { recursive: true });
}

// Configurable max video size (default 100 MB)
const MAX_VIDEO_SIZE = parseInt(process.env.CCTV_MAX_VIDEO_SIZE_BYTES || String(100 * 1024 * 1024), 10);

const ALLOWED_EXTENSIONS = new Set(['.mp4', '.mov', '.avi', '.mkv']);
const ALLOWED_MIME_TYPES = new Set([
  'video/mp4',
  'video/quicktime',
  'video/x-msvideo',
  'video/x-matroska',
  'video/avi',
  'video/msvideo',
  'application/octet-stream', // often sent by mobile clients for raw video files
]);

const storage = multer.diskStorage({
  destination: function (req, file, cb) {
    cb(null, cctvStorageDir);
  },
  filename: function (req, file, cb) {
    const ext = path.extname(file.originalname).toLowerCase();
    const safeRandom = crypto.randomBytes(16).toString('hex');
    const safeFilename = `cctv_${Date.now()}_${safeRandom}${ext}`;
    cb(null, safeFilename);
  },
});

const fileFilter = (req, file, cb) => {
  const ext = path.extname(file.originalname).toLowerCase();
  if (!ALLOWED_EXTENSIONS.has(ext)) {
    const err = new Error(`Unsupported video format "${ext}". Supported formats are: MP4, MOV, AVI, MKV`);
    err.statusCode = 400;
    return cb(err, false);
  }

  if (file.mimetype && !ALLOWED_MIME_TYPES.has(file.mimetype.toLowerCase())) {
    const err = new Error(`Invalid MIME type "${file.mimetype}". Expected valid video stream.`);
    err.statusCode = 400;
    return cb(err, false);
  }

  cb(null, true);
};

const upload = multer({
  storage,
  limits: {
    fileSize: MAX_VIDEO_SIZE,
  },
  fileFilter,
});

const uploadSingle = upload.single('video');

const uploadVideo = (req, res, next) => {
  uploadSingle(req, res, (err) => {
    if (err) {
      if (err instanceof multer.MulterError) {
        if (err.code === 'LIMIT_FILE_SIZE') {
          return res.status(400).json({
            success: false,
            error: `File size exceeds the limit of ${Math.round(MAX_VIDEO_SIZE / (1024 * 1024))} MB`,
          });
        }
        return res.status(400).json({ success: false, error: err.message });
      }
      return res.status(err.statusCode || 400).json({ success: false, error: err.message });
    }
    next();
  });
};

module.exports = {
  uploadVideo,
  cctvStorageDir,
  MAX_VIDEO_SIZE,
};
