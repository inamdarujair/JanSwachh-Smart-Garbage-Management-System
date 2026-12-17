# Security Policy

## Reporting a Vulnerability

If you discover a security vulnerability in **JanSwachh**, please **do not open a public GitHub issue** with exploit details or exposed credentials.

Instead, report it privately to the project maintainers via GitHub Security Advisories (if enabled on the repository) or by contacting the maintainer directly (`inamdarujair@gmail.com`) with:
- A description of the vulnerability and affected component (`smart_garbage_flutter`, `backend`, or `ai_service`).
- Steps to reproduce or proof-of-concept.
- Suggested remediation if available.

## Security Architecture & Controls

- **Authentication & Passwords:** Passwords are hashed using `bcryptjs` (salt factor `12`) via Mongoose pre-save hooks. Sessions use short-lived JWT access tokens and refresh tokens (`jsonwebtoken`), stored securely on-device with `flutter_secure_storage`.
- **Authorization (RBAC):** Protected routes verify JWT signatures (`protect`) and enforce role-based access (`authorize('admin')`, `authorize('worker')`, etc.).
- **Transport & API Hardening:**
  - Backend uses `helmet`, `cors`, and JSON body size limits (`10mb`).
  - Android release builds enforce HTTPS via `android/app/src/main/res/xml/network_security_config.xml` (`cleartextTrafficPermitted="false"` globally, with cleartext permitted only for local loopback/emulator hosts `10.0.2.2`, `127.0.0.1`, and `localhost`).
  - Debug HTTP body/credential logging is disabled in Flutter release builds.
- **Upload Validation:** Image uploads validate MIME types (`image/jpeg`, `image/png`, `image/webp`) and enforce a `10 MB` file size limit via `multer`.
- **Seed Script Safeguards:** Development seed scripts (`backend/src/seedUsers.js`, `backend/seed_multi_workers.js`, `backend/seed_demo_gvps.js`) require environment-configured credentials and block execution when `NODE_ENV=production` unless explicitly overridden.

## Credential Rotation Notice (For Self-Hosters & Maintainers)

Before making any repository public—or if a secret is ever committed at any point in Git history—remember that **removing a credential from the latest commit does not remove it from Git history**:
- Rotate `JWT_SECRET` and `JWT_REFRESH_SECRET` (invalidates old tokens).
- Rotate `MONGO_URI` database user credentials in MongoDB Atlas.
- Rotate `CLOUDINARY_API_SECRET` in Cloudinary Console.
- Rotate `GEMINI_API_KEY` in Google AI Studio.
- Update any previously used development/demo account passwords (`admin`, `worker`, `citizen`) in MongoDB Atlas so they never match historical demo credentials.
