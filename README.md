# JanSwachh — Smart Garbage Management System

**JanSwachh** is a full-stack, AI-assisted civic waste management and urban sanitation platform built with **Flutter**, **Node.js + Express**, **MongoDB Atlas**, **Cloudinary**, and a **Python FastAPI + Google Gemini** microservice. It connects citizens, municipal sanitation workers, and city administrators in a unified workflow from waste reporting to AI-verified cleanup.

---

## Problem Statement

Urban municipalities frequently struggle with fragmented garbage reporting, unverified field cleanups, recurring illegal dumping hotspots (Garbage Vulnerable Points — GVPs), and inefficient manual collection routing. Citizens lack visibility into complaint resolution, while administrators lack reliable verification that reported sites were actually cleaned.

## Proposed Solution

**JanSwachh** centralizes sanitation operations into three role-specific mobile workflows backed by geospatial indexing and multimodal AI:
- **Citizens** report overflowing waste with GPS/map pinning and optional Gemini Vision waste analysis, track live complaint lifecycles, ask questions to the AI Assistant, and learn sustainable practices via the AI Eco Quiz.
- **Sanitation Workers** claim or receive assigned tasks, navigate TSP + 2-opt optimized pickup routes, and submit Before/After cleaning photos for automated AI verification.
- **Administrators** oversee live city-wide metrics, review low-confidence AI verifications, manage recurring GVP hotspots, coordinate route assignments, and review recorded CCTV dumping incidents.

---

## Key Features

### Implemented & Verified
- **Role-Based Authentication & Security:** JWT access + refresh tokens, `bcryptjs` password hashing, `flutter_secure_storage`, and strict Express RBAC middleware (`citizen`, `worker`, `admin`).
- **Citizen Complaint Lifecycle:** Geo-tagged complaint submission (`2dsphere` GeoJSON), Cloudinary image uploads, edit/delete before assignment, status tracking (`Submitted → Assigned → In Progress → Cleaning → Resolved`), and OpenStreetMap density views.
- **AI Garbage Photo Analysis (Gemini Vision):** Analyzes uploaded waste photos to identify waste type, suggest complaint category (`General Waste`, `Recyclables`, `Hazardous`, `Organic`, `Other`), assess severity, and recommend disposal actions—returning `unclear` instead of guessing on blurry photos.
- **AI Before/After Cleaning Verification (Gemini Vision):** Evaluates worker Before & After photos while accounting for angle/lighting variations, computes estimated visible reduction percentage and confidence, auto-resolves verified tasks, and queues uncertain/low-confidence submissions for Admin manual review.
- **Intelligent JanSwachh Chatbot (Gemini):** Context-aware conversational assistant supporting recent chat history and graceful error/rate-limit handling.
- **AI-Powered Eco Quiz (Gemini + MongoDB):** Dynamically generates 4-option MCQs across `easy`, `medium`, and `hard` difficulty levels, evaluates answers with explanations, and stores user `QuizAttempt` history in MongoDB.
- **GVP Hotspot Management & Smart Routing:** Spatial clustering for GVP recommendations, admin approval/rejection, worker task claiming/releasing, and TSP nearest-neighbor + 2-opt route optimization.
- **CCTV Incident Analysis Module (Phase 1–5):** Admin-only recorded video staging, background frame sampling via OpenCV (`cctvJobService`), grouped incident review, and conversion to actionable complaints.

### Experimental / Disabled by Default
- **ANPR (Automatic Number Plate Recognition):** `/ai/anpr` is a Phase 6+ stub disabled by default (`ANPR_ENABLED=false`, returns `HTTP 403`).
- **Legacy Stub Routes:** `/api/assignments`, `/api/weather`, and `/api/analytics` on Express return `HTTP 501` placeholders.

---

## System Architecture

```mermaid
flowchart LR
    Flutter["Flutter Android App\n(Citizen / Worker / Admin)"] -->|HTTPS REST & Multipart| Node["Node.js + Express API\n(:5000)"]
    Node <-->|Mongoose| Mongo[("MongoDB Atlas")]
    Node -->|Image Upload| Cloud["Cloudinary"]
    Node -->|HTTP / JSON| FastAPI["Python FastAPI AI Service\n(:8000)"]
    FastAPI -->|google-genai SDK| Gemini(("Google Gemini API\ngemini-3.5-flash-lite"))
```

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for detailed sequence diagrams, data flows, and RBAC matrices.

---

## Technology Stack

| Layer | Technologies |
| :--- | :--- |
| **Mobile Frontend** | Flutter 3.47+ (Dart 3.13), Riverpod, Dio, `flutter_secure_storage`, `flutter_map` (OpenStreetMap), `geolocator`, `image_picker`, `google_fonts` |
| **Core Backend** | Node.js (>=20), Express 4, Mongoose 8, JWT (`jsonwebtoken`), `bcryptjs`, `helmet`, `cors`, `multer`, `multer-storage-cloudinary`, `xlsx` |
| **AI Microservice** | Python 3.12, FastAPI, Uvicorn, Google GenAI SDK (`google-genai`), Pillow, OpenCV (`opencv-python-headless`), `httpx`, Pydantic |
| **Database & Storage** | MongoDB Atlas (GeoJSON `2dsphere` indexing), Cloudinary |
| **Testing** | Jest + Supertest (Backend), Pytest (AI Service), `flutter_test` + `flutter analyze` (Flutter) |

---

## Application Modules & Roles

