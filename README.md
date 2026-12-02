# Digital Twin & Lifestyle Styling Platform

Status
- Sprints 0-5: avatar studio, login, profile, measurements, preferences, saved avatars, dashboard (done)
- Sprint 6: fashion recommendations: palette, outfits, styling tips (this sprint)
- Planned, not implemented: skincare, virtual try-on, shopping and price comparison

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