import type { Metadata } from "next";
import localFont from "next/font/local";

import "./globals.css";

import { Footer } from "@/components/layout/footer";
import { Header } from "@/components/layout/header";

// Fonts are self-hosted from ./fonts (the same Latin-subset variable woff2 files
// Google Fonts serves, plus their OFL licences) instead of `next/font/google`,
// which downloads them from Google during every `next build` — and a failed
// download failed the whole build/deploy (#92). Builds now need no network for fonts.

// Display serif — headings, hero, prices. `variable` exposes it as a CSS
// custom property that globals.css reads via `--font-display`.
const fraunces = localFont({
  src: "./fonts/fraunces-latin.woff2",
  variable: "--font-fraunces",
  weight: "100 900", // variable font: one file covers every weight
  style: "normal",
  display: "swap",
  // Metric-matched fallback while the font loads; serif, like next/font/google picked.
  adjustFontFallback: "Times New Roman",
});

// Body / UI sans.
const karla = localFont({
  src: "./fonts/karla-latin.woff2",
  variable: "--font-karla",
  weight: "400 700", // variable font; we use 400–700
  style: "normal",
  display: "swap",
});

export const metadata: Metadata = {
  // `default` is used when a page sets no title; `template` wraps any page that
  // does (e.g. a page's `title: "Shop"` renders as "Shop · Nanalu Boutique").
  title: {
    default: "Nanalu Boutique",
    template: "%s · Nanalu Boutique",
  },
  description: "Handmade sewn & knit goods — ready-made and made-to-order by two sisters.",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en" className={`${fraunces.variable} ${karla.variable} h-full`}>
      <body className="flex min-h-full flex-col">
        <Header />
        <main className="flex-1">{children}</main>
        <Footer />
      </body>
    </html>
  );
}
