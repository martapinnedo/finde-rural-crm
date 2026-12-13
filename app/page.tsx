import Link from "next/link";
import { db, pct } from "@/lib/supabase";

export const dynamic = "force-dynamic";

export default async function Home() {
  const { data: q } = await db().from("data_quality").select("*").single();

  return (
    <div className="space-y-10">
      <section className="overflow-hidden rounded-2xl bg-gradient-to-br from-emerald-800 to-emerald-950 px-8 py-10 text-white shadow-sm">
        <p className="text-sm font-medium uppercase tracking-widest text-emerald-200">Weekend getaways · rural cottages</p>
        <h1 className="mt-2 text-4xl font-semibold tracking-tight">Finde Rural</h1>
        <p className="mt-4 max-w-3xl leading-relaxed text-emerald-50/90">
          Finde Rural is a small agency that books weekend getaways to rural cottages in the mountains around central
          Spain. Its customers come back several times a year, but they arrive through three channels that do not talk
          to each other: web bookings, bookings by phone or WhatsApp, and a &quot;tell me about new cottages&quot;
          newsletter. The same person can appear three times with different details, so the agency does not know how
          many customers it really has, who its loyal ones are, or who it is legally allowed to email. Without a single
          source of truth it cannot tell the people who always go to the mountains that a new cottage has opened there,
          or win back someone who took one trip and never returned.
        </p>
      </section>

      {q && (
        <section className="grid gap-4 sm:grid-cols-3">
          <Stat value={q.total_filas_fuente} label="rows across the three sources" />
          <Stat value={q.total_contactos} label="real people behind them" accent />
          <Stat value={q.con_consentimiento} label={`can legally be emailed (${pct(q.con_consentimiento, q.total_contactos)})`} />
        </section>
      )}

      <section className="grid gap-4 sm:grid-cols-2">
        {[
          ["/contactos", "Contacts", "Every person with their own CRM ID, lifecycle stage and consent."],
          ["/identidad", "Identity rule", "How we decide two rows are the same person, with counts per pass."],
          ["/segmentos", "Segments", "Audiences as live rules, with an instant count and a minimal export."],
          ["/calidad", "Data quality", "Six numbers that say what this customer base is really worth."],
        ].map(([href, t, d]) => (
          <Link key={href} href={href} className="group rounded-xl border border-stone-200 bg-white p-5 shadow-sm transition hover:border-emerald-600 hover:shadow">
            <div className="font-semibold text-stone-900 group-hover:text-emerald-800">{t} →</div>
            <div className="mt-1 text-sm text-stone-600">{d}</div>
          </Link>
        ))}
      </section>
    </div>
  );
}

function Stat({ value, label, accent }: { value: number; label: string; accent?: boolean }) {
  return (
    <div className={`rounded-xl border p-5 shadow-sm ${accent ? "border-emerald-600 bg-emerald-50" : "border-stone-200 bg-white"}`}>
      <div className={`text-4xl font-semibold tabular-nums ${accent ? "text-emerald-800" : "text-stone-900"}`}>{value}</div>
      <div className="mt-1 text-sm text-stone-600">{label}</div>
    </div>
  );
}
