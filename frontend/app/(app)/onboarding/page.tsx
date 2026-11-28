"use client";

import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import ProfileForm from "@/components/auth/ProfileForm";
import Shell from "@/components/auth/Shell";
import { errorClass } from "@/components/auth/styles";
import { type Me, getMe, recordConsent, saveProfile } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import { useRequireSession } from "@/lib/auth/useSession";

export default function OnboardingPage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const [me, setMe] = useState<Me | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const token = session?.access_token;

  useEffect(() => {
    if (!token) return;
    getMe(token)
      .then((data) => {
        if (data.profile) router.replace("/profile");
        else setMe(data);
      })
      .catch((e) => setLoadError(errorMessage(e)));
  }, [token, router]);

  if (sessionError || loadError) {
    return (
      <Shell title="Set up your profile">
        <div className={errorClass}>{sessionError ?? loadError}</div>
      </Shell>
    );
  }
  if (loading || !me || !token) {
    return (
      <Shell title="Set up your profile">
        <p className="text-sm text-white/60">Loading...</p>
      </Shell>
    );
  }

  return (
    <Shell title="Set up your profile">
      <p className="mb-4 text-sm text-white/60">
        No photos or scans needed. We only ask for the basics.
      </p>
      <ProfileForm
        needsConsent={!me.data_processing_consent}
        submitLabel="Save and continue"
        onSubmit={async (value, consentGiven) => {
          if (!me.data_processing_consent && consentGiven) await recordConsent(token, true);
          await saveProfile(token, value);
          router.push("/profile");
        }}
      />
    </Shell>
  );
}