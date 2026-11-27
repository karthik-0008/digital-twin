import "./globals.css";
import type { ReactNode } from "react";

export const metadata = {
  title: "Digital Twin Studio",
  description: "Personal digital twin and lifestyle styling platform",
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}