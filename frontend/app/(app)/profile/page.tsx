"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useCallback, useEffect, useState } from "react";
import ProfileForm from "@/components/auth/ProfileForm";
import Shell from "@/components/auth/Shell";
import { errorClass, secondaryButtonClass } from "@/components/auth/styles";
import { type Me, getMe, recordConsent, saveProfile } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import { useRequireSession } from "@/lib/auth/useSession";
import { GENDER_OPTIONS } from "@/lib/auth/validation";

export default function ProfilePage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const [me, setMe] = useState<Me | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [editing, setEditing] = useState(false);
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
  const genderLabel =
    GENDER_OPTIONS.find((o) => o.value === profile.gender)?.label ?? "Not specified";

  if (editing) {
    return (
      <Shell title="Edit profile">
        <ProfileForm
          initial={profile}
          needsConsent={!me.data_processing_consent}
          submitLabel="Save changes"
          onCancel={() => setEditing(false)}
          onSubmit={async (value, consentGiven) => {
            if (!me.data_processing_consent && consentGiven) await recordConsent(token, true);
            await saveProfile(token, value);
            setEditing(false);
            await load();
          }}
        />
      </Shell>
    );
  }

  return (
    <Shell title="Your profile">
      <dl className="space-y-3 text-sm">
        <div className="flex justify-between"><dt className="text-white/60">Name</dt><dd>{profile.name}</dd></div>
        <div className="flex justify-between"><dt className="text-white/60">Email</dt><dd>{me.email ?? "-"}</dd></div>
        <div className="flex justify-between"><dt className="text-white/60">Age</dt><dd>{profile.age}</dd></div>
        <div className="flex justify-between"><dt className="text-white/60">Gender</dt><dd>{genderLabel}</dd></div>
        <div className="flex justify-between"><dt className="text-white/60">Country</dt><dd>{profile.country}</dd></div>
      </dl>
      <div className="mt-6 space-y-3">
        <button className={secondaryButtonClass} onClick={() => setEditing(true)}>Edit profile</button>
        <Link href="/studio" className={`${secondaryButtonClass} block text-center`}>Open the studio</Link>
        <Link href="/settings" className={`${secondaryButtonClass} block text-center`}>Settings</Link>
      </div>
    </Shell>
  );
}