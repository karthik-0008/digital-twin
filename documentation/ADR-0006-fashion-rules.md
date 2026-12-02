# ADR-0006: Rule-based fashion recommendations

Status: accepted (Sprint 6)

Approach: a transparent rules engine, not an AI model. It lives in backend/app/engines/fashion
as plain data and small functions: colours.py (palette and undertone rules), catalog.py (garments
and their attributes), scoring.py, outfits.py, tips.py. It uses no database and no web framework,
so it can be tested on its own. Every suggestion carries a plain-language reason.

Inputs: occasion, weather (chosen by the person: hot, mild or cold), a "show me" focus
(everything, womenswear or menswear, chosen by the person and never guessed from gender), saved
style and category preferences, budget, skin undertone (from a 3-question quiz; only the result is
saved), skin tone and body proportions from the active avatar, and height.

Rules of the road:
- Preferences count most. Nothing is excluded because of body shape.
- Body shape and height only add small positive nudges (at most 0.08) and optional tips.
- Weight and BMI are not inputs and are never used. The API refuses requests that contain them.
- Results are deterministic: the same inputs always give the same outputs.
- Colour and style guidance is a starting point drawn from common styling guidance, kept as data
  so the owner can review and change it. rules_version is returned with every response.
- Prices are rough levels (tier 1 to 4), replaced by real products in Sprint 9.

Not included: real products, showing outfits on the avatar (Sprint 8), live weather.