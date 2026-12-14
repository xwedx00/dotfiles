import type { Metadata, Viewport } from "next";
import { AgeGate } from "@/components/AgeGate";
import { SwRegister } from "@/components/SwRegister";
import "./globals.css";

export const metadata: Metadata = {
  title: { default: "Hearts", template: "%s · Hearts" },
  description: "Hearted wallhaven wallpapers.",
  applicationName: "Hearts",
  appleWebApp: { capable: true, title: "Hearts", statusBarStyle: "black-translucent" },
  icons: { icon: "/icons/icon-192.png", apple: "/icons/apple-touch-icon.png" },
  robots: { index: false, follow: false },
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#f2f2f7" },
    { media: "(prefers-color-scheme: dark)", color: "#000000" },
  ],
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en">
      <body>
        <AgeGate>
          {children}
        </AgeGate>
        <SwRegister />
      </body>
    </html>
  );
}
