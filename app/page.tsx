import Link from "next/link";
import { db, pct } from "@/lib/supabase";

export const dynamic = "force-dynamic";

export default async function Home() {
  const { data: q } = await db().from("data_quality").select("*").single();

  return (
    <div className="space-y-12">
      <section className="relative overflow-hidden rounded-3xl bg-emerald-900 px-8 pb-28 pt-12 text-white sm:px-12">
        <svg viewBox="0 0 1200 200" preserveAspectRatio="none" className="absolute inset-x-0 bottom-0 h-40 w-full" aria-hidden>
          <path d="M0 200 L0 120 L140 40 L260 110 L380 30 L520 120 L640 60 L780 130 L900 50 L1040 120 L1200 70 L1200 200 Z" fill="#284535" />
          <path d="M0 200 L0 160 L180 90 L320 150 L470 85 L620 160 L760 110 L930 165 L1080 100 L1200 140 L1200 200 Z" fill="#324f3f" opacity="0.9" />
        </svg>
        <div className="absolute right-16 top-10 h-16 w-16 rounded-full bg-[#e8c27a]/80 blur-[1px]" aria-hidden />
        <div className="relative">
          <p className="text-xs font-semibold uppercase tracking-[0.22em] text-emerald-200">Weekend getaways · rural cottages</p>
          <h1 className="mt-3 max-w-2xl text-5xl leading-tight">One customer, one record — wherever they booked.</h1>
          <p className="mt-6 max-w-3xl leading-relaxed text-emerald-50/85">
            Finde Rural is a small agency that books weekend getaways to rural cottages in the mountains around central
            Spain. Its customers come back several times a year, but they arrive through three channels that do not talk
            to each other: web bookings, bookings by phone or WhatsApp, and a &quot;tell me about new cottages&quot;
            newsletter. The same person can appear three times with different details, so the agency does not know how
            many customers it really has, who its loyal ones are, or who it is legally allowed to email. Without a single
            source of truth it cannot tell the people who always go to the mountains that a new cottage has opened there,
            or win back someone who took one trip and never returned.
          </p>
        </div>
      </section>

      {q && (
        <section className="grid gap-4 sm:grid-cols-3">
          <Stat value={q.total_filas_fuente} label="rows arrived from three systems" />
          <Stat value={q.total_contactos} label="real people behind them" accent />
          <Stat value={q.con_consentimiento} label={`we may legally email · ${pct(q.con_consentimiento, q.total_contactos)}`} />
        </section>
      )}

      <section>
        <h2 className="display mb-5 text-2xl">Inside the CRM</h2>
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {[
            ["/contactos", "Contacts", "Every person with their own CRM ID, lifecycle stage and consent."],
            ["/identidad", "Identity rule", "How we decide that two rows are the same person, with counts per pass."],
            ["/modelo", "Data model", "The tables, their keys and how they connect, on one page."],
            ["/segmentos", "Segments", "Audiences as live rules, with an instant count and a minimal export."],
            ["/calidad", "Data quality", "Six numbers that say what this customer base is really worth."],
            ["/contactos/32", "Example: Mario, #32", "One person, three sources, resolved into a single record."],
          ].map(([href, t, d]) => (
            <Link key={href} href={href} className="group rounded-2xl border border-stone-200/80 bg-white p-6 transition hover:-translate-y-0.5 hover:border-emerald-600/40 hover:shadow-md">
              <div className="flex items-center justify-between">
                <span className="font-display text-lg font-medium text-stone-900">{t}</span>
                <span className="text-stone-400 transition group-hover:translate-x-1 group-hover:text-emerald-700">→</span>
              </div>
              <div className="mt-2 text-sm leading-relaxed text-stone-600">{d}</div>
            </Link>
          ))}
        </div>
      </section>
    </div>
  );
}

function Stat({ value, label, accent }: { value: number; label: string; accent?: boolean }) {
  return (
    <div className={`rounded-2xl border p-6 ${accent ? "border-emerald-700/20 bg-emerald-50" : "border-stone-200/80 bg-white"}`}>
      <div className={`font-display text-5xl font-medium tabular-nums ${accent ? "text-emerald-800" : "text-stone-900"}`}>{value}</div>
      <div className="mt-2 text-sm text-stone-600">{label}</div>
    </div>
  );
}
