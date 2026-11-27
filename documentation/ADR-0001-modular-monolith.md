# ADR-0001: Modular monolith

Status: accepted (Phase 2 design)

Decision: one FastAPI backend with separated modules (profile, avatar, recommendation,
skincare, try-on, shopping), one Next.js frontend, one PostgreSQL database.

Why: simplest to build, test and deploy for a small team. Modules talk through service
interfaces so any of them can be split into its own service later.

Consequence: layering is router -> service -> repository. Routers never touch the database directly.