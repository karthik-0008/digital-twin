"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useCallback, useEffect, useState } from "react";
import Shell from "@/components/auth/Shell";
import { errorClass, secondaryButtonClass } from "@/components/auth/styles";
import { getMe } from "@/lib/api/account";
import { type AvatarRecord, activateAvatar, deleteAvatar, listAvatars } from "@/lib/api/avatars";
import { errorMessage } from "@/lib/api/errors";
import { summarizeAvatar } from "@/lib/avatar/summary";
import { useRequireSession } from "@/lib/auth/useSession";

const MAX_AVATARS = 10;

export default function DashboardPage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const token = session?.access_token;
  const [name, setName] = useState<string | null>(null);
  const [avatars, setAvatars] = useState<AvatarRecord[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busyId, setBusyId] = useState<string | null>(null);

  const refresh = useCallback(async () => {
    if (!token) return;
    try {
      const [me, list] = await Promise.all([getMe(token), listAvatars(token)]);
      if (!me.profile) {
        router.replace("/onboarding");
        return;
      }
      setName(me.profile.name);
      setAvatars(list);
      setError(null);
    } catch (e) {
      setError(errorMessage(e));
    }
  }, [token, router]);

  useEffect(() => {
    void refresh();
  }, [refresh]);

  async function makeActive(avatar: AvatarRecord) {
    if (!token) return;
    setBusyId(avatar.id);
    try {
      await activateAvatar(token, avatar.id);
      await refresh();
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusyId(null);
    }
  }

  async function remove(avatar: AvatarRecord) {
    if (!token) return;
    if (!window.confirm(`Delete "${avatar.name}"? This cannot be undone.`)) return;
    setBusyId(avatar.id);
    try {
      await deleteAvatar(token, avatar.id);
      await refresh();
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusyId(null);
    }
  }

  if (sessionError) {
    return (
      <Shell title="Your digital twin">
        <div className={errorClass}>{sessionError}</div>
      </Shell>
    );
  }
  if (loading || !session || (avatars === null && !error)) {
    return (
      <Shell title="Your digital twin">
        <p className="text-sm text-white/60">Loading...</p>
      </Shell>
    );
  }

  const count = avatars?.length ?? 0;

  return (
    <Shell title={name ? `Hi ${name}, this is your digital twin` : "Your digital twin"} wide>
      {error && <div className={errorClass}>{error}</div>}

      <div className="mb-5 flex flex-wrap items-center justify-between gap-3">
        <p className="text-sm text-white/60">
          {count} of {MAX_AVATARS} avatars
        </p>
        {count < MAX_AVATARS ? (
          <Link href="/studio?new=1" className="rounded-md bg-white px-4 py-2 text-sm font-medium text-black">
            Create new avatar
          </Link>
        ) : (
          <span className="text-xs text-white/50">Delete an avatar to make room for a new one.</span>
        )}
      </div>

      {count === 0 && !error && (
        <div className="rounded-md border border-white/10 p-6 text-center text-sm text-white/70">
          You have no saved avatar yet. Create your first digital twin in the studio.
        </div>
      )}

      <ul className="grid gap-3 sm:grid-cols-2">
        {(avatars ?? []).map((a) => (
          <li key={a.id} className="rounded-lg border border-white/10 bg-white/5 p-4">
            <div className="flex items-start justify-between gap-2">
              <h2 className="font-medium">{a.name}</h2>
              {a.is_active && (
                <span className="rounded-full bg-emerald-500/20 px-2 py-0.5 text-xs text-emerald-300">Active</span>
              )}
            </div>
            <p className="mt-1 text-sm text-white/60">{summarizeAvatar(a.params)}</p>
            <p className="mt-1 text-xs text-white/40">
              Updated {new Date(a.updated_at).toLocaleDateString()}
            </p>
            <div className="mt-3 flex flex-wrap gap-2">
              <Link href={`/studio?avatar=${a.id}`} className="rounded-md bg-white px-3 py-1.5 text-xs font-medium text-black">
                Edit
              </Link>
              {!a.is_active && (
                <button
                  className="rounded-md border border-white/20 px-3 py-1.5 text-xs disabled:opacity-50"
                  disabled={busyId === a.id}
                  onClick={() => makeActive(a)}
                >
                  Make active
                </button>
              )}
              <button
                className="rounded-md border border-red-400/40 px-3 py-1.5 text-xs text-red-300 disabled:opacity-50"
                disabled={busyId === a.id}
                onClick={() => remove(a)}
              >
                Delete
              </button>
            </div>
          </li>
        ))}
      </ul>

      <div className="mt-8 grid gap-3 sm:grid-cols-3">
        <Link href="/fashion" className={`${secondaryButtonClass} block text-center`}>Fashion ideas</Link>
        <Link href="/profile" className={`${secondaryButtonClass} block text-center`}>Profile and measurements</Link>
        <Link href="/settings" className={`${secondaryButtonClass} block text-center`}>Settings</Link>
      </div>
    </Shell>
  );
}