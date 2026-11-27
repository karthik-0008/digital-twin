# Digital Twin & Lifestyle Styling Platform

Status
- Sprint 0: procedural avatar prototype (done)
- Sprint 1: project setup (backend skeleton, health checks, migrations tool, CI, frontend structure)
- Planned, not implemented: auth, profiles, avatar saving, recommendations, try-on, shopping

Structure: frontend/ (Next.js, npm), backend/ (FastAPI), documentation/, .github/

Backend (from backend/):
  .venv\Scripts\Activate.ps1
  python -m pytest
  uvicorn app.main:app --reload

Frontend (from frontend/):
  npm test
  npm run dev

Config: copy .env.example to .env in the project root. .env is git-ignored.