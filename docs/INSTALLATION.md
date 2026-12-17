# JanSwachh — Installation & Setup Guide

## Prerequisites

| Tool | Required Version | Notes |
| :--- | :--- | :--- |
| **Node.js & npm** | Node.js `>= 20.0.0` | Verified with Node v24 / npm 11 |
| **Python** | Python `3.12.x` (3.10+ supported) | Needed for `ai_service` |
| **Flutter SDK** | Flutter `3.47+` / Dart `>=3.13.0 <4.0.0` | Required for Android builds |
| **Java JDK** | JDK `17` | Required by Android Gradle (`JavaVersion.VERSION_17`) |
| **Android SDK** | Platform API `37`, Platform-Tools (`adb`) | Emulator or physical Android device |
| **MongoDB** | MongoDB Atlas cluster or local MongoDB | Do not expose connection strings |

---

## 1. Clone the Repository

```bash
git clone https://github.com/inamdarujair/JanSwachh-Smart-Garbage-Management-System.git
cd JanSwachh-Smart-Garbage-Management-System
```

---

## 2. Node.js Backend Setup (`backend/`)

```powershell
cd backend
npm install
copy .env.example .env
```

Edit `backend/.env` and configure your own private values:
- `MONGO_URI`: Your MongoDB Atlas or local MongoDB connection string.
- `JWT_SECRET` and `JWT_REFRESH_SECRET`: Strong random secrets (32+ characters).
- `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET`: Optional for local testing (falls back to `backend/uploads/`), recommended for production.
- `FASTAPI_URL` / `AI_SERVICE_URL`: `http://127.0.0.1:8000` (if running the AI service locally).
- `GEMINI_API_KEY`: Google Gemini API key (optional on backend; used by health checks and direct utilities).

Start the backend:
```powershell
npm run dev    # Development (nodemon)
# or
npm start      # Production
```

Verify health at `http://127.0.0.1:5000/health`.

---

## 3. Initial Accounts & Sample GVP Dataset Setup

### Creating Initial Admin / Worker Accounts Safely
Seed scripts never hardcode passwords. To create initial accounts in development:
1. Add these temporary variables to `backend/.env`:
   ```env
   SEED_ADMIN_EMAIL=admin@example.local
   SEED_ADMIN_PASSWORD=ChooseAStrongPassword123!
   SEED_WORKER_EMAIL=worker@example.local
   SEED_WORKER_PASSWORD=ChooseAStrongWorkerPass123!
   ```
2. Run:
   ```powershell
   cd backend
   node src/seedUsers.js
   ```
3. Citizens can self-register directly from the Flutter app's **Register** tab.

### Seeding Sample GVP Hotspots (or Custom Authorized Dataset)
Public releases exclude real municipal datasets for privacy.
- **Sanitized Sample Dataset (Default):**
  ```powershell
  cd backend
  node seed_demo_gvps.js
  ```
  This loads the 5 anonymized sample records in `backend/data/gvp_sample_dataset.json`.
- **Authorized Custom Municipal Dataset:**
  Set `GVP_DATASET_PATH` in `backend/.env` to the local path of your authorized `.xlsx` or `.json` file before running `node seed_demo_gvps.js`.

---

## 4. Python AI Service Setup (`ai_service/`)

```powershell
cd ai_service
python -m venv venv
.\venv\Scripts\Activate.ps1
pip install -r requirements.txt
copy .env.example .env
```

Edit `ai_service/.env` and set `GEMINI_API_KEY` (obtainable from Google AI Studio). Optional settings:
- `GEMINI_MODEL=gemini-3.5-flash-lite`
- `GEMINI_FALLBACK_MODELS=gemini-3.5-flash,gemini-3.6-flash`

Start the FastAPI server:
```powershell
uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```

Verify health at `http://127.0.0.1:8000/health`.

---

## 5. Flutter Android Setup (`smart_garbage_flutter/`)

```powershell
cd smart_garbage_flutter
flutter doctor -v
flutter pub get
```

### Connecting to Local Backend vs Live Production Backend
By default (`flutter build apk --release`), `AppConstants.apiBaseUrl` connects to the configured production HTTPS URL.

To override the backend URL for local development:
- **Android Emulator:**
  ```powershell
  flutter run --dart-define=DEV_HOST=10.0.2.2
  ```
- **Physical Android Device (Automated on Windows):**
  From the repository root, run:
  ```powershell
  .\run_app.ps1
  ```
  This starts FastAPI (`:8000`) and Node.js (`:5000`) if not running, configures `adb reverse`, detects your laptop LAN IP, and launches Flutter.
- **Custom Backend URL:**
  ```powershell
  flutter build apk --release --dart-define=API_BASE_URL=https://your-backend-domain.com
  ```
