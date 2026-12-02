import { apiFetch } from "./client";

export type Occasion = "casual" | "work" | "party" | "wedding" | "sports";
export type Weather = "hot" | "mild" | "cold";
export type Focus = "all" | "womenswear" | "menswear";
export type Undertone = "cool" | "warm" | "neutral";

export interface RecommendationRequest {
  occasion: Occasion;
  weather: Weather;
  focus?: Focus;
  avatar_id?: string;
}

export interface PaletteColour {
  name: string;
  hex: string;
  reason: string;
}

export interface Piece {
  slot: string;
  item_id: string;
  name: string;
  category: string;
  colour_name: string;
  colour_hex: string;
}

export interface Outfit {
  name: string;
  summary: string;
  audience: string;
  pieces: Piece[];
  reasons: string[];
  score: number;
}

export interface StyleGroup {
  category: string;
  label: string;
  items: { item_id: string; name: string; reason: string }[];
}

export interface Recommendation {
  rules_version: string;
  used: {
    occasion: string;
    weather: string;
    focus: string;
    undertone: string | null;
    skin_tone_hex: string | null;
    body_shape: string | null;
    height_band: string | null;
    styles: string[];
    categories: string[];
    budget_min: number | null;
    budget_max: number | null;
    currency: string;
  };
  palette: { best: PaletteColour[]; neutrals: PaletteColour[]; sparingly: PaletteColour[] };
  styles: StyleGroup[];
  outfits: Outfit[];
  tips: string[];
  notes: string[];
}

const authHeaders = (token: string) => ({ Authorization: `Bearer ${token}` });

export const getSkinProfile = (token: string) =>
  apiFetch<{ undertone: Undertone | null }>("/skin-profile", { headers: authHeaders(token) });

export const saveSkinProfile = (token: string, undertone: Undertone | null) =>
  apiFetch<{ undertone: Undertone | null }>("/skin-profile", {
    method: "PUT",
    headers: authHeaders(token),
    body: JSON.stringify({ undertone }),
  });

export const getRecommendations = (token: string, body: RecommendationRequest) =>
  apiFetch<Recommendation>("/fashion/recommendations", {
    method: "POST",
    headers: authHeaders(token),
    body: JSON.stringify(body),
  });