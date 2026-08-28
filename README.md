# JanSwachh — Smart Waste Management & Civic Cleanliness Platform

## Overview

**JanSwachh** is a comprehensive, AI-assisted civic waste management and urban sanitation monitoring platform. JanSwachh bridges the gap between citizens, municipal sanitation workers, and city administrators to streamline garbage reporting, waste collection, worker task distribution, Garbage Vulnerable Point (GVP) tracking, profile management, and real-time GIS spatial mapping.

---

## Architecture

SGMS is built using a modern, scalable multi-tier architecture:

- **Flutter Frontend (`smart_garbage_flutter/`)**: Cross-platform mobile and desktop application for Citizens, Workers, and Admins. State management powered by **Flutter Riverpod**, with interactive maps via **FlutterMap / GIS integration**.
- **Node.js / Express Backend (`backend/`)**: RESTful API engine handling user authentication (JWT), complaint lifecycles, worker assignments, GVP analytics, and audit logging.
- **MongoDB Database**: Document store for users, complaints, assignments, GVP hotspots, and logs.
- **AI Microservice (`ai_service/`)**: FastAPI/Python service delivering intelligent image analysis, automated complaint categorization, and conversational AI support.

---

## System Roles & Features

### 👤 Citizen
- **Report Garbage**: Submit image-backed garbage reports with auto-captured GPS coordinates and address detection.
- **Track Complaints**: Real-time status tracking of submitted reports (Pending, In Progress, Resolved, Rejected).
- **Manage Submissions**: Edit or delete eligible complaints before worker assignment.
- **Interactive GIS Map**: View nearby reports, garbage bins, and clean-up zones.
- **AI Support Chat**: Interactive AI assistant for waste management queries and guidance.
- **Profile Management**: Update user profile, password, and preferences.

### 👷 Worker
- **Task Management**: View assigned cleanup tasks and nearby available unassigned complaints.
- **Assignment Control**: Accept or request assignment transfers for complaints in their jurisdiction.
- **Status & Proof Upload**: Transition tasks from in-progress to completed with mandatory pre/post-cleaning photo verification.
- **GVP Management**: Identify and report Garbage Vulnerable Points (GVPs) requiring regular municipal clearance.
- **Live Worker Map**: Route navigation to complaint locations and assigned cleanup zones.
- **Worker Profile**: Access work history, completed assignments, and metrics.

### 🛡️ Admin
- **Executive Dashboard**: Real-time analytics on total complaints, resolution efficiency, worker activity, and system health.
- **Complaint Administration**: Oversee, reassign, approve, or reject complaint submissions.
- **Worker Allocation**: Manage worker profiles, area coverage, and work assignments.
- **GVP Monitoring**: Monitor recurring hotspot locations (GVPs) and deploy preventive clearance operations.
- **GIS Control Center**: Spatial view of all active complaints, worker locations, and GVPs across the city.
- **System Settings**: Audit logs, role permissions, and system-wide configurations.

---

## Project Structure

```text
MAJOR/
├── smart_garbage_flutter/   # Flutter cross-platform frontend app
│   ├── lib/                 # Dart source code (Citizen, Worker, Admin modules)
│   ├── assets/              # App images, icons, fonts
│   └── pubspec.yaml         # Flutter dependencies
├── backend/                 # Node.js & Express REST API server
│   ├── src/                 # Controllers, models, routes, middleware, config
│   └── package.json         # Backend dependencies & npm scripts
├── ai_service/              # FastAPI Python AI microservice
│   ├── routers/             # AI endpoints & ANPR / classification logic
│   └── main.py              # FastAPI server entry point
├── .env.example             # Safe template for environment variables
├── .gitignore               # Unified repository git ignore file
└── README.md                # Project documentation
```

---

## Local Setup Instructions

### Prerequisites
- [Node.js](https://nodejs.org/) (v18+)
- [Flutter SDK](https://flutter.dev/) (v3.0+)
- [MongoDB](https://www.mongodb.com/) (Local server or MongoDB Atlas cluster)
- [Python 3.10+](https://www.python.org/) (For AI service)

---

### 1. Backend Setup

1. Navigate to the backend directory:
   ```bash
   cd backend
   ```
2. Install dependencies:
   ```bash
   npm install
   ```
3. Create your `.env` configuration file:
   ```bash
   cp .env.example .env
   # Or copy from root .env.example
   ```
4. Fill in your local environment credentials in `backend/.env` (e.g. `MONGO_URI`, `JWT_SECRET`).
5. Start the backend server:
   ```bash
   npm run dev
   ```

---

### 2. AI Service Setup (Optional)

1. Navigate to the AI service directory:
   ```bash
   cd ai_service
   ```
2. Create virtual environment & install requirements:
   ```bash
   python -m venv venv
   source venv/bin/activate  # On Windows: venv\Scripts\activate
   pip install -r requirements.txt
   ```
3. Copy configuration:
   ```bash
   cp .env.example .env
   ```
4. Run the FastAPI server:
   ```bash
   uvicorn main:app --reload --port 8000
   ```

---

### 3. Flutter Frontend Setup

1. Navigate to the Flutter app directory:
   ```bash
   cd smart_garbage_flutter
   ```
2. Fetch dependencies:
   ```bash
   flutter pub get
   ```
3. Run the application:
   ```bash
   flutter run
   ```

---

## Important Security Note

> [!IMPORTANT]
> **Environment variables and secret keys must be configured locally in `.env` files.**
> Never commit real passwords, MongoDB credentials, API keys, or JWT secrets to source control.
> Copy `.env.example` to `.env` locally for development and production environments.
