import AvatarCanvas from "@/components/avatar/AvatarCanvas";
import ControlPanel from "@/components/avatar/ControlPanel";
import ProfilePrefill from "@/components/avatar/ProfilePrefill";

export default function StudioPage() {
  return (
    <main className="flex h-screen w-screen">
      <ProfilePrefill />
      <ControlPanel />
      <div className="flex-1">
        <AvatarCanvas />
      </div>
    </main>
  );
}