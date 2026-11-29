import { afterEach, describe, expect, it, vi } from "vitest";
import { ApiError, apiFetch, getHealth } from "./client";

afterEach(() => {
  vi.unstubAllGlobals();
});

function mockFetch(status: number, body: unknown) {
  vi.stubGlobal(
    "fetch",
    vi.fn().mockResolvedValue({
      ok: status >= 200 && status < 300,
      status,
      statusText: "x",
      json: async () => body,
    }),
  );
}

describe("api client", () => {
  it("returns parsed JSON on success", async () => {
    mockFetch(200, { status: "ok" });

    expect(await getHealth()).toEqual({ status: "ok" });
  });

  it("throws ApiError using the standard backend error format", async () => {
    mockFetch(503, {
      error: {
        code: "database_unavailable",
        message: "down",
        details: null,
        request_id: "r1",
      },
    });

    await expect(apiFetch("/health/db")).rejects.toMatchObject({
      name: "ApiError",
      status: 503,
      code: "database_unavailable",
      requestId: "r1",
    });
  });

  it("throws a network ApiError when fetch itself fails", async () => {
    vi.stubGlobal(
      "fetch",
      vi.fn().mockRejectedValue(new Error("offline")),
    );

    const err = await apiFetch("/health").catch((e: unknown) => e);

    expect(err).toBeInstanceOf(ApiError);

    if (err instanceof ApiError) {
      expect(err.code).toBe("network_error");
    } else {
      throw new Error("Expected ApiError, but received a different error");
    }
  });
});