"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";

const nav = [
  ["/contactos", "Contacts"],
  ["/identidad", "Identity rule"],
  ["/modelo", "Data model"],
  ["/segmentos", "Segments"],
  ["/calidad", "Data quality"],
];

export default function Nav() {
  const path = usePathname();
  return (
    <nav className="flex flex-wrap gap-1 text-sm">
      {nav.map(([href, label]) => {
        const active = path.startsWith(href);
        return (
          <Link key={href} href={href}
            className={`rounded-full px-3.5 py-1.5 transition ${active ? "bg-emerald-800 text-white" : "text-stone-600 hover:bg-stone-200/60 hover:text-stone-900"}`}>
            {label}
          </Link>
        );
      })}
    </nav>
  );
}
