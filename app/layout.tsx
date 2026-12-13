import type { Metadata } from "next";
import Link from "next/link";
import "./globals.css";

export const metadata: Metadata = {
  title: "Finde Rural · CRM",
  description: "CRM de Finde Rural, escapadas de fin de semana a casas rurales. Datos inventados.",
};

const nav = [
  ["/", "Inicio"],
  ["/contactos", "Contactos"],
  ["/identidad", "Regla de identidad"],
  ["/segmentos", "Segmentos"],
  ["/calidad", "Calidad de datos"],
];

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="es">
      <body className="min-h-screen bg-stone-50 text-stone-900 antialiased">
        <header className="border-b border-stone-200 bg-white">
          <div className="mx-auto flex max-w-6xl flex-wrap items-center gap-x-6 gap-y-2 px-4 py-3">
            <Link href="/" className="font-semibold text-emerald-800">
              🌲 Finde Rural · CRM
            </Link>
            <nav className="flex flex-wrap gap-4 text-sm">
              {nav.map(([href, label]) => (
                <Link key={href} href={href} className="text-stone-600 hover:text-emerald-800">
                  {label}
                </Link>
              ))}
            </nav>
          </div>
        </header>
        <main className="mx-auto max-w-6xl px-4 py-8">{children}</main>
        <footer className="mx-auto max-w-6xl px-4 pb-8 text-xs text-stone-500">
          Proyecto individual de clase. Todos los datos son inventados.
        </footer>
      </body>
    </html>
  );
}
