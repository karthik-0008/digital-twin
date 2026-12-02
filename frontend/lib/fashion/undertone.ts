import type { Undertone } from "../api/fashion";

export interface QuizQuestion {
  id: string;
  text: string;
  options: { label: string; value: Undertone }[];
}

// A quick guide, not a measurement. Only the result is ever saved, never the answers.
export const QUIZ: QuizQuestion[] = [
  {
    id: "veins",
    text: "In daylight, the veins on your inner wrist look...",
    options: [
      { label: "Mostly blue or purple", value: "cool" },
      { label: "Mostly green or olive", value: "warm" },
      { label: "A mix, hard to tell", value: "neutral" },
    ],
  },
  {
    id: "jewellery",
    text: "Which jewellery usually looks best on you?",
    options: [
      { label: "Silver or white metals", value: "cool" },
      { label: "Gold or yellow metals", value: "warm" },
      { label: "Both look fine", value: "neutral" },
    ],
  },
  {
    id: "sun",
    text: "In the sun, your skin usually...",
    options: [
      { label: "Burns easily and turns pink or red", value: "cool" },
      { label: "Tans easily to a golden or bronze shade", value: "warm" },
      { label: "Burns first, then tans", value: "neutral" },
    ],
  },
];

// The most common answer wins. If every answer is different, neutral is the fairest result.
// Returns null until every question is answered.
export function computeUndertone(answers: (Undertone | null)[]): Undertone | null {
  if (answers.length !== QUIZ.length || answers.some((a) => a === null)) return null;
  const counts: Record<Undertone, number> = { cool: 0, warm: 0, neutral: 0 };
  for (const a of answers) {
    if (a) counts[a] += 1;
  }
  const top = Math.max(counts.cool, counts.warm, counts.neutral);
  const winners = (Object.keys(counts) as Undertone[]).filter((k) => counts[k] === top);
  return winners.length === 1 ? winners[0] : "neutral";
}