"use client";

import Link from "next/link";
import { useState } from "react";
import { createAvatar, updateAvatar } from "@/lib/api/avatars";
import { errorMessage } from "@/lib/api/errors";
import { useSession } from "@/lib/auth/useSession";
import { hasUnsavedChanges, useAvatarStore } from "@/lib/state/avatarStore";

export default function SavePanel() {
  const { session, loading } = useSession();
  const token = session?.access_token;
  const avatarId = useAvatarStore((s) => s.avatarId);
  const name = useAvatarStore((s) => s.avatarName);
  const unsaved = useAvatarStore((s) => hasUnsavedChanges(s));
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  async function save() {
    if (!token) return;
    const store = useAvatarStore.getState();
    const trimmed = store.avatarName.trim();
    if (!trimmed) {
      setError("Give your avatar a name first.");
      setMessage(null);
      return;
    }
    const params = store.params;
    setBusy(true);
    setError(null);
    setMessage(null);
    try {
      const record = store.avatarId
        ? await updateAvatar(token, store.avatarId, { name: trimmed, params })
        : await createAvatar(token, { name: trimmed, params });
      useAvatarStore.getState().markSaved(record.id, record.name, params);
      setMessage("Saved.");
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusy(false);
    }
  }

  if (!token) {
    return (
      <div className="mb-5 rounded-md border border-white/10 bg-white/5 p-3 text-xs text-white/70">
        {loading ? (
          "Checking your session..."
        ) : (
          <>
            <Link href="/login" className="underline">Log in</Link> to save your avatar.
          </>
        )}
      </div>
    );
  }

  return (
    <div className="mb-5 rounded-md border border-white/10 bg-white/5 p-3">
      <label className="mb-1 block text-xs text-white/60" htmlFor="avatar-name">
        Avatar name
      </label>
      <input
        id="avatar-name"
        maxLength={60}
        value={name}
        placeholder="For example: Everyday me"
        onChange={(e) => useAvatarStore.getState().setAvatarName(e.target.value)}
        className="w-full rounded-md border border-white/15 bg-[#0b0f1a] px-3 py-2 text-sm text-white outline-none focus:border-white/50"
      />
      <button
        onClick={save}
        disabled={busy || (avatarId !== null && !unsaved)}
        className="mt-2 w-full rounded-md bg-white px-3 py-2 text-sm font-medium text-black disabled:opacity-50"
      >
        {busy ? "Saving..." : avatarId ? "Save changes" : "Save as new avatar"}
      </button>
      {avatarId !== null && unsaved && (
        <button
          onClick={() => useAvatarStore.getState().revertToSaved()}
          disabled={busy}
          className="mt-2 w-full rounded-md border border-white/20 px-3 py-2 text-sm disabled:opacity-50"
        >
          Discard changes
        </button>
      )}
      {message && <p className="mt-2 text-xs text-emerald-300">{message}</p>}
      {error && <p className="mt-2 text-xs text-red-300">{error}</p>}
      {avatarId !== null && !unsaved && !message && <p className="mt-2 text-xs text-white/50">All changes saved.</p>}
      <Link href="/dashboard" className="mt-3 block text-xs underline text-white/70">
        My avatars
      </Link>
    </div>
  );
}