const axios = require('axios');
const path = require('path');
const CctvVideo = require('../models/CctvVideo');
const CctvDetection = require('../models/CctvDetection');
const Complaint = require('../models/Complaint');
const GVP = require('../models/GVP');

const FASTAPI_URL = (process.env.FASTAPI_URL || 'http://127.0.0.1:8000').replace(/^http:\/\/localhost(?=[:/]|$)/i, 'http://127.0.0.1');
const JOB_TIMEOUT_MS = 5 * 60 * 1000; // 5 minutes timeout before recovering stalled jobs

let isWorkerRunning = false;
let workerTimer = null;

class CctvJobService {
  /**
   * Initializes background worker and recovers any stalled jobs from previous restarts.
   */
  static startWorker() {
    if (workerTimer) return;
    console.log('[CCTV JOB WORKER] Initializing durable background worker...');
    this.recoverStalledJobs();
    workerTimer = setInterval(() => {
      this.tick();
    }, 4000);
  }

  static stopWorker() {
    if (workerTimer) {
      clearInterval(workerTimer);
      workerTimer = null;
    }
  }

  /**
   * Recovers jobs that were left in 'processing' state when server crashed or restarted.
   */
  static async recoverStalledJobs() {
    try {
      const timeoutThreshold = new Date(Date.now() - JOB_TIMEOUT_MS);
      const stalledVideos = await CctvVideo.find({
        status: 'processing',
        startedAt: { $lt: timeoutThreshold },
      });

      for (const video of stalledVideos) {
        if (video.retryCount < video.maxRetries) {
          console.warn(`[CCTV JOB WORKER] Recovering stalled job for video ${video._id} (retry ${video.retryCount + 1}/${video.maxRetries})`);
          video.status = 'queued';
          video.retryCount += 1;
          await video.save();
        } else {
          console.error(`[CCTV JOB WORKER] Job for video ${video._id} timed out and exceeded max retries. Marking failed.`);
          video.status = 'failed';
          video.processingError = 'Job execution timed out and exceeded max retries';
          await video.save();
        }
      }
    } catch (err) {
      console.error('[CCTV JOB WORKER] Error recovering stalled jobs:', err.message);
    }
  }

  /**
   * Enqueues a video for asynchronous processing.
   */
  static async enqueueVideo(videoId) {
    const video = await CctvVideo.findById(videoId);
    if (!video) throw new Error('Video not found');

    video.status = 'queued';
    video.processingError = null;
    await video.save();

    // Trigger immediate tick without blocking caller
    setImmediate(() => this.tick());
    return video;
  }

  /**
   * Single worker tick processing one queued video job at a time.
   */
  static async tick() {
    if (isWorkerRunning) return;
    isWorkerRunning = true;

    try {
      const nextJob = await CctvVideo.findOneAndUpdate(
        { status: 'queued' },
        { status: 'processing', startedAt: new Date() },
        { sort: { createdAt: 1 }, new: true }
      );

      if (!nextJob) {
        isWorkerRunning = false;
        return;
      }

      await this.processVideo(nextJob);
    } catch (err) {
      console.error('[CCTV JOB WORKER] Worker tick error:', err);
    } finally {
      isWorkerRunning = false;
    }
  }

