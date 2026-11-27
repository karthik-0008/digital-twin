import AvatarCanvas from "@/components/avatar/AvatarCanvas";
import ControlPanel from "@/components/avatar/ControlPanel";

export default function StudioPage() {
  return (
    <main className="flex h-screen w-screen">
      <ControlPanel />
      <div className="flex-1">
        <AvatarCanvas />
      </div>
    </main>
  );
}