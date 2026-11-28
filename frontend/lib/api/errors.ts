import { ApiError } from "./client";

export function errorMessage(e: unknown): string {
  if (e instanceof ApiError) {
    return e.code === "network_error" ? "Cannot reach the server. Is the backend running?" : e.message;
  }
  if (e instanceof Error) return e.message;
  return "Something went wrong.";
}