  /**
   * Processes a video through the AI service and persists detections & complaints.
   */
  static async processVideo(video) {
    console.log(`[CCTV JOB WORKER] Beginning video processing: ${video.fileName} (${video._id})`);

    try {
      const absolutePath = path.resolve(video.storagePath);
      const payload = {
        video_path: absolutePath,
        camera_id: video.cameraSource,
        gvp_id: video.associatedGvp ? video.associatedGvp.toString() : null,
        sample_interval_seconds: 2.0,
      };

      const aiResponse = await axios.post(`${FASTAPI_URL}/ai/cctv-analyze`, payload, {
        timeout: 90000, // 90 seconds timeout for video analysis
      });

      const data = aiResponse.data;
      if (!data.success) {
        throw new Error(data.summary || 'AI service returned failure');
      }

      // 1. Update Video Metadata
      video.fps = data.fps || 0;
      video.durationSeconds = data.duration_seconds || 0;
      video.frameCount = data.total_frames || 0;

      // 2. Persist Detections Idempotently with Smart Incident Grouping
      const rawDetections = data.detections || [];
      // Sort detections chronologically
      const sortedDetections = [...rawDetections].sort((a, b) => a.timestamp_seconds - b.timestamp_seconds);

      // Cluster adjacent detections into temporal incident groups per category (24-second window)
      const clusters = { garbage_accumulation: [], potential_dumping: [] };
      for (const det of sortedDetections) {
        const cat = det.category || 'garbage_accumulation';
        if (!clusters[cat]) clusters[cat] = [];
        const catClusters = clusters[cat];
        let placed = false;
        if (catClusters.length > 0) {
          const lastCluster = catClusters[catClusters.length - 1];
          const lastDet = lastCluster[lastCluster.length - 1];
          if (Math.abs(det.timestamp_seconds - lastDet.timestamp_seconds) <= 24) {
            lastCluster.push(det);
            placed = true;
          }
        }
        if (!placed) {
          catClusters.push([det]);
        }
      }

      // Assign incidentGroup to each detection
      for (const cat of Object.keys(clusters)) {
        clusters[cat].forEach((cluster, clusterIdx) => {
          const groupId = `INC-${video._id}-${cat}-${clusterIdx + 1}`;
          cluster.forEach((d) => {
            d._incidentGroup = groupId;
          });
        });
      }

      for (const det of sortedDetections) {
        // Prevent duplicate detections from adjacent frames: bucket timestamp by 8-second intervals
        const timeBucket = Math.floor(det.timestamp_seconds / 8);
        const idempotencyKey = `${video._id}_${det.category}_${timeBucket}`;
        const incidentGroup = det._incidentGroup || `INC-${video._id}-${det.category}-1`;

        try {
          let detectionDoc = await CctvDetection.findOne({ idempotencyKey });

          if (!detectionDoc) {
            detectionDoc = new CctvDetection({
              video: video._id,
              cameraSource: video.cameraSource,
              associatedGvp: video.associatedGvp || null,
              category: det.category,
              confidence: det.confidence,
              timestampSeconds: det.timestamp_seconds,
              frameNumber: det.frame_number,
              snapshotPath: det.snapshot_url || null,
              rawModelResponse: det.raw_response || null,
              reviewStatus: 'UNDER_REVIEW',
              incidentGroup,
              idempotencyKey,
            });

            // Safe System Draft Complaint Integration:
            // High confidence (>=0.75) and GVP present
            if (det.confidence >= 0.75 && video.associatedGvp) {
              const draftComplaint = await this.safeCreateDraftComplaint({
                video,
                detection: detectionDoc,
                category: det.category,
                confidence: det.confidence,
                snapshotUrl: det.snapshot_url,
              });

              if (draftComplaint) {
                detectionDoc.complaint = draftComplaint._id;
                detectionDoc.complaintStatus = 'DRAFT';
              }
            }

            await detectionDoc.save();
          } else if (!detectionDoc.incidentGroup) {
            detectionDoc.incidentGroup = incidentGroup;
            await detectionDoc.save();
          }
        } catch (insertErr) {
          // Gracefully catch duplicate key collisions on concurrent workers
          if (insertErr.code === 11000) {
            console.warn(`[CCTV JOB WORKER] Idempotency collision on key ${idempotencyKey}, safely handled.`);
          } else {
            throw insertErr;
          }
        }
      }

      // 4. Mark Video Completed
      video.status = 'completed';
      video.completedAt = new Date();
      video.processingError = null;
      await video.save();

      console.log(`[CCTV JOB WORKER] Successfully finished processing video ${video._id}. Found ${sortedDetections.length} frames.`);
    } catch (err) {
      console.error(`[CCTV JOB WORKER] Video processing failed for ${video._id}:`, err.message);

      video.retryCount += 1;
      video.processingError = err.response?.data?.detail || err.message;

      if (video.retryCount < video.maxRetries) {
        console.warn(`[CCTV JOB WORKER] Re-queueing video ${video._id} for retry ${video.retryCount}/${video.maxRetries}`);
        video.status = 'queued';
      } else {
        console.error(`[CCTV JOB WORKER] Video ${video._id} exceeded max retries. Setting failed.`);
        video.status = 'failed';
      }

      await video.save();
    }
  }

