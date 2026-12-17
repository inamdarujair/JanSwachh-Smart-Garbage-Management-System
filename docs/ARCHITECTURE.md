# JanSwachh — System Architecture

This document describes the implemented architecture of **JanSwachh — Smart Garbage Management System** across its four primary tiers: the Flutter Android client, the Node.js/Express REST API, MongoDB Atlas + Cloudinary persistence, and the Python FastAPI + Google Gemini AI microservice.

## High-Level System Architecture

```mermaid
flowchart TB
    subgraph Mobile["Flutter Android App (smart_garbage_flutter)"]
        UI_Cit["Citizen Screens\n(Report, Track, Map, AI Chat, AI Eco Quiz)"]
        UI_Work["Worker Screens\n(Tasks, Route Map, Before/After Proof)"]
        UI_Admin["Admin Screens\n(Dashboard, Complaints, GVP, Routes, CCTV, Review)"]
        Storage["flutter_secure_storage\n(JWT Access & Refresh Tokens)"]
        Dio["Dio API Client + Auth Interceptor"]
        UI_Cit --> Dio
        UI_Work --> Dio
        UI_Admin --> Dio
        Dio <--> Storage
    end

    subgraph Backend["Node.js + Express Backend (backend, :5000)"]
        MW["Helmet, CORS, Auth (JWT) & RBAC Middleware"]
        Controllers["Controllers\n(auth, complaint, gvp, route, verification, chatbot, quiz, cctv, adminRelease)"]
        Multer["Multer Upload Validation\n(JPEG/PNG/WebP <= 10MB)"]
        AiClient["aiClient.js\n(IPv4 127.0.0.1:8000 bridge)"]
        MW --> Controllers
        Controllers --> Multer
        Controllers --> AiClient
    end

    subgraph Data["External Persistence & Media"]
        Mongo[("MongoDB Atlas\n(Users, Complaints, GVPs, Routes,\nVerifications, QuizAttempts, SystemConfig, CCTV)")]
        Cloud["Cloudinary\n(Complaint & Verification Images)"]
    end

    subgraph AI["Python FastAPI AI Microservice (ai_service, :8000)"]
        FastAPI["FastAPI Routers\n(/ai/verify, /ai/chatbot, /ai/quiz,\n/ai/analyze-garbage, /ai/classify, /ai/cctv-*, /ai/anpr)"]
        GeminiClient["gemini_client.py\n(google-genai SDK)"]
        Gemini(("Google Gemini API\ngemini-3.5-flash-lite"))
        FastAPI --> GeminiClient --> Gemini
    end

    Dio -->|"HTTPS REST / Multipart"| MW
    Controllers <--> Mongo
    Multer -->|"Image Upload"| Cloud
    AiClient -->|"HTTP JSON / Base64"| FastAPI
```

## Component Responsibilities

### 1. Flutter Android Frontend (`smart_garbage_flutter/`)
- **State & Navigation:** Uses `flutter_riverpod` for reactive state management across Citizen, Worker, and Admin shells (`CitizenShell`, `WorkerShell`, `AdminShell`).
- **Networking (`lib/core/api_client.dart`, `lib/core/constants.dart`):**
  - Centralizes API base URL resolution (`API_BASE_URL` / `DEV_HOST` build defines or production HTTPS default).
  - Injects `Authorization: Bearer <token>` on requests and automatically attempts `POST /api/auth/refresh` on `HTTP 401`.
- **GIS & Media:** Uses `flutter_map` + OpenStreetMap tiles (`latlong2`, `flutter_map_marker_cluster`), `geolocator` for GPS coordinates, and `image_picker` for camera/gallery evidence.

### 2. Node.js + Express Backend (`backend/`)
- **Entry & Middleware (`src/app.js`, `src/server.js`):** Configures `helmet`, `cors`, `morgan`, JSON parsing (`10mb`), static `/uploads` fallback, centralized error handling, and a durable background `cctvJobService` worker.
- **Database (`src/config/db.js`, `src/models/`):** Connects to MongoDB Atlas via Mongoose with IPv4-first SRV DNS resolution fallback on Windows. Models include `User`, `Complaint`, `GVP`, `Route`, `Verification`, `QuizAttempt`, `SystemConfig`, `CctvVideo`, and `CctvDetection`.
- **Image Uploads (`src/middleware/upload.js`):** Validates image MIME types (`image/jpeg`, `image/png`, `image/webp`) and size (`10 MB`), storing uploads in Cloudinary (`sgms_complaints`) when configured or local `backend/uploads/` as development fallback, plus `multer.memoryStorage()` for pre-submission AI image analysis.

