from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

Style = Literal[
    "casual", "smart_casual", "formal", "streetwear", "ethnic", "sporty", "minimalist", "party"
]
Category = Literal[
    "shirts",
    "t_shirts",
    "trousers",
    "jeans",
    "jackets",
    "dresses",
    "ethnic_wear",
    "western_wear",
    "footwear",
    "accessories",
]
Currency = Literal["INR", "USD", "EUR", "GBP"]


class MeasurementsIn(BaseModel):
    height_cm: float = Field(ge=100, le=250)
    weight_kg: float = Field(ge=20, le=300)


class MeasurementsOut(BaseModel):
    height_cm: float | None = None
    weight_kg: float | None = None
    bmi: float | None = None


class PreferencesIn(BaseModel):
    clothing_styles: list[Style] = Field(default_factory=list, max_length=8)
    categories: list[Category] = Field(default_factory=list, max_length=10)
    budget_min: int | None = Field(default=None, ge=0, le=10_000_000)
    budget_max: int | None = Field(default=None, ge=0, le=10_000_000)
    currency: Currency = "INR"

    @field_validator("clothing_styles", "categories")
    @classmethod
    def remove_duplicates(cls, value: list[str]) -> list[str]:
        return list(dict.fromkeys(value))

    @model_validator(mode="after")
    def budget_range_is_ordered(self):
        if (
            self.budget_min is not None
            and self.budget_max is not None
            and self.budget_max < self.budget_min
        ):
            raise ValueError("budget_max must be at least budget_min")
        return self


class PreferencesOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    clothing_styles: list[str]
    categories: list[str]
    budget_min: int | None
    budget_max: int | None
    currency: str


def empty_preferences() -> PreferencesOut:
    return PreferencesOut(
        clothing_styles=[], categories=[], budget_min=None, budget_max=None, currency="INR"
    )