import type { AvatarParams } from "../avatar/params";
import { apiFetch } from "./client";

export interface AvatarRecord {
  id: string;
  name: string;
  is_active: boolean;
  params: unknown; // read it with migrateParams before use
  schema_version: number;
  created_at: string;
  updated_at: string;
}

export interface AvatarVersionRecord {
  id: string;
  schema_version: number;
  created_at: string;
}

export interface AvatarCreateInput {
  name: string;
  params: AvatarParams;
  make_active?: boolean;
}

export interface AvatarUpdateInput {
  name?: string;
  params?: AvatarParams;
}

const authHeaders = (token: string) => ({ Authorization: `Bearer ${token}` });
const path = (id: string) => `/avatars/${encodeURIComponent(id)}`;

export const listAvatars = (token: string) =>
  apiFetch<AvatarRecord[]>("/avatars", { headers: authHeaders(token) });

export const getAvatar = (token: string, id: string) =>
  apiFetch<AvatarRecord>(path(id), { headers: authHeaders(token) });

export const createAvatar = (token: string, body: AvatarCreateInput) =>
  apiFetch<AvatarRecord>("/avatars", {
    method: "POST",
    headers: authHeaders(token),
    body: JSON.stringify(body),
  });

export const updateAvatar = (token: string, id: string, body: AvatarUpdateInput) =>
  apiFetch<AvatarRecord>(path(id), {
    method: "PUT",
    headers: authHeaders(token),
    body: JSON.stringify(body),
  });

export const activateAvatar = (token: string, id: string) =>
  apiFetch<AvatarRecord>(`${path(id)}/activate`, { method: "POST", headers: authHeaders(token) });

export const deleteAvatar = (token: string, id: string) =>
  apiFetch<{ status: string }>(path(id), { method: "DELETE", headers: authHeaders(token) });

export const listVersions = (token: string, id: string) =>
  apiFetch<AvatarVersionRecord[]>(`${path(id)}/versions`, { headers: authHeaders(token) });