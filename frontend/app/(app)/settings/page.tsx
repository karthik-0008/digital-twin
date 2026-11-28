"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import Shell from "@/components/auth/Shell";
import { errorClass, inputClass, secondaryButtonClass } from "@/components/auth/styles";
import { deleteAccount } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import { useRequireSession } from "@/lib/auth/useSession";
import { getSupabase } from "@/lib/supabase/client";

export default function SettingsPage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const [confirmText, setConfirmText] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const token = session?.access_token;

  async function logout() {
    await getSupabase().auth.signOut();
    router.push("/");
  }

  async function removeAccount() {
    if (!token) return;
    setError(null);
    setBusy(true);
    try {
      await deleteAccount(token);
      await getSupabase().auth.signOut();
      router.push("/");
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusy(false);
    }
  }

  if (sessionError) {
    return (
      <Shell title="Settings">
        <div className={errorClass}>{sessionError}</div>
      </Shell>
    );
  }
  if (loading || !session) {
    return (
      <Shell title="Settings">
        <p className="text-sm text-white/60">Loading...</p>
      </Shell>
    );
  }

  return (
    <Shell title="Settings">
      {error && <div className={errorClass}>{error}</div>}
      <p className="mb-4 text-sm text-white/60">Signed in as {session.user.email}</p>
      <div className="space-y-3">
        <button className={secondaryButtonClass} onClick={logout}>Log out</button>
        <Link href="/profile" className={`${secondaryButtonClass} block text-center`}>Back to profile</Link>
      </div>

      <div className="mt-8 rounded-md border border-red-400/30 p-4">
        <h2 className="text-sm font-semibold text-red-300">Delete account</h2>
        <p className="mt-1 text-xs text-white/60">
          This permanently deletes your login, profile and consent records. It cannot be undone.
          Type DELETE to confirm.
        </p>
        <input className={`${inputClass} mt-3`} value={confirmText} onChange={(e) => setConfirmText(e.target.value)} />
        <button
          className="mt-3 w-full rounded-md bg-red-500 px-4 py-2.5 text-sm font-medium text-white disabled:opacity-40"
          disabled={busy || confirmText !== "DELETE"}
          onClick={removeAccount}
        >
          {busy ? "Deleting..." : "Delete my account"}
        </button>
      </div>
    </Shell>
  );
}