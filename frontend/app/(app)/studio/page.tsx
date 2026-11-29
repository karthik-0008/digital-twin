import { Suspense } from "react";
import StudioShell from "@/components/avatar/StudioShell";

export default function StudioPage() {
  return (
    <Suspense fallback={null}>
      <StudioShell />
    </Suspense>
  );
}