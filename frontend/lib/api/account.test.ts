import { afterEach, describe, expect, it, vi } from "vitest";
import { deleteAccount, getMe, recordConsent, saveProfile } from "./account";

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

describe("account api", () => {
  it("sends the bearer token when reading the current user", async () => {
    const fn = mockFetch({ id: "1", email: null, profile: null, data_processing_consent: false });
    await getMe("tok");
    const [url, init] = fn.mock.calls[0];
    expect(String(url)).toContain("/api/v1/me");
    expect(init.headers.Authorization).toBe("Bearer tok");
  });

  it("saves the profile with PUT and a JSON body", async () => {
    const fn = mockFetch({});
    await saveProfile("tok", { name: "Asha", age: 25, gender: null, country: "India" });
    const [url, init] = fn.mock.calls[0];
    expect(String(url)).toContain("/api/v1/profile");
    expect(init.method).toBe("PUT");
    expect(JSON.parse(init.body)).toEqual({ name: "Asha", age: 25, gender: null, country: "India" });
  });

  it("records the data processing consent", async () => {
    const fn = mockFetch({});
    await recordConsent("tok", true);
    const body = JSON.parse(fn.mock.calls[0][1].body);
    expect(body).toEqual({ type: "data_processing", version: "1.0", granted: true });
  });

  it("deletes the account with DELETE", async () => {
    const fn = mockFetch({ status: "deleted" });
    await deleteAccount("tok");
    expect(fn.mock.calls[0][1].method).toBe("DELETE");
  });

  it("turns backend errors into ApiError", async () => {
    mockFetch(
      { error: { code: "consent_required", message: "need consent", details: null, request_id: "r" } },
      403,
    );
    await expect(saveProfile("tok", { name: "A", age: 20, gender: null, country: "IN" })).rejects.toMatchObject({
      status: 403,
      code: "consent_required",
    });
  });
});