import { describe, expect, it } from "vitest";
import { FOCUS_OPTIONS, OCCASION_OPTIONS, WEATHER_OPTIONS } from "./options";
import { QUIZ, computeUndertone } from "./undertone";

describe("undertone quiz", () => {
  it("has three questions with a cool, warm and neutral answer each", () => {
    expect(QUIZ).toHaveLength(3);
    for (const q of QUIZ) {
      expect(q.options.map((o) => o.value).sort()).toEqual(["cool", "neutral", "warm"]);
    }
  });

  it("returns nothing until every question is answered", () => {
    expect(computeUndertone([])).toBeNull();
    expect(computeUndertone(["warm", "warm"])).toBeNull();
    expect(computeUndertone(["warm", null, "warm"])).toBeNull();
  });

  it("returns the most common answer", () => {
    expect(computeUndertone(["warm", "warm", "warm"])).toBe("warm");
    expect(computeUndertone(["cool", "warm", "cool"])).toBe("cool");
    expect(computeUndertone(["neutral", "warm", "neutral"])).toBe("neutral");
    expect(computeUndertone(["warm", "cool", "warm"])).toBe("warm");
  });

  it("returns neutral when every answer is different", () => {
    expect(computeUndertone(["cool", "warm", "neutral"])).toBe("neutral");
    expect(computeUndertone(["warm", "neutral", "cool"])).toBe("neutral");
  });
});

describe("fashion options", () => {
  it("have unique values and labels", () => {
    for (const list of [OCCASION_OPTIONS, WEATHER_OPTIONS, FOCUS_OPTIONS]) {
      expect(new Set(list.map((o) => o.value)).size).toBe(list.length);
      expect(new Set(list.map((o) => o.label)).size).toBe(list.length);
    }
  });

  it("match the choices the server accepts", () => {
    expect(OCCASION_OPTIONS.map((o) => o.value)).toEqual(["casual", "work", "party", "wedding", "sports"]);
    expect(WEATHER_OPTIONS.map((o) => o.value)).toEqual(["hot", "mild", "cold"]);
    expect(FOCUS_OPTIONS.map((o) => o.value)).toEqual(["all", "womenswear", "menswear"]);
  });
});