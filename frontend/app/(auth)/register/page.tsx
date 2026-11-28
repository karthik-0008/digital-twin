"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { type FormEvent, useState } from "react";
import Shell from "@/components/auth/Shell";
import { buttonClass, errorClass, inputClass, labelClass, noticeClass } from "@/components/auth/styles";
import { validateEmail, validatePassword } from "@/lib/auth/validation";
import { getSupabase } from "@/lib/supabase/client";

export default function RegisterPage() {
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setNotice(null);
    if (!validateEmail(email)) return setError("Enter a valid email address.");
    const passwordProblem = validatePassword(password);
    if (passwordProblem) return setError(passwordProblem);
    if (password !== confirm) return setError("Passwords do not match.");

    setBusy(true);
    try {
      const { data, error: signUpError } = await getSupabase().auth.signUp({
        email: email.trim(),
        password,
      });
      if (signUpError) {
        setError(signUpError.message);
      } else if (data.session) {
        router.push("/onboarding");
      } else {
        setNotice("Check your email to confirm your account, then log in.");
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : "Something went wrong.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <Shell title="Create account">
      {error && <div className={errorClass}>{error}</div>}
      {notice && <div className={noticeClass}>{notice}</div>}
      <form onSubmit={handleSubmit} className="space-y-4" noValidate>
        <div>
          <label className={labelClass} htmlFor="email">Email</label>
          <input id="email" type="email" autoComplete="email" className={inputClass} value={email} onChange={(e) => setEmail(e.target.value)} />
        </div>
        <div>
          <label className={labelClass} htmlFor="password">Password (8+ characters)</label>
          <input id="password" type="password" autoComplete="new-password" className={inputClass} value={password} onChange={(e) => setPassword(e.target.value)} />
        </div>
        <div>
          <label className={labelClass} htmlFor="confirm">Confirm password</label>
          <input id="confirm" type="password" autoComplete="new-password" className={inputClass} value={confirm} onChange={(e) => setConfirm(e.target.value)} />
        </div>
        <button type="submit" className={buttonClass} disabled={busy}>
          {busy ? "Creating..." : "Create account"}
        </button>
      </form>
      <p className="mt-4 text-sm text-white/60">
        Already registered? <Link href="/login" className="underline">Log in</Link>
      </p>
    </Shell>
  );
}