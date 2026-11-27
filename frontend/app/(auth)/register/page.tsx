import Link from "next/link";

export default function RegisterPage() {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center bg-[#0b0f1a] text-white">
      <h1 className="text-2xl font-semibold">Create account</h1>
      <p className="mt-2 text-sm text-white/60">
        Not available yet. Authentication is planned for Sprint 2.
      </p>
      <Link href="/" className="mt-6 text-sm underline">
        Back to home
      </Link>
    </main>
  );
}