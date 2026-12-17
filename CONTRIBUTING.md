# Contributing to JanSwachh

Thank you for your interest in contributing to **JanSwachh — Smart Garbage Management System**!

## Getting Started

1. Fork the repository and clone your fork locally.
2. Create a feature branch from `main`:
   ```bash
   git checkout -b feat/your-feature-name
   ```
3. Follow [docs/INSTALLATION.md](docs/INSTALLATION.md) to configure your local Node.js backend, Python AI service, and Flutter environment.

## Contribution Guidelines

### Security & Privacy Rules (Mandatory)
- **Never commit secrets:** Do not commit `.env`, `.env.*`, API keys, MongoDB connection strings, JWT secrets, Cloudinary credentials, or Android signing keystores (`.jks`, `.keystore`, `key.properties`).
- **Never commit municipal or personal datasets:** Do not add real municipal spreadsheets (`.xlsx`) or personally identifiable information (PII). Use sanitized sample fixtures such as `backend/data/gvp_sample_dataset.json`.
- **Keep client code secret-free:** Never embed backend secrets, service keys, or hardcoded account passwords inside `smart_garbage_flutter/`.

### Code Standards
- **Node.js Backend (`backend/`):** Follow Express controller/route/model separation, validate inputs, enforce `protect` and `authorize(...)` RBAC middleware, and write Jest + Supertest specs in `backend/tests/`.
- **Python AI Service (`ai_service/`):** Use the official `google-genai` SDK via `gemini_client.py`, validate payloads with Pydantic, handle timeouts/rate limits gracefully, and add pytest tests in `ai_service/tests/`.
- **Flutter App (`smart_garbage_flutter/`):** Follow Riverpod state management patterns, run `flutter analyze` with zero errors/warnings, and add unit/widget tests in `smart_garbage_flutter/test/`.

## Pre-PR Verification Checklist

Before opening a pull request, ensure the following pass locally:

```powershell
# Backend tests
cd backend
npx jest

# Python AI service tests
cd ../ai_service
pytest -v

# Flutter analysis and tests
cd ../smart_garbage_flutter
flutter analyze
flutter test
```

## Pull Request Process

1. Keep PRs focused on a single feature or bug fix.
2. Update relevant documentation (`README.md`, `docs/API_DOCUMENTATION.md`, `docs/ARCHITECTURE.md`) when changing APIs or architecture.
3. Describe what changed, how it was tested, and any environment variables added to `.env.example`.