| Role | Modules & Capabilities |
| :--- | :--- |
| **Citizen** | Home Dashboard, Report Garbage (GPS/Map/Search + AI Photo Analysis), My Complaints & Live Tracking, Cleanliness Hotspots Map, AI Assistant Chatbot, AI Eco Quiz |
| **Worker** | Assigned & Available Tasks, Claim / Release Assignment Workflow, Optimized Pickup Route Navigation, Before/After Cleaning Proof & AI Verification |
| **Admin** | Executive Metrics & System Health, Complaint & Released Assignment Management, GVP Hotspot Manager, Smart Route Planner, Manual Verification Review, CCTV Surveillance Hub |

---

## Quick Setup & Installation

Full step-by-step instructions are documented in [docs/INSTALLATION.md](docs/INSTALLATION.md).

### 1. Environment Variables
Copy the provided templates and populate your own credentials (never commit `.env` files):
```powershell
copy backend\.env.example backend\.env
copy ai_service\.env.example ai_service\.env
```
Root reference template: [.env.example](.env.example).

### 2. Backend Setup (`backend/`)
```powershell
cd backend
npm install
npm run dev
```

### 3. Python AI Service Setup (`ai_service/`)
```powershell
cd ai_service
python -m venv venv
.\venv\Scripts\Activate.ps1
pip install -r requirements.txt
uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```

### 4. Database & Sanitized Sample Dataset
- Seed initial accounts safely using env vars (`SEED_ADMIN_EMAIL`, `SEED_ADMIN_PASSWORD`, `SEED_WORKER_EMAIL`, `SEED_WORKER_PASSWORD`):
  ```powershell
  cd backend
  node src/seedUsers.js
  ```
- Seed sanitized sample GVPs (`backend/data/gvp_sample_dataset.json`) or supply your own authorized `.xlsx`/`.json` via `GVP_DATASET_PATH`:
  ```powershell
  cd backend
  node seed_demo_gvps.js
  ```

### 5. Flutter Android App (`smart_garbage_flutter/`)
```powershell
cd smart_garbage_flutter
flutter pub get
# Emulator local backend:
flutter run --dart-define=DEV_HOST=10.0.2.2
# Or build release APK pointing to configured production URL:
flutter build apk --release
```

---

## API Documentation

Complete REST and AI microservice endpoint documentation is available in [docs/API_DOCUMENTATION.md](docs/API_DOCUMENTATION.md).

---

## Screenshots

| Citizen Home & Report | AI Chatbot & Eco Quiz | Worker Before/After Proof | Admin Dashboard & Map |
| :---: | :---: | :---: | :---: |
| *Add mobile screenshot* | *Add mobile screenshot* | *Add mobile screenshot* | *Add mobile screenshot* |

*(Place sanitized app screenshots in `docs/screenshots/` and link them above before publishing promotional previews.)*

---

## Project Folder Structure

```text
MAJOR/
├── smart_garbage_flutter/       # Flutter Android mobile application
│   ├── android/                 # Gradle config, AndroidManifest, network security config
│   ├── lib/                     # Citizen, Worker, Admin, Auth, Core, Shared modules
│   └── test/                    # Flutter unit and widget tests
├── backend/                     # Node.js + Express REST API server
│   ├── data/                    # Sanitized sample GVP dataset (gvp_sample_dataset.json)
│   ├── src/
│   │   ├── config/              # MongoDB, env validation, aiClient
│   │   ├── controllers/         # Business logic & AI orchestration
│   │   ├── middleware/          # JWT auth, RBAC, Multer upload validation, error handler
│   │   ├── models/              # Mongoose schemas (User, Complaint, GVP, Route, Verification, QuizAttempt, CCTV)
│   │   ├── routes/              # Express route definitions
│   │   └── services/            # Route optimization & CCTV job worker
│   └── tests/                   # Jest + Supertest API suites
├── ai_service/                  # Python FastAPI + Google Gemini microservice
│   ├── routers/                 # verify, chatbot, quiz, classify, cctv, gvp_recommend, anpr
│   ├── tests/                   # Pytest suites
│   ├── gemini_client.py         # Centralized google-genai client & image loader
│   ├── main.py                  # FastAPI entry point
│   └── requirements.txt         # Pinned Python dependencies
├── docs/                        # Architecture, Installation, and API documentation
├── .env.example                 # Unified environment variable template
├── CONTRIBUTING.md              # Contribution workflow & standards
├── SECURITY.md                  # Security policy & credential rotation guide
├── LICENSE                      # MIT License
└── run_app.ps1                  # Windows local dev orchestrator script
```

---

## Future Enhancements
- Full deployment of `ai_service` alongside the Express backend for hosted production AI inference.
- Real-time push notifications (FCM) for worker task assignment and complaint resolution updates.
- Dedicated YOLO + OCR pipeline for live ANPR vehicle tracking (`ANPR_ENABLED=true`).
- Multi-language regional localization (Marathi / Hindi) across Citizen and Worker views.

---

## Contributors

| # | Name | Role / Contribution | GitHub |
| :---: | :--- | :--- | :--- |
| 1 | **Inamdar Ujair** | Full-Stack, Flutter, AI & Release Engineering | [@inamdarujair](https://github.com/inamdarujair) |
| 2 | **Team Member 2** | *Add teammate name & contribution* | *Add GitHub link* |
| 3 | **Team Member 3** | *Add teammate name & contribution* | *Add GitHub link* |
| 4 | **Team Member 4** | *Add teammate name & contribution* | *Add GitHub link* |

## Academic Project Disclaimer
This repository was developed as an academic / engineering major project (**JanSwachh — Smart Garbage Management System**). Municipal sample coordinates included in `backend/data/gvp_sample_dataset.json` are sanitized demonstration records; proprietary municipal datasets are excluded from public version control.

## License
Licensed under the [MIT License](LICENSE).
