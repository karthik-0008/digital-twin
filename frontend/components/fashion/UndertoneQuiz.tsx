"use client";

import { useState } from "react";
import type { Undertone } from "@/lib/api/fashion";
import { errorMessage } from "@/lib/api/errors";
import { QUIZ, computeUndertone } from "@/lib/fashion/undertone";
import { UNDERTONE_LABELS } from "@/lib/fashion/options";

interface Props {
  onResult: (undertone: Undertone) => Promise<void>;
  onCancel?: () => void;
}

export default function UndertoneQuiz({ onResult, onCancel }: Props) {
  const [answers, setAnswers] = useState<(Undertone | null)[]>(QUIZ.map(() => null));
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const result = computeUndertone(answers);

  async function save(value: Undertone) {
    setBusy(true);
    setError(null);
    try {
      await onResult(value);
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="rounded-lg border border-white/10 bg-white/5 p-4">
      <h2 className="font-medium">Find your skin undertone</h2>
      <p className="mt-1 text-xs text-white/60">
        A quick guide, not a measurement. We only save the result (cool, warm or neutral), not your
        answers, and you can change it any time.
      </p>

      <div className="mt-4 space-y-4">
        {QUIZ.map((q, qi) => (
          <div key={q.id}>
            <p className="mb-2 text-sm">{q.text}</p>
            <div className="flex flex-wrap gap-2">
              {q.options.map((o) => (
                <button
                  key={o.label}
                  type="button"
                  aria-pressed={answers[qi] === o.value}
                  onClick={() => setAnswers(answers.map((a, i) => (i === qi ? o.value : a)))}
                  className={`rounded-md border px-3 py-1.5 text-xs ${
                    answers[qi] === o.value ? "border-white bg-white text-black" : "border-white/20"
                  }`}
                >
                  {o.label}
                </button>
              ))}
            </div>
          </div>
        ))}
      </div>

      {result && (
        <p className="mt-4 text-sm">
          Your result: <b>{UNDERTONE_LABELS[result]}</b>
        </p>
      )}
      {error && <p className="mt-2 text-xs text-red-300">{error}</p>}

      <div className="mt-4 flex flex-wrap gap-2">
        <button
          type="button"
          disabled={!result || busy}
          onClick={() => result && save(result)}
          className="rounded-md bg-white px-4 py-2 text-sm font-medium text-black disabled:opacity-40"
        >
          {busy ? "Saving..." : "Save my undertone"}
        </button>
        {onCancel && (
          <button type="button" disabled={busy} onClick={onCancel} className="rounded-md border border-white/20 px-4 py-2 text-sm">
            Cancel
          </button>
        )}
      </div>

      <div className="mt-4 border-t border-white/10 pt-3 text-xs text-white/60">
        Already know yours?{" "}
        {(["cool", "warm", "neutral"] as Undertone[]).map((u) => (
          <button
            key={u}
            type="button"
            disabled={busy}
            onClick={() => save(u)}
            className="mr-2 rounded border border-white/20 px-2 py-1 text-white/80 disabled:opacity-40"
          >
            {UNDERTONE_LABELS[u]}
          </button>
        ))}
      </div>
    </section>
  );
}