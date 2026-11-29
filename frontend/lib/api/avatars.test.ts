import { afterEach, describe, expect, it, vi } from "vitest";
import { DEFAULT_PARAMS } from "../avatar/params";
import {
  activateAvatar,
  createAvatar,
  deleteAvatar,
  getAvatar,
  listAvatars,
  updateAvatar,
} from "./avatars";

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

describe("avatar api", () => {
  it("lists avatars with the bearer token", async () => {
    const fn = mockFetch([]);
    await listAvatars("tok");
    const [url, init] = fn.mock.calls[0];
    expect(String(url)).toContain("/api/v1/avatars");
    expect(init.headers.Authorization).toBe("Bearer tok");
  });

  it("creates an avatar with POST and the full avatar numbers", async () => {
    const fn = mockFetch({});
    await createAvatar("tok", { name: "Me", params: DEFAULT_PARAMS });
    const [, init] = fn.mock.calls[0];
    expect(init.method).toBe("POST");
    const sent = JSON.parse(init.body);
    expect(sent.name).toBe("Me");
    expect(sent.params.schema_version).toBe(2);
    expect(sent.params.face.jaw).toBe(0.5);
  });

  it("updates, activates, reads and deletes by id", async () => {
    const fn = mockFetch({});
    await updateAvatar("tok", "abc", { name: "New" });
    await activateAvatar("tok", "abc");
    await getAvatar("tok", "abc");
    await deleteAvatar("tok", "abc");
    const calls = fn.mock.calls.map(([url, init]) => [String(url), init.method ?? "GET"]);
    expect(calls[0][0]).toContain("/api/v1/avatars/abc");
    expect(calls[0][1]).toBe("PUT");
    expect(calls[1][0]).toContain("/api/v1/avatars/abc/activate");
    expect(calls[1][1]).toBe("POST");
    expect(calls[2][1]).toBe("GET");
    expect(calls[3][1]).toBe("DELETE");
  });

  it("escapes the id in the address", async () => {
    const fn = mockFetch({});
    await getAvatar("tok", "../me");
    expect(String(fn.mock.calls[0][0])).not.toContain("/../");
  });

  it("turns backend errors into ApiError", async () => {
    mockFetch({ error: { code: "avatar_limit_reached", message: "full", details: null, request_id: "r" } }, 409);
    await expect(createAvatar("tok", { name: "x", params: DEFAULT_PARAMS })).rejects.toMatchObject({
      status: 409,
      code: "avatar_limit_reached",
    });
  });
});