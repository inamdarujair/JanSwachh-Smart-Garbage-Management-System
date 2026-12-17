# JanSwachh — API Documentation

Base URL (local): `http://127.0.0.1:5000`
Protected endpoints require `Authorization: Bearer <accessToken>`.

---

## 1. Health & System

| Method | Endpoint | Auth | Description |
| :--- | :--- | :--- | :--- |
| `GET` | `/health` | Public | Backend + MongoDB Atlas health check |
| `GET` | `/api/config` | Authenticated | Get system GVP/configuration parameters |
| `PUT` | `/api/config` | Admin | Update system configuration |
| `GET` | `/api/admin/stats` | Admin | Dashboard metrics (GVPs, complaints, workers, cleanliness score) |
| `GET` | `/api/admin/activity` | Admin | Recent complaint, verification, and GVP activity feed |
| `GET` | `/api/admin/system-health` | Admin | Combined status of Express, MongoDB, FastAPI, Gemini, and Cloudinary |

---

## 2. Authentication & Users (`/api/auth`, `/api/users`)

| Method | Endpoint | Auth | Description |
| :--- | :--- | :--- | :--- |
| `POST` | `/api/auth/register` | Public | Register a new `citizen` account (`name`, `email`, `password`, optional `phone`) |
| `POST` | `/api/auth/login` | Public | Authenticate any role (`admin`, `worker`, `citizen`); returns `accessToken`, `refreshToken`, `user` |
| `POST` | `/api/auth/refresh` | Public | Exchange `refreshToken` for a fresh token pair |
| `POST` | `/api/auth/logout` | Public | Logout confirmation (client clears secure token storage) |
| `GET` | `/api/auth/me` | Authenticated | Get current authenticated user profile |
| `PUT` | `/api/auth/duty-status` | Authenticated | Update worker `dutyStatus` (`ON_DUTY` \| `OFF_DUTY`) |
| `GET` | `/api/users/profile` | Authenticated | Get detailed profile (includes worker workload stats for workers) |
| `PUT` | `/api/users/profile` | Authenticated | Update user `name` / `avatarUrl` |
| `POST` | `/api/users/profile/photo` | Authenticated | Upload profile photo (`multipart/form-data`, `photo`) |
| `DELETE` | `/api/users/profile/photo` | Authenticated | Remove profile photo |
| `PUT` | `/api/users/change-password` | Authenticated | Change password (`currentPassword`, `newPassword`) |
| `GET` | `/api/users` | Admin | List users (supports `?role=worker\|citizen\|admin`) with worker stats |

---

## 3. Complaints & AI Garbage Analysis (`/api/complaints`)

| Method | Endpoint | Auth | Description |
| :--- | :--- | :--- | :--- |
| `POST` | `/api/complaints/analyze` | Authenticated | Analyze uploaded garbage image (`image` file or `imageUrl`) via Gemini Vision |
| `POST` | `/api/complaints` | Citizen | Submit complaint (`category`, `description`, `latitude`, `longitude`, `image`, optional `address`, `aiAnalysis`) |
| `GET` | `/api/complaints` | Authenticated | List complaints (Citizen: own; Worker: assigned; Admin: all) |
| `GET` | `/api/complaints/available` | Authenticated | List unassigned open complaints with optional distance sorting (`?lat=&lng=&category=&priority=`) |
| `GET` | `/api/complaints/assignment-stats` | Authenticated | Assignment statistics |
| `GET` | `/api/complaints/density` | Admin | Complaint spatial density clusters |
| `GET` | `/api/complaints/public-density` | Authenticated | Public heatmap/density points |
| `GET` | `/api/complaints/:id` | Authenticated | Get single complaint details |
| `PUT` | `/api/complaints/:id` | Authenticated | Edit complaint details |
| `DELETE` | `/api/complaints/:id` | Authenticated | Delete complaint |
| `PUT` | `/api/complaints/:id/status` | Worker / Admin | Update complaint lifecycle status |
| `PUT` | `/api/complaints/:id/assign` | Admin | Assign complaint to a worker |
| `POST` | `/api/complaints/:id/claim` | Worker | Self-claim an available complaint |
| `POST` | `/api/complaints/:id/release` | Worker | Release an assigned complaint with `reason` and optional `details` |

---

## 4. Cleaning Verification (`/api/verification`)

| Method | Endpoint | Auth | Description |
| :--- | :--- | :--- | :--- |
| `POST` | `/api/verification/before` | Worker | Upload Before cleaning photo (`complaintId`/`gvpId`, `image`) |
| `POST` | `/api/verification/after` | Worker | Upload After cleaning photo (`complaintId`/`gvpId`, `image`) |
| `POST` | `/api/verification/analyze` | Worker | Trigger Gemini Before/After comparison; resolves task if `verified`, else flags for Admin review |
| `GET` | `/api/verification/review-queue` | Admin | List verifications flagged for manual admin review |
| `PUT` | `/api/verification/:id/manual-review` | Admin | Manually `approve` or `reject` a verification with optional `note` |
| `GET` | `/api/verification/:complaintId` | Authenticated | Fetch verification record by complaint or GVP ID |

---

## 5. GVP Hotspots & Route Optimization (`/api/gvp`, `/api/routes`)

