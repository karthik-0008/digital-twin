"use client";

import type { Session } from "@supabase/supabase-js";
import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import { getSupabase } from "../supabase/client";

export function useSession() {
  const [session, setSession] = useState<Session | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    let unsubscribe: (() => void) | undefined;
    try {
      const supabase = getSupabase();
      supabase.auth.getSession().then(({ data }) => {
        setSession(data.session);
        setLoading(false);
      });
      const { data } = supabase.auth.onAuthStateChange((_event, next) => {
        setSession(next);
        setLoading(false);
      });
      unsubscribe = () => data.subscription.unsubscribe();
    } catch (e) {
      setError(e instanceof Error ? e.message : "Could not start the session.");
      setLoading(false);
    }
    return () => unsubscribe?.();
  }, []);

  return { session, loading, error };
}

// Convenience page guard. Real protection is the backend checking the token on every request.
export function useRequireSession() {
  const router = useRouter();
  const state = useSession();
  useEffect(() => {
    if (!state.loading && !state.session && !state.error) router.replace("/login");
  }, [state.loading, state.session, state.error, router]);
  return state;
}