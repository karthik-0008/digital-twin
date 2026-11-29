"use client";

import { useSearchParams } from "next/navigation";
import { useEffect, useRef, useState } from "react";
import { getAvatar, listAvatars } from "@/lib/api/avatars";
import { errorMessage } from "@/lib/api/errors";
import { useSession } from "@/lib/auth/useSession";
import { hasUnsavedChanges, useAvatarStore } from "@/lib/state/avatarStore";
import AvatarCanvas from "./AvatarCanvas";
import ControlPanel from "./ControlPanel";
import ProfilePrefill from "./ProfilePrefill";

// /studio?avatar=<id> edits a saved avatar, /studio?new=1 starts a fresh one, and plain /studio
// opens the active avatar for signed-in people (or the default look for guests).
export default function StudioShell() {
  const search = useSearchParams();
  const avatarParam = search?.get("avatar") ?? null;
  const wantsNew = search?.get("new") === "1";
  const { session } = useSession();
  const token = session?.access_token;
  const handled = useRef<string | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const unsaved = useAvatarStore((s) => hasUnsavedChanges(s));

  useEffect(() => {
    const key = `${avatarParam ?? ""}|${wantsNew ? "new" : ""}`;

    if (wantsNew && !avatarParam) {
      if (handled.current !== key) {
        handled.current = key;
        useAvatarStore.getState().newAvatar();
      }
      return;
    }
    if (!token || handled.current === key) return;
    handled.current = key;
    setLoadError(null);

    if (avatarParam) {
      getAvatar(token, avatarParam)
        .then((record) => useAvatarStore.getState().loadAvatar(record.id, record.name, record.params))
        .catch((e) => setLoadError(errorMessage(e)));
    } else {
      listAvatars(token)
        .then((list) => {
          const store = useAvatarStore.getState();
          const active = list.find((a) => a.is_active);
          if (active && store.avatarId === null && !store.dirty) {
            store.loadAvatar(active.id, active.name, active.params);
          }
        })
        .catch(() => {
          /* the studio still works with the default avatar */
        });
    }
  }, [avatarParam, wantsNew, token]);

  // Warn before closing the tab with unsaved work (only useful for people who can save).
  useEffect(() => {
    if (!unsaved || !token) return;
    const warn = (e: BeforeUnloadEvent) => {
      e.preventDefault();
      e.returnValue = "";
    };
    window.addEventListener("beforeunload", warn);
    return () => window.removeEventListener("beforeunload", warn);
  }, [unsaved, token]);

  return (
    <main className="flex h-screen w-screen">
      <ProfilePrefill />
      <ControlPanel />
      <div className="relative flex-1">
        {loadError && (
          <div className="absolute left-4 right-4 top-4 z-10 rounded-md bg-red-500/20 px-3 py-2 text-sm text-red-200">
            Could not open that avatar: {loadError}
          </div>
        )}
        <AvatarCanvas />
      </div>
    </main>
  );
}