| Method | Endpoint | Auth | Description |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/gvp/config` | Authenticated | Get GVP detection thresholds |
| `POST` | `/api/gvp/detect` | Authenticated | Run spatial clustering to detect new GVP recommendations |
| `GET` | `/api/gvp` | Authenticated | List GVPs |
| `GET` | `/api/gvp/available` | Authenticated | List available unassigned GVPs |
| `GET` | `/api/gvp/:id` | Authenticated | Get GVP details |
| `GET` | `/api/gvp/:id/work-progress` | Authenticated | Get work progress for a GVP |
| `PUT` | `/api/gvp/:id/accept` | Authenticated | Approve recommended GVP |
| `PUT` | `/api/gvp/:id/reject` | Authenticated | Reject recommended GVP |
| `PUT` | `/api/gvp/:id/assign` | Authenticated | Assign worker to GVP |
| `POST` | `/api/gvp/:id/claim` | Worker | Self-claim GVP |
| `POST` | `/api/gvp/:id/release` | Worker | Release GVP assignment |
| `POST` | `/api/routes/optimize` | Authenticated | Compute TSP + 2-opt optimized stop order |
| `POST` | `/api/routes` | Admin | Create and assign an optimized route |
| `GET` | `/api/routes` | Authenticated | List routes |
| `GET` | `/api/routes/worker/active` | Authenticated | Get active route for logged-in worker |
| `GET` | `/api/routes/:id` | Authenticated | Get route details |
| `POST` | `/api/routes/:id/start` | Worker | Start assigned route |
| `POST` | `/api/routes/:id/stops/:gvpId/status` | Worker | Update stop status (`PENDING`, `IN_PROGRESS`, `COMPLETED`, `SKIPPED`) |
| `PUT` | `/api/routes/:id/reassign` | Admin | Reassign route to another worker |
| `PUT` | `/api/routes/:id/cancel` | Admin | Cancel route |

---

## 6. AI Chatbot, Eco Quiz & Admin Release Management

| Method | Endpoint | Auth | Description |
| :--- | :--- | :--- | :--- |
| `POST` | `/api/chatbot` | Public | Send `message`, `language`, and recent `history` to Gemini AI assistant |
| `GET` | `/api/quiz` | Authenticated | Generate Gemini MCQs (`?difficulty=easy\|medium\|hard&topic=&count=5`) |
| `POST` | `/api/quiz/generate` | Authenticated | Generate Gemini MCQs (JSON body) |
| `POST` | `/api/quiz/submit` | Authenticated | Grade submitted `answers` and persist `QuizAttempt` in MongoDB |
| `GET` | `/api/quiz/history` | Authenticated | Fetch user's saved quiz attempts |
| `GET` | `/api/admin/released-assignments` | Admin | List worker-released complaints and GVPs |
| `GET` | `/api/admin/released-assignments/:id` | Admin | Get released assignment details |
| `POST` | `/api/admin/released-assignments/:id/review` | Admin | Approve or reject release justification |
| `POST` | `/api/admin/released-assignments/:id/reassign` | Admin | Reassign released task to another worker |

---

## 7. CCTV Surveillance Module (`/api/cctv` — Admin Only)

| Method | Endpoint | Auth | Description |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/cctv/stats` | Admin | Summary metrics for uploaded videos, detections, and incidents |
| `POST` | `/api/cctv/upload` | Admin | Upload recorded CCTV video for background processing |
| `GET` | `/api/cctv/videos` / `/:id` | Admin | List or inspect uploaded CCTV videos |
| `POST` | `/api/cctv/videos/:id/analyze` | Admin | Trigger CCTV analysis job |
| `DELETE` | `/api/cctv/videos/:id` | Admin | Delete CCTV video record |
| `GET` | `/api/cctv/detections` | Admin | List frame detections |
| `PATCH` | `/api/cctv/detections/:id/review` | Admin | Review detection & optionally create complaint |
| `GET` | `/api/cctv/incidents` / `/:groupId` | Admin | List or inspect grouped incidents |
| `PATCH` | `/api/cctv/incidents/:groupId/review` | Admin | Review grouped incident & optionally create complaint |

---

## 8. Python FastAPI AI Service Endpoints (`:8000`)

| Method | Endpoint | Status | Description |
| :--- | :--- | :--- | :--- |
| `GET` | `/health` | Active | Service health, `gemini_configured`, `gemini_model`, `anpr_enabled` |
| `POST` | `/ai/verify` | Active (Gemini) | Compare Before/After cleaning images |
| `POST` | `/ai/chatbot` | Active (Gemini) | Context-aware JANSwachh AI assistant |
| `GET` / `POST` | `/ai/quiz`, `/ai/quiz/generate`, `/ai/quiz/evaluate` | Active (Gemini) | Dynamic MCQ generation & grading |
| `POST` | `/ai/classify`, `/ai/analyze-garbage` | Active (Gemini) | Multimodal waste analysis & category prediction |
| `POST` | `/ai/gvp-recommend` | Experimental | GVP hotspot recommendation helper |
| `POST` | `/ai/cctv-detect`, `/ai/cctv-analyze` | Active (OpenCV/Gemini) | Recorded video frame sampling & dumping event detection |
| `POST` | `/ai/anpr` | Disabled by default | Number plate recognition stub (`403` when `ANPR_ENABLED=false`) |
