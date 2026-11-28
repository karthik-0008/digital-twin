import type { ReactNode } from "react";

export default function Shell({ title, children }: { title: string; children: ReactNode }) {
  return (
    <main className="flex min-h-screen items-center justify-center bg-[#0b0f1a] px-4 text-white">
      <div className="w-full max-w-md rounded-xl border border-white/10 bg-[#0f1424] p-6">
        <h1 className="mb-4 text-xl font-semibold">{title}</h1>
        {children}
      </div>
    </main>
  );
}