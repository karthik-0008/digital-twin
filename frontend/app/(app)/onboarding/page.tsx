"use client";

import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import MeasurementsForm from "@/components/auth/MeasurementsForm";
import PreferencesForm from "@/components/auth/PreferencesForm";
import ProfileForm from "@/components/auth/ProfileForm";
import Shell from "@/components/auth/Shell";
import { errorClass } from "@/components/auth/styles";
import {
  type Me,
  getMe,
  recordConsent,
  saveMeasurements,
  savePreferences,
  saveProfile,
} from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import { useRequireSession } from "@/lib/auth/useSession";

type Step = "profile" | "measurements" | "preferences";

export default function OnboardingPage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const [me, setMe] = useState<Me | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [step, setStep] = useState<Step>("profile");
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

  if (step === "measurements") {
    return (
      <Shell title="Step 2 of 3: Measurements">
        <p className="mb-4 text-sm text-white/60">
          Typed in by you, never scanned. You can skip this and add it later.
        </p>
        <MeasurementsForm
          submitLabel="Save and continue"
          onSkip={() => setStep("preferences")}
          onSubmit={async (value) => {
            await saveMeasurements(token, value);
            setStep("preferences");
          }}
        />
      </Shell>
    );
  }

  if (step === "preferences") {
    return (
      <Shell title="Step 3 of 3: Style preferences">
        <p className="mb-4 text-sm text-white/60">Optional. These help us suggest things you will like.</p>
        <PreferencesForm
          submitLabel="Finish"
          onSkip={() => router.push("/profile")}
          onSubmit={async (value) => {
            await savePreferences(token, value);
            router.push("/profile");
          }}
        />
      </Shell>
    );
  }

  return (
    <Shell title="Step 1 of 3: About you">
      <p className="mb-4 text-sm text-white/60">No photos or scans needed. We only ask for the basics.</p>
      <ProfileForm
        needsConsent={!me.data_processing_consent}
        submitLabel="Save and continue"
        onSubmit={async (value, consentGiven) => {
          if (!me.data_processing_consent && consentGiven) await recordConsent(token, true);
          await saveProfile(token, value);
          setStep("measurements");
        }}
      />
    </Shell>
  );
}