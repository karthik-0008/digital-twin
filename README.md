# Digital Twin & Lifestyle Styling Platform

Status
- Sprint 0: procedural avatar prototype (done)
- Sprint 1: project setup (done)
- Sprint 2: registration, login, consent, profile, account deletion (done)
- Sprint 3: measurements, BMI, style preferences and budget (done)
- Sprint 4: avatar studio with face, body, hair and facial hair customisation (done)
- Sprint 5: saving and editing avatars, digital twin dashboard (this sprint)
- Planned, not implemented: recommendations, skincare, try-on, shopping

Structure: frontend/ (Next.js, npm), backend/ (FastAPI), documentation/, .github/

Backend (from backend/):
  .venv\Scripts\Activate.ps1
  python -m alembic upgrade head
  python -m pytest
  uvicorn app.main:app --reload

Frontend (from frontend/):
  npm test
  npm run dev

Config: copy .env.example to .env in the project root. .env is git-ignored.