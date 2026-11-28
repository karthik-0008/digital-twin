# ADR-0003: Measurements, BMI and preferences

Status: accepted (Sprint 3)

BMI = weight (kg) / height (m)^2, rounded to one decimal. It is calculated whenever it is read and
never stored, so it can never be out of date. It is shown as a plain number with a note that it
is a general screening figure. We deliberately show no "underweight/overweight" labels: they add
little for styling and can hurt body image. BMI alone is never used for body shape or clothing
recommendations (project rule).

Units: metric only (cm, kg) in the MVP. Accepted ranges: height 100-250 cm, weight 20-300 kg
(wide on purpose; the avatar studio has its own narrower slider ranges). Users are 18+.

Storage: height and weight are two nullable columns on the profiles table. Style preferences,
preferred clothing categories and budget live in a separate preferences table. Both are covered
by the data-processing consent and by account deletion.

Separate endpoints (/measurements, /preferences) keep the Sprint 2 /profile contract unchanged.