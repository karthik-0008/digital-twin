from fastapi import APIRouter

from app.api.v1 import consents, health, me, measurements, preferences, profile

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(me.router)
api_router.include_router(profile.router)
api_router.include_router(consents.router)
api_router.include_router(measurements.router)
api_router.include_router(preferences.router)