import Link from "next/link";

export default function Landing() {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center bg-[#0b0f1a] px-6 text-center text-white">
      <h1 className="max-w-2xl text-4xl font-semibold tracking-tight sm:text-5xl">
        Your digital twin. Your style. No photos needed.
      </h1>
      <p className="mt-4 max-w-xl text-white/60">
        Build a 3D avatar from your own measurements, then get fashion and skincare guidance
        shaped around you.
      </p>
      <div className="mt-8 flex flex-wrap justify-center gap-3">
        <Link href="/register" className="rounded-md bg-white px-5 py-2.5 text-sm font-medium text-black">
          Create account
        </Link>
        <Link href="/login" className="rounded-md border border-white/20 px-5 py-2.5 text-sm">
          Log in
        </Link>
        <Link href="/studio" className="rounded-md border border-white/20 px-5 py-2.5 text-sm">
          Try the studio
        </Link>
      </div>
      <p className="mt-10 text-xs text-white/40">Early development build</p>
    </main>
  );
}