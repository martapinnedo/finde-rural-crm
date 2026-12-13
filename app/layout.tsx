import type { Metadata } from "next";
import Link from "next/link";
import "./globals.css";

export const metadata: Metadata = {
  title: "Finde Rural · CRM",
  description: "CRM for Finde Rural, weekend getaways to rural cottages. All data is fictional.",
};

const nav = [
  ["/contactos", "Contacts"],
  ["/identidad", "Identity rule"],
  ["/segmentos", "Segments"],
  ["/calidad", "Data quality"],
];

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body className="min-h-screen bg-stone-50 text-stone-900 antialiased">
        <header className="sticky top-0 z-10 border-b border-stone-200 bg-white/90 backdrop-blur">
          <div className="mx-auto flex max-w-6xl flex-wrap items-center gap-x-8 gap-y-2 px-4 py-3">
            <Link href="/" className="flex items-center gap-2 font-semibold text-stone-900">
              <span className="grid h-8 w-8 place-items-center rounded-lg bg-emerald-700 text-white">⛰</span>
              Finde Rural <span className="font-normal text-stone-400">CRM</span>
            </Link>
            <nav className="flex flex-wrap gap-1 text-sm">
              {nav.map(([href, label]) => (
                <Link key={href} href={href} className="rounded-md px-3 py-1.5 text-stone-600 hover:bg-stone-100 hover:text-stone-900">
                  {label}
                </Link>
              ))}
            </nav>
          </div>
        </header>
        <main className="mx-auto max-w-6xl px-4 py-8">{children}</main>
        <footer className="mx-auto max-w-6xl border-t border-stone-200 px-4 py-6 text-xs text-stone-500">
          Individual course project · All names, emails and phone numbers are fictional.
        </footer>
      </body>
    </html>
  );
}
