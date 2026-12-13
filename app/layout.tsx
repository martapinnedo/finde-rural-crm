import type { Metadata } from "next";
import Link from "next/link";
import { Inter, Fraunces } from "next/font/google";
import Nav from "./Nav";
import "./globals.css";

const inter = Inter({ subsets: ["latin"], variable: "--font-inter" });
const fraunces = Fraunces({ subsets: ["latin"], variable: "--font-fraunces" });

export const metadata: Metadata = {
  title: "Finde Rural · CRM",
  description: "CRM for Finde Rural, weekend getaways to rural cottages. All data is fictional.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${inter.variable} ${fraunces.variable}`}>
      <body className="min-h-screen font-sans text-stone-900 antialiased">
        <header className="sticky top-0 z-10 border-b border-stone-200/80 bg-[#f7f5f0]/85 backdrop-blur">
          <div className="mx-auto flex max-w-6xl flex-wrap items-center justify-between gap-x-8 gap-y-3 px-5 py-4">
            <Link href="/" className="flex items-center gap-2.5">
              <svg viewBox="0 0 32 32" className="h-8 w-8" aria-hidden>
                <rect width="32" height="32" rx="9" className="fill-emerald-800" />
                <path d="M5 24 L13 12 L17 18 L20 14 L27 24 Z" fill="#f7f5f0" />
                <circle cx="22" cy="9" r="2" fill="#e8c27a" />
              </svg>
              <span className="font-display text-xl font-medium tracking-tight">Finde Rural</span>
              <span className="rounded-full border border-stone-300 px-2 py-0.5 text-[10px] font-semibold uppercase tracking-[0.15em] text-stone-500">CRM</span>
            </Link>
            <Nav />
          </div>
        </header>
        <main className="mx-auto max-w-6xl px-5 py-10">{children}</main>
        <footer className="mx-auto flex max-w-6xl flex-wrap justify-between gap-2 border-t border-stone-200 px-5 py-8 text-xs text-stone-500">
          <span>Finde Rural CRM · individual course project</span>
          <span>All names, emails and phone numbers are fictional.</span>
        </footer>
      </body>
    </html>
  );
}
