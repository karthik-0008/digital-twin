import { afterEach, describe, expect, it, vi } from "vitest";
import { getRecommendations, getSkinProfile, saveSkinProfile } from "./fashion";

afterEach(() => {
  vi.unstubAllGlobals();
});

function mockFetch(body: unknown, status = 200) {
  const fn = vi.fn().mockResolvedValue({
    ok: status >= 200 && status < 300,
    status,
    statusText: "x",
    json: async () => body,
  });
  vi.stubGlobal("fetch", fn);
  return fn;
}

describe("fashion api", () => {
  it("asks for recommendations with only the choices the person made", async () => {
    const fn = mockFetch({});
    await getRecommendations("tok", { occasion: "work", weather: "hot", focus: "menswear" });
    const [url, init] = fn.mock.calls[0];
    expect(String(url)).toContain("/api/v1/fashion/recommendations");
    expect(init.method).toBe("POST");
    expect(init.headers.Authorization).toBe("Bearer tok");
    expect(JSON.parse(init.body)).toEqual({ occasion: "work", weather: "hot", focus: "menswear" });
  });

  it("never sends weight or BMI", async () => {
    const fn = mockFetch({});
    await getRecommendations("tok", { occasion: "casual", weather: "mild" });
    const text = String(fn.mock.calls[0][1].body).toLowerCase();
    expect(text).not.toContain("weight");
    expect(text).not.toContain("bmi");
  });

  it("reads and saves the undertone", async () => {
    const fn = mockFetch({ undertone: "warm" });
    await getSkinProfile("tok");
    await saveSkinProfile("tok", "warm");
    await saveSkinProfile("tok", null);
    expect(String(fn.mock.calls[0][0])).toContain("/api/v1/skin-profile");
    expect(fn.mock.calls[1][1].method).toBe("PUT");
    expect(JSON.parse(fn.mock.calls[1][1].body)).toEqual({ undertone: "warm" });
    expect(JSON.parse(fn.mock.calls[2][1].body)).toEqual({ undertone: null });
  });

  it("turns backend errors into ApiError", async () => {
    mockFetch({ error: { code: "consent_required", message: "need consent", details: null, request_id: "r" } }, 403);
    await expect(getRecommendations("tok", { occasion: "casual", weather: "mild" })).rejects.toMatchObject({
      status: 403,
      code: "consent_required",
    });
  });
});