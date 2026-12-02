"""Short, optional styling tips. Always suggestions, never rules."""
from app.engines.fashion.colors import skin_depth, srgb_lightness, valid_hex
from app.engines.fashion.types import FashionInputs

METAL_TIPS = {
    "warm": "Gold-toned jewellery and watches tend to suit warm undertones.",
    "cool": "Silver-toned jewellery and watches tend to suit cool undertones.",
    "neutral": "Both gold and silver tend to work with neutral undertones, so choose what you like.",
}

DEPTH_TIPS = {
    "deep": "Rich, saturated colours stand out beautifully on deeper skin tones. Pair them with a lighter neutral for contrast.",
    "medium": "You can wear a wide range of colours. Contrast between your top and bottom adds interest.",
    "light": "Deep jewel tones and soft pastels both work well. Colours very close to your skin tone can look flat, so add contrast.",
}

OCCASION_TIPS = {
    "casual": "Build the outfit around one statement piece and keep everything else simple.",
    "work": "Breathable fabrics and a clean fit matter most. One structured layer instantly looks polished.",
    "party": "Pick one eye-catching element, such as a colour, a texture or jewellery, rather than all three.",
    "wedding": "In many Indian wedding traditions guests avoid black and plain white, and rich colours or ethnic wear are usually welcome. Check the family's customs.",
    "sports": "Choose breathable, stretchy fabrics and supportive footwear.",
}

WEATHER_TIPS = {
    "hot": "Light, loose natural fabrics such as cotton and linen keep you comfortable.",
    "mild": "Layers you can add or remove work best.",
    "cold": "Layer thin pieces under a warm outer layer rather than relying on one heavy item.",
}

SHAPE_TIPS = {
    "hourglass": "Optional: pieces that define the waist, such as belts or wrap styles, can show off your proportions.",
    "pear": "Optional: structured shoulders or lighter tops can balance proportions, if that is the look you want.",
    "apple": "Optional: open necklines and A-line or empire cuts are comfortable choices.",
    "inverted_triangle": "Optional: fuller skirts or wide-leg trousers can balance broader shoulders, if you like that effect.",
    "rectangle": "Optional: layering, belts or peplum details can create shape, or keep clean lines for a minimal look.",
    "athletic": "Optional: tailored fits show off your build.",
}

HEIGHT_TIPS = {
    "tall": "Longer layers and maxi lengths work well on taller frames.",
    "short": "High-waisted bottoms and single-colour looks can make an outfit look longer, if you like that effect.",
}


def build_tips(inputs: FashionInputs, shape: str | None, band: str | None) -> tuple:
    tips = []
    if inputs.undertone in METAL_TIPS:
        tips.append(METAL_TIPS[inputs.undertone])
    if valid_hex(inputs.skin_hex):
        tips.append(DEPTH_TIPS[skin_depth(srgb_lightness(inputs.skin_hex))])
    tips.append(OCCASION_TIPS[inputs.occasion])
    tips.append(WEATHER_TIPS[inputs.weather])
    if shape in SHAPE_TIPS:
        tips.append(SHAPE_TIPS[shape])
    if band in HEIGHT_TIPS:
        tips.append(HEIGHT_TIPS[band])
    if inputs.budget_max is not None:
        tips.append("Spend more on the pieces you wear most, such as shoes and a good fit, and less on trends.")
    tips.append("These are ideas, not rules. Wear what makes you feel good.")
    return tuple(tips)