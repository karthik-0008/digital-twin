import uuid
from datetime import datetime
from typing import Any, Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator

BodyShape = Literal[
    "custom", "rectangle", "hourglass", "pear", "apple", "inverted_triangle", "athletic"
]
FaceShape = Literal["custom", "oval", "round", "square", "heart", "long"]
EyeShape = Literal["round", "almond", "narrow"]
BrowShape = Literal["straight", "soft_arch", "angled"]
NoseShape = Literal["straight", "rounded", "pointed"]
LipShape = Literal["balanced", "full", "thin"]
HairStyle = Literal["bald", "buzz", "short", "medium", "long"]
FacialHair = Literal["none", "stubble", "moustache", "goatee", "beard"]

HEX_COLOR = r"^#[0-9a-fA-F]{6}$"
STRICT = ConfigDict(extra="forbid")


# The same fields, ranges and names as the studio (frontend/lib/avatar/params.ts).
class AvatarBody(BaseModel):
    model_config = STRICT

    height_cm: float = Field(ge=140, le=210)
    weight_kg: float = Field(ge=35, le=160)
    shoulder_cm: float = Field(ge=34, le=60)
    chest_cm: float = Field(ge=70, le=140)
    waist_cm: float = Field(ge=55, le=130)
    hip_cm: float = Field(ge=70, le=145)
    arm_ratio: float = Field(ge=0, le=1)
    leg_ratio: float = Field(ge=0, le=1)
    torso_ratio: float = Field(ge=0, le=1)
    body_shape: BodyShape


class AvatarFace(BaseModel):
    model_config = STRICT

    face_shape: FaceShape
    face_width: float = Field(ge=0, le=1)
    face_length: float = Field(ge=0, le=1)
    forehead: float = Field(ge=0, le=1)
    jaw: float = Field(ge=0, le=1)
    chin: float = Field(ge=0, le=1)
    eye_shape: EyeShape
    eye_size: float = Field(ge=0, le=1)
    eye_spacing: float = Field(ge=0, le=1)
    eyebrow_shape: BrowShape
    nose_shape: NoseShape
    nose_width: float = Field(ge=0, le=1)
    lip_shape: LipShape
    lip_size: float = Field(ge=0, le=1)


class AvatarAppearance(BaseModel):
    model_config = STRICT

    skin_tone: str = Field(pattern=HEX_COLOR)
    hair_style: HairStyle
    hair_length: float = Field(ge=0, le=1)
    hair_color: str = Field(pattern=HEX_COLOR)
    facial_hair: FacialHair


class AvatarParams(BaseModel):
    model_config = STRICT

    schema_version: Literal[2]
    body: AvatarBody
    face: AvatarFace
    appearance: AvatarAppearance


class AvatarCreate(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    name: str = Field(min_length=1, max_length=60)
    params: AvatarParams
    make_active: bool = True


class AvatarUpdate(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    name: str | None = Field(default=None, min_length=1, max_length=60)
    params: AvatarParams | None = None

    @model_validator(mode="after")
    def needs_a_change(self):
        if self.name is None and self.params is None:
            raise ValueError("Provide a name or params to update")
        return self


class AvatarOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    name: str
    is_active: bool
    params: dict[str, Any]
    schema_version: int
    created_at: datetime
    updated_at: datetime


class AvatarVersionOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    schema_version: int
    created_at: datetime