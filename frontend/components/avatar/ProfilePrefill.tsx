"use client";

import { useEffect } from "react";
import { getMe } from "@/lib/api/account";
import { useSession } from "@/lib/auth/useSession";
import { useAvatarStore } from "@/lib/state/avatarStore";

// Signed-in people start from their saved height and weight. Does nothing for guests, and never
// overwrites changes the person has already made in the studio.
export default function ProfilePrefill() {
  const { session } = useSession();
  const token = session?.access_token;

  useEffect(() => {
    if (!token) return;
    let cancelled = false;
    getMe(token)
      .then((me) => {
        if (cancelled) return;
        const { height_cm, weight_kg } = me.measurements;
        const store = useAvatarStore.getState();
        if (height_cm !== null && weight_kg !== null && !store.dirty && store.avatarId === null) {
          store.loadFromProfile(height_cm, weight_kg);
        }
      })
      .catch(() => {
        /* the studio still works with the default avatar */
      });
    return () => {
      cancelled = true;
    };
  }, [token]);

  return null;
}