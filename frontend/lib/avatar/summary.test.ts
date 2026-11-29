import { describe, expect, it } from "vitest";
import { DEFAULT_PARAMS } from "./params";
import { summarizeAvatar } from "./summary";

describe("summarizeAvatar", () => {
  it("describes the default avatar", () => {
    expect(summarizeAvatar(DEFAULT_PARAMS)).toBe("172 cm, Custom body, Short hair");
  });

  it("uses the body shape and hair style names", () => {
    const p = JSON.parse(JSON.stringify(DEFAULT_PARAMS));
    p.body.height_cm = 180.4;
    p.body.body_shape = "inverted_triangle";
    p.appearance.hair_style = "long";
    expect(summarizeAvatar(p)).toBe("180 cm, Inverted triangle body, Long hair");
  });

  it("handles a bald avatar", () => {
    const p = JSON.parse(JSON.stringify(DEFAULT_PARAMS));
    p.appearance.hair_style = "bald";
    expect(summarizeAvatar(p)).toBe("172 cm, Custom body, Bald");
  });

  it("does not break on garbage from the server", () => {
    expect(summarizeAvatar(null)).toBe("172 cm, Custom body, Short hair");
    expect(summarizeAvatar({ body: { height_cm: "tall" } })).toBe("172 cm, Custom body, Short hair");
  });
});