  /**
   * Safely creates an Admin-reviewable draft complaint in MongoDB.
   * Enforces deduplication and preserves existing citizen complaint rules.
   */
  static async safeCreateDraftComplaint({
    video,
    detection,
    category,
    confidence,
    snapshotUrl,
    customLocation = null,
    reviewerId = null,
    isApproved = false,
  }) {
    try {
      // 1. Sibling Incident Group Deduplication: Check if any sibling in the same group already has a linked complaint
      if (detection.incidentGroup) {
        const siblingWithComplaint = await CctvDetection.findOne({
          video: video._id,
          incidentGroup: detection.incidentGroup,
          complaint: { $ne: null },
        }).populate('complaint');

        if (siblingWithComplaint && siblingWithComplaint.complaint) {
          console.log(`[CCTV JOB WORKER] Linked existing complaint ${siblingWithComplaint.complaint._id} from incident group sibling.`);
          return siblingWithComplaint.complaint;
        }
      }

      // 2. Direct duplicate prevention on this detection
      const existingDirect = await Complaint.findOne({ cctvDetection: detection._id });
      if (existingDirect) {
        console.log(`[CCTV JOB WORKER] Found pre-existing complaint ${existingDirect._id} for detection ${detection._id}.`);
        return existingDirect;
      }

      // 3. Resolve location
      let coordinates = null;
      let address = 'Surveillance Hotspot Area';

      if (customLocation && customLocation.coordinates && customLocation.coordinates.length === 2) {
        coordinates = customLocation.coordinates;
        if (customLocation.address) address = customLocation.address;
      } else if (video.associatedGvp) {
        const gvp = await GVP.findById(video.associatedGvp);
        if (gvp && gvp.location && gvp.location.coordinates) {
          coordinates = gvp.location.coordinates;
          address = gvp.address || address;
        }
      }

      if (!coordinates) {
        console.warn('[CCTV JOB WORKER] Cannot create complaint without valid location coordinates or GVP.');
        return null;
      }

      // 4. Spatial Deduplication: check if an open complaint exists within 50m in the last 24h
      const oneDayAgo = new Date(Date.now() - 24 * 60 * 60 * 1000);
      try {
        const existingNearby = await Complaint.findOne({
          location: {
            $nearSphere: {
              $geometry: {
                type: 'Point',
                coordinates,
              },
              $maxDistance: 50, // 50 meters
            },
          },
          status: { $ne: 'Resolved' },
          createdAt: { $gte: oneDayAgo },
        });

        if (existingNearby) {
          console.log(`[CCTV JOB WORKER] Duplicate complaint prevented. Found active complaint ${existingNearby._id} within 50m.`);
          return existingNearby;
        }
      } catch (geoErr) {
        console.warn('[CCTV JOB WORKER] Geo spatial check skipped or unsupported:', geoErr.message);
      }

      const complaintCategory = category === 'potential_dumping' ? 'Hazardous' : 'General Waste';
      const description = `[AI CCTV Alert] ${category === 'potential_dumping' ? 'Potential Illegal Dumping Activity' : 'Garbage Accumulation'
        } detected at camera "${video.cameraSource}" (confidence: ${Math.round((confidence || 0.8) * 100)}%). ${isApproved ? 'Approved by Admin.' : 'Awaiting Admin Review.'
        }`;

      const creatorId = reviewerId || video.uploadedBy;

      const draftComplaint = await Complaint.create({
        citizen: creatorId,
        category: complaintCategory,
        description,
        address,
        location: {
          type: 'Point',
          coordinates,
        },
        imageUrl: snapshotUrl || '/uploads/cctv_default_alert.jpg',
        status: 'Submitted',
        priority: category === 'potential_dumping' ? 'High' : 'Medium',
        sourceType: 'CCTV',
        cctvDetection: detection._id,
        reviewStatus: isApproved ? 'APPROVED' : 'UNDER_REVIEW',
        reviewedBy: isApproved ? reviewerId : null,
        reviewedAt: isApproved ? new Date() : null,
      });

      console.log(`[CCTV JOB WORKER] Created complaint ${draftComplaint._id} (source: CCTV, approved: ${isApproved}).`);
      return draftComplaint;
    } catch (err) {
      console.error('[CCTV JOB WORKER] Failed to create safe draft complaint:', err.message);
      return null;
    }
  }
}

module.exports = CctvJobService;