### 3. Python FastAPI AI Microservice (`ai_service/`)
- **Centralized Gemini Client (`ai_service/gemini_client.py`):** Uses the official `google-genai` SDK with `GEMINI_API_KEY`, configurable `GEMINI_MODEL` (default `gemini-3.5-flash-lite`) and fallback models, request timeouts, structured JSON extraction, and `429`/`503` error mapping.
- **Implemented Gemini Endpoints:**
  - `/ai/verify`: Multimodal comparison of Before/After cleaning photos.
  - `/ai/chatbot`: Context-aware JANSwachh conversational assistant.
  - `/ai/quiz`, `/ai/quiz/generate`, `/ai/quiz/evaluate`: Dynamic MCQ generation & grading.
  - `/ai/classify`, `/ai/analyze-garbage`: Multimodal waste classification, severity, and action recommendation.
- **Other / Experimental Endpoints:**
  - `/ai/cctv-detect`, `/ai/cctv-analyze`: Frame sampling and heuristic/Vision analysis (`cctv.py` + `opencv-python-headless`).
  - `/ai/anpr`: Disabled by default (`ANPR_ENABLED=false`) stub pending Phase 6+ OCR model integration.

## Core Workflows

### Authentication Flow
1. User registers (`POST /api/auth/register` — forced `citizen` role) or logs in (`POST /api/auth/login`).
2. `authController.js` validates email/password against bcrypt-hashed `User.password` and issues `accessToken` + `refreshToken`.
3. Flutter stores both tokens and user role in `flutter_secure_storage`.
4. Subsequent requests include `Authorization: Bearer <accessToken>`; expired tokens trigger `POST /api/auth/refresh`.

### Complaint & AI Garbage Analysis Flow
1. Citizen selects a photo and location (GPS, interactive map picker, or search) in `ReportGarbageScreen`.
2. *(Optional)* Citizen taps **Analyze Photo with Gemini AI** → `POST /api/complaints/analyze` → Node forwards memory-buffered base64 image to FastAPI `/ai/analyze-garbage` → returns `waste_identified`, `garbage_type`, `category`, `cleanliness_assessment`, `severity`, `suggested_action`, and `confidence`.
3. Citizen submits the complaint (`POST /api/complaints`) → Multer uploads image to Cloudinary → `Complaint` document saved with GeoJSON `[lng, lat]` coordinates and optional `aiAnalysis` metadata.

### GVP Management & Route Optimization Flow
1. Admin triggers hotspot detection (`POST /api/gvp/detect`), clustering recurring complaints within configured radius/threshold/days (`SystemConfig` / env defaults), or imports authorized GVP records.
2. Admin reviews and accepts/rejects recommended GVPs (`PUT /api/gvp/:id/accept`, `PUT /api/gvp/:id/reject`) and assigns workers.
3. Admin plans optimized worker pickup paths (`POST /api/routes/optimize`, `POST /api/routes`) using `routeOptimizationService.js` (TSP nearest-neighbor + 2-opt refinement).
4. Workers start routes (`POST /api/routes/:id/start`) and update GVP stop statuses (`POST /api/routes/:id/stops/:gvpId/status`).

### Before/After Cleaning Verification & Image Upload Flow

```mermaid
sequenceDiagram
    participant W as Worker (Flutter)
    participant API as Node.js Backend
    participant CL as Cloudinary
    participant AI as FastAPI + Gemini
    participant DB as MongoDB Atlas
    participant A as Admin (Flutter)

    W->>API: POST /api/verification/before (image + taskId)
    API->>CL: Upload Before photo
    CL-->>API: beforeImageUrl
    API->>DB: Save Verification (status: pending) & mark task Cleaning

    W->>API: POST /api/verification/after (image + taskId)
    API->>CL: Upload After photo
    CL-->>API: afterImageUrl
    API->>DB: Update Verification

    W->>API: POST /api/verification/analyze (taskId)
    API->>AI: POST /ai/verify (before_url, after_url)
    AI->>CL: Fetch both images over HTTPS
    AI->>AI: Gemini multimodal comparison
    AI-->>API: cleaning_successful, reduction %, confidence, status, needs_manual_review

    alt status == "verified" and high confidence
        API->>DB: Save Verification (verified: true) & resolve Complaint/GVP/Route Stop
    else uncertain / low confidence / rejected
        API->>DB: Save Verification (needsManualReview: true)
        A->>API: PUT /api/verification/:id/manual-review (approve / reject)
        API->>DB: Update Verification & resolve task if approved
    end
```

## Role-Based Access Control (RBAC)

| Role | Capabilities |
| :--- | :--- |
| **Citizen** | Register/login, submit/edit/delete own complaints, pre-analyze garbage images with AI, track complaint status, view city map/density, use AI Chatbot and AI Eco Quiz. |
| **Worker** | Toggle `ON_DUTY`/`OFF_DUTY`, view assigned complaints/GVPs/routes, self-claim available tasks, release assignments with reason, upload Before/After proof, trigger AI verification, navigate optimized routes. |
| **Admin** | View live dashboard metrics & system health, manage/assign/reassign complaints and released tasks, approve/reject GVPs, create/reassign/cancel optimized routes, review low-confidence AI verifications, access CCTV surveillance hub, update `SystemConfig`. |
