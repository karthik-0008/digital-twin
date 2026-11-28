import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.body import MeasurementsOut, PreferencesOut

Gender = Literal["female", "male", "other", "prefer_not_to_say"]


class ProfileIn(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    name: str = Field(min_length=1, max_length=80)
    age: int = Field(ge=18, le=120)
    gender: Gender | None = None
    country: str = Field(min_length=2, max_length=60)


class ProfileOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    user_id: uuid.UUID
    name: str
    age: int
    gender: str | None
    country: str


class ConsentIn(BaseModel):
    type: Literal["data_processing"]
    version: str = Field(min_length=1, max_length=20)
    granted: bool


class ConsentOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    type: str
    version: str
    granted: bool
    granted_at: datetime


class MeOut(BaseModel):
    id: uuid.UUID
    email: str | None
    profile: ProfileOut | None
    data_processing_consent: bool
    measurements: MeasurementsOut
    preferences: PreferencesOut | None