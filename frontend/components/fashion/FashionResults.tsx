"use client";

import type { PaletteColour, Recommendation } from "@/lib/api/fashion";
import { UNDERTONE_LABELS } from "@/lib/fashion/options";
import { CATEGORY_OPTIONS, STYLE_OPTIONS, labelFor } from "@/lib/preferences/options";

function Swatches({ title, colours }: { title: string; colours: PaletteColour[] }) {
  if (colours.length === 0) return null;
  return (
    <div className="mb-4">
      <h3 className="mb-2 text-xs uppercase tracking-wide text-white/50">{title}</h3>
      <ul className="flex flex-wrap gap-3">
        {colours.map((c) => (
          <li key={c.name} className="w-24 text-center">
            <div
              role="img"
              aria-label={`${c.name}: ${c.reason}`}
              title={c.reason}
              style={{ background: c.hex }}
              className="mx-auto h-10 w-10 rounded-full border border-white/25"
            />
            <div className="mt-1 text-xs">{c.name}</div>
          </li>
        ))}
      </ul>
    </div>
  );
}

export default function FashionResults({ result }: { result: Recommendation }) {
  const u = result.used;
  const chips: string[] = [];
  if (u.undertone && u.undertone in UNDERTONE_LABELS) {
    chips.push(`${UNDERTONE_LABELS[u.undertone as keyof typeof UNDERTONE_LABELS]} undertone`);
  }
  if (u.skin_tone_hex) chips.push("Your avatar's skin tone");
  for (const s of u.styles) chips.push(labelFor(STYLE_OPTIONS, s));
  for (const c of u.categories) chips.push(labelFor(CATEGORY_OPTIONS, c));
  if (u.budget_max !== null) chips.push(`Budget up to ${u.currency} ${u.budget_max}`);

  return (
    <div className="space-y-8">
      {chips.length > 0 && (
        <div>
          <p className="mb-2 text-xs text-white/50">Based on</p>
          <ul className="flex flex-wrap gap-2">
            {chips.map((c) => (
              <li key={c} className="rounded-full border border-white/15 px-3 py-1 text-xs text-white/80">{c}</li>
            ))}
          </ul>
        </div>
      )}

      {result.notes.length > 0 && (
        <ul className="space-y-1 rounded-md bg-white/5 p-3 text-xs text-white/70">
          {result.notes.map((n) => (
            <li key={n}>{n}</li>
          ))}
        </ul>
      )}

      <section>
        <h2 className="mb-3 text-lg font-medium">Your colours</h2>
        <Swatches title="Best for you" colours={result.palette.best} />
        <Swatches title="Neutrals that work" colours={result.palette.neutrals} />
        <Swatches title="Wear with care" colours={result.palette.sparingly} />
        <p className="text-xs text-white/40">Hover over or tap a colour to see why it was chosen.</p>
      </section>

      <section>
        <h2 className="mb-3 text-lg font-medium">Outfit ideas</h2>
        <ul className="grid gap-3 sm:grid-cols-2">
          {result.outfits.map((o) => (
            <li key={o.name + o.summary} className="rounded-lg border border-white/10 bg-white/5 p-4">
              <div className="flex items-start justify-between gap-2">
                <h3 className="font-medium">{o.name}</h3>
                <span className="rounded-full border border-white/15 px-2 py-0.5 text-xs text-white/60 capitalize">{o.audience}</span>
              </div>
              <ul className="mt-3 space-y-1.5">
                {o.pieces.map((p) => (
                  <li key={p.item_id} className="flex items-center gap-2 text-sm">
                    <span
                      aria-hidden="true"
                      style={{ background: p.colour_hex }}
                      className="inline-block h-4 w-4 shrink-0 rounded-full border border-white/25"
                    />
                    <span>
                      {p.colour_name} {p.name.toLowerCase()}
                    </span>
                  </li>
                ))}
              </ul>
              <ul className="mt-3 list-disc space-y-1 pl-4 text-xs text-white/60">
                {o.reasons.map((r) => (
                  <li key={r}>{r}</li>
                ))}
              </ul>
            </li>
          ))}
        </ul>
      </section>

      {result.styles.length > 0 && (
        <section>
          <h2 className="mb-3 text-lg font-medium">Styles to look for</h2>
          <div className="grid gap-3 sm:grid-cols-2">
            {result.styles.map((g) => (
              <div key={g.category} className="rounded-lg border border-white/10 p-4">
                <h3 className="mb-2 text-sm font-medium">{g.label}</h3>
                <ul className="space-y-1 text-sm">
                  {g.items.map((i) => (
                    <li key={i.item_id}>
                      {i.name}
                      <span className="block text-xs text-white/50">{i.reason}</span>
                    </li>
                  ))}
                </ul>
              </div>
            ))}
          </div>
        </section>
      )}

      <section>
        <h2 className="mb-3 text-lg font-medium">Styling tips</h2>
        <ul className="list-disc space-y-2 pl-5 text-sm text-white/80">
          {result.tips.map((t) => (
            <li key={t}>{t}</li>
          ))}
        </ul>
      </section>
    </div>
  );
}