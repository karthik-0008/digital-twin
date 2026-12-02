"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { type ReactNode, useCallback, useEffect, useState } from "react";
import MeasurementsForm from "@/components/auth/MeasurementsForm";
import PreferencesForm from "@/components/auth/PreferencesForm";
import ProfileForm from "@/components/auth/ProfileForm";
import Shell from "@/components/auth/Shell";
import { errorClass, secondaryButtonClass } from "@/components/auth/styles";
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
import { GENDER_OPTIONS } from "@/lib/auth/validation";
import { BMI_NOTE } from "@/lib/health/measurements";
import { CATEGORY_OPTIONS, STYLE_OPTIONS, labelFor } from "@/lib/preferences/options";

type Section = "basics" | "measurements" | "preferences";

function Row({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className="flex justify-between gap-4">
      <dt className="text-white/60">{label}</dt>
      <dd className="text-right">{children}</dd>
    </div>
  );
}

export default function ProfilePage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const [me, setMe] = useState<Me | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [editing, setEditing] = useState<Section | null>(null);
  const token = session?.access_token;

  const load = useCallback(async () => {
    if (!token) return;
    try {
      const data = await getMe(token);
      if (!data.profile) {
        router.replace("/onboarding");
        return;
      }
      setMe(data);
    } catch (e) {
      setLoadError(errorMessage(e));
    }
  }, [token, router]);

  useEffect(() => {
    void load();
  }, [load]);

  if (sessionError || loadError) {
    return (
      <Shell title="Your profile">
        <div className={errorClass}>{sessionError ?? loadError}</div>
      </Shell>
    );
  }
  if (loading || !me || !me.profile || !token) {
    return (
      <Shell title="Your profile">
        <p className="text-sm text-white/60">Loading...</p>
      </Shell>
    );
  }

  const profile = me.profile;
  const m = me.measurements;
  const prefs = me.preferences;
  const genderLabel = GENDER_OPTIONS.find((o) => o.value === profile.gender)?.label ?? "Not specified";
  const done = async () => {
    setEditing(null);
    await load();
  };

  if (editing === "basics") {
    return (
      <Shell title="Edit profile">
        <ProfileForm
          initial={profile}
          needsConsent={!me.data_processing_consent}
          submitLabel="Save changes"
          onCancel={() => setEditing(null)}
          onSubmit={async (value, consentGiven) => {
            if (!me.data_processing_consent && consentGiven) await recordConsent(token, true);
            await saveProfile(token, value);
            await done();
          }}
        />
      </Shell>
    );
  }

  if (editing === "measurements") {
    return (
      <Shell title="Edit measurements">
        <MeasurementsForm
          initial={m}
          submitLabel="Save changes"
          onCancel={() => setEditing(null)}
          onSubmit={async (value) => {
            await saveMeasurements(token, value);
            await done();
          }}
        />
      </Shell>
    );
  }

  if (editing === "preferences") {
    return (
      <Shell title="Edit style preferences">
        <PreferencesForm
          initial={prefs}
          submitLabel="Save changes"
          onCancel={() => setEditing(null)}
          onSubmit={async (value) => {
            await savePreferences(token, value);
            await done();
          }}
        />
      </Shell>
    );
  }

  const hasMeasurements = m.height_cm !== null && m.weight_kg !== null;
  const budget =
    prefs && (prefs.budget_min !== null || prefs.budget_max !== null)
      ? `${prefs.currency} ${prefs.budget_min ?? 0} - ${prefs.budget_max ?? "any"}`
      : "Not set";

  return (
    <Shell title="Your profile">
      <section>
        <dl className="space-y-3 text-sm">
          <Row label="Name">{profile.name}</Row>
          <Row label="Email">{me.email ?? "-"}</Row>
          <Row label="Age">{profile.age}</Row>
          <Row label="Gender">{genderLabel}</Row>
          <Row label="Country">{profile.country}</Row>
        </dl>
        <button className={`${secondaryButtonClass} mt-4`} onClick={() => setEditing("basics")}>Edit profile</button>
      </section>

      <section className="mt-6 border-t border-white/10 pt-6">
        <h2 className="mb-3 text-sm font-semibold">Measurements</h2>
        {hasMeasurements ? (
          <>
            <dl className="space-y-3 text-sm">
              <Row label="Height">{m.height_cm} cm</Row>
              <Row label="Weight">{m.weight_kg} kg</Row>
              <Row label="BMI">{m.bmi?.toFixed(1) ?? "-"}</Row>
            </dl>
            <p className="mt-2 text-xs text-white/50">{BMI_NOTE}</p>
          </>
        ) : (
          <p className="text-sm text-white/60">Not added yet.</p>
        )}
        <button className={`${secondaryButtonClass} mt-4`} onClick={() => setEditing("measurements")}>
          {hasMeasurements ? "Edit measurements" : "Add measurements"}
        </button>
      </section>

      <section className="mt-6 border-t border-white/10 pt-6">
        <h2 className="mb-3 text-sm font-semibold">Style preferences</h2>
        {prefs ? (
          <dl className="space-y-3 text-sm">
            <Row label="Styles">
              {prefs.clothing_styles.length ? prefs.clothing_styles.map((v) => labelFor(STYLE_OPTIONS, v)).join(", ") : "Not set"}
            </Row>
            <Row label="Shops for">
              {prefs.categories.length ? prefs.categories.map((v) => labelFor(CATEGORY_OPTIONS, v)).join(", ") : "Not set"}
            </Row>
            <Row label="Budget">{budget}</Row>
          </dl>
        ) : (
          <p className="text-sm text-white/60">Not added yet.</p>
        )}
        <button className={`${secondaryButtonClass} mt-4`} onClick={() => setEditing("preferences")}>
          {prefs ? "Edit preferences" : "Add preferences"}
        </button>
      </section>

      <div className="mt-8 space-y-3">
        <Link href="/dashboard" className={`${secondaryButtonClass} block text-center`}>My digital twin</Link>
        <Link href="/fashion" className={`${secondaryButtonClass} block text-center`}>Fashion ideas</Link>
        <Link href="/studio" className={`${secondaryButtonClass} block text-center`}>Open the studio</Link>
        <Link href="/settings" className={`${secondaryButtonClass} block text-center`}>Settings</Link>
      </div>
    </Shell>
  );
}