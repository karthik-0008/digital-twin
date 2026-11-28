import { describe, expect, it } from "vitest";
import { parseProfile, validateEmail, validatePassword } from "./validation";

const good = { name: " Asha ", age: "25", gender: "female", country: "India" };

describe("validation", () => {
  it("accepts a normal email and rejects a broken one", () => {
    expect(validateEmail("a@b.com")).toBe(true);
    expect(validateEmail("not-an-email")).toBe(false);
  });

  it("requires passwords of at least 8 characters", () => {
    expect(validatePassword("short")).not.toBeNull();
    expect(validatePassword("longenough")).toBeNull();
  });

  it("parses a valid profile and trims text", () => {
    const r = parseProfile(good);
    expect(r).toEqual({
      ok: true,
      value: { name: "Asha", age: 25, gender: "female", country: "India" },
    });
  });

  it("treats gender as optional", () => {
    const r = parseProfile({ ...good, gender: "" });
    expect(r.ok && r.value.gender).toBeNull();
  });

  it("rejects under-18 and non-integer ages", () => {
    expect(parseProfile({ ...good, age: "17" }).ok).toBe(false);
    expect(parseProfile({ ...good, age: "25.5" }).ok).toBe(false);
    expect(parseProfile({ ...good, age: "" }).ok).toBe(false);
  });

  it("rejects empty name, short country and unknown gender", () => {
    const r = parseProfile({ name: "  ", age: "30", gender: "x", country: "I" });
    expect(r.ok).toBe(false);
    if (!r.ok) {
      expect(Object.keys(r.errors).sort()).toEqual(["country", "gender", "name"]);
    }
  });
});