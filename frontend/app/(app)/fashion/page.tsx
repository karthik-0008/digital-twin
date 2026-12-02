"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import Shell from "@/components/auth/Shell";
import { errorClass, secondaryButtonClass } from "@/components/auth/styles";
import FashionResults from "@/components/fashion/FashionResults";
import UndertoneQuiz from "@/components/fashion/UndertoneQuiz";
import { getMe } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import {
  type Focus,
  type Occasion,
  type Recommendation,
  type Undertone,
  type Weather,
  getRecommendations,
  getSkinProfile,
  saveSkinProfile,
} from "@/lib/api/fashion";
import { useRequireSession } from "@/lib/auth/useSession";
import {
  FOCUS_OPTIONS,
  OCCASION_OPTIONS,
  UNDERTONE_LABELS,
  WEATHER_OPTIONS,
} from "@/lib/fashion/options";

function Choice<T extends string>(props: {
  label: string;
  options: { value: T; label: string }[];
  value: T;
  onChange: (v: T) => void;
}) {
  return (
    <div>
      <div className="mb-1 text-xs text-white/50">{props.label}</div>
      <div className="flex flex-wrap gap-1.5">
        {props.options.map((o) => (
          <button
            key={o.value}
            type="button"
            aria-pressed={props.value === o.value}
            onClick={() => props.onChange(o.value)}
            className={`rounded-md border px-3 py-1.5 text-xs ${
              props.value === o.value ? "border-white bg-white text-black" : "border-white/20"
            }`}
          >
            {o.label}
          </button>
        ))}
      </div>
    </div>
  );
}

export default function FashionPage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const token = session?.access_token;

  const [undertone, setUndertone] = useState<Undertone | null | undefined>(undefined);
  const [showQuiz, setShowQuiz] = useState(false);
  const [occasion, setOccasion] = useState<Occasion>("casual");
  const [weather, setWeather] = useState<Weather>("mild");
  const [focus, setFocus] = useState<Focus>("all");
  const [result, setResult] = useState<Recommendation | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!token) return;
    let cancelled = false;
    Promise.all([getMe(token), getSkinProfile(token)])
      .then(([me, skin]) => {
        if (cancelled) return;
        if (!me.profile) {
          router.replace("/onboarding");
          return;
        }
        setUndertone(skin.undertone);
      })
      .catch((e) => {
        if (!cancelled) setError(errorMessage(e));
      });
    return () => {
      cancelled = true;
    };
  }, [token, router]);

  useEffect(() => {
    if (!token || undertone === undefined) return;
    let cancelled = false;
    setBusy(true);
    getRecommendations(token, { occasion, weather, focus })
      .then((r) => {
        if (cancelled) return;
        setResult(r);
        setError(null);
      })
      .catch((e) => {
        if (!cancelled) setError(errorMessage(e));
      })
      .finally(() => {
        if (!cancelled) setBusy(false);
      });
    return () => {
      cancelled = true;
    };
  }, [token, undertone, occasion, weather, focus]);

  async function chooseUndertone(value: Undertone | null) {
    if (!token) return;
    await saveSkinProfile(token, value);
    setUndertone(value);
    setShowQuiz(false);
  }

  if (sessionError) {
    return (
      <Shell title="Fashion ideas" wide>
        <div className={errorClass}>{sessionError}</div>
      </Shell>
    );
  }
  if (loading || !session || (undertone === undefined && !error)) {
    return (
      <Shell title="Fashion ideas" wide>
        <p className="text-sm text-white/60">Loading...</p>
      </Shell>
    );
  }

  return (
    <Shell title="Fashion ideas for you" wide>
      {error && <div className={errorClass}>{error}</div>}

      <div className="mb-6 space-y-4">
        <Choice label="Occasion" options={OCCASION_OPTIONS} value={occasion} onChange={setOccasion} />
        <Choice label="Weather" options={WEATHER_OPTIONS} value={weather} onChange={setWeather} />
        <Choice label="Show me" options={FOCUS_OPTIONS} value={focus} onChange={setFocus} />
      </div>

      <div className="mb-6">
        {showQuiz || undertone === null ? (
          <UndertoneQuiz
            onResult={chooseUndertone}
            onCancel={undertone === null ? undefined : () => setShowQuiz(false)}
          />
        ) : (
          <p className="text-sm text-white/70">
            Your undertone: <b>{undertone ? UNDERTONE_LABELS[undertone] : "Not set"}</b>{" "}
            <button className="ml-2 underline" onClick={() => setShowQuiz(true)}>
              Change
            </button>
          </p>
        )}
      </div>

      {busy && !result && <p className="text-sm text-white/60">Finding ideas...</p>}
      {result && (
        <div className={busy ? "opacity-60 transition-opacity" : ""}>
          <FashionResults result={result} />
        </div>
      )}

      <p className="mt-8 text-xs text-white/40">
        These are suggestions, not rules. Change your styles, categories and budget in your{" "}
        <Link href="/profile" className="underline">profile</Link>.
      </p>
      <div className="mt-4 grid gap-3 sm:grid-cols-2">
        <Link href="/dashboard" className={`${secondaryButtonClass} block text-center`}>My digital twin</Link>
        <Link href="/studio" className={`${secondaryButtonClass} block text-center`}>Open the studio</Link>
      </div>
    </Shell>
  );
}