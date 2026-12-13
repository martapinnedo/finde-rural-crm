import Link from "next/link";
import { db, pct, stageLabel } from "@/lib/supabase";

export const dynamic = "force-dynamic";

const sources = [
  { icon: "🌐", name: "Web bookings", id: "W-10428", who: "Mario.moreno20@example.org", note: "email in mixed case" },
  { icon: "📞", name: "Phone & WhatsApp", id: "T-5052", who: "MARIO MORENO SÁNCHEZ · 645 31 45 30", note: "no email at all" },
  { icon: "✉️", name: "Newsletter", id: "N-0062", who: "MARIO.MORENO20@EXAMPLE.ORG", note: "email only, then unsubscribed" },
];

export default async function Home() {
  const supabase = db();
  // Every number on this page is read live from the database, nothing is typed in.
  const [{ data: q }, { data: mario }, web, tel, news] = await Promise.all([
    supabase.from("data_quality").select("*").single(),
    supabase.from("contact_profile").select("*").eq("contact_id", 32).maybeSingle(),
    supabase.from("source_web").select("*", { count: "exact", head: true }),
    supabase.from("source_telefono").select("*", { count: "exact", head: true }),
    supabase.from("source_newsletter").select("*", { count: "exact", head: true }),
  ]);
  const rowCounts = [web.count, tel.count, news.count];

  return (
    <div className="space-y-20">
      {/* HERO */}
      <section className="grid items-center gap-10 lg:grid-cols-[1.05fr_1fr]">
        <div>
          <p className="text-xs font-semibold uppercase tracking-[0.22em] text-emerald-700">Finde Rural · Customer data platform</p>
          <h1 className="mt-4 text-5xl leading-[1.05] text-stone-900 sm:text-6xl">
            One guest. <span className="italic text-emerald-800">One record.</span> Wherever they booked.
          </h1>
          <p className="mt-6 max-w-xl text-lg leading-relaxed text-stone-600">
            A small CRM for an agency that books weekend getaways to rural cottages. It unifies three disconnected
            channels under a single identifier, keeps consent at the core, and turns the base into audiences the
            business can act on.
          </p>
          <div className="mt-8 flex flex-wrap gap-3">
            <Link href="/contactos/32" className="rounded-full bg-emerald-800 px-5 py-2.5 text-sm font-medium text-white shadow-sm transition hover:bg-emerald-900">See one guest resolved →</Link>
            <Link href="/identidad" className="rounded-full border border-stone-300 bg-white px-5 py-2.5 text-sm font-medium text-stone-800 transition hover:border-stone-400">How identity works</Link>
          </div>
        </div>
        <figure className="relative">
          <div className="absolute -inset-3 -z-10 rounded-[2rem] bg-gradient-to-br from-amber-200/40 via-rose-200/30 to-emerald-200/40 blur-2xl" />
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src="/hero.svg" alt="Sunset over the sierra with a stone cottage and pine trees" className="aspect-[4/3] w-full rounded-[1.75rem] object-cover shadow-xl ring-1 ring-black/5" />
          {q && (
            <div className="absolute -bottom-6 left-6 rounded-2xl bg-white/95 px-5 py-3 shadow-lg ring-1 ring-black/5 backdrop-blur">
              <div className="font-display text-3xl font-medium tabular-nums text-emerald-800">{q.total_contactos}</div>
              <div className="text-xs text-stone-500">real guests behind {q.total_filas_fuente} rows</div>
            </div>
          )}
          <figcaption className="sr-only">Original illustration</figcaption>
        </figure>
      </section>

      {/* THE PROBLEM */}
      <section>
        <div className="max-w-3xl">
          <p className="text-xs font-semibold uppercase tracking-[0.22em] text-emerald-700">The business problem</p>
          <h2 className="display mt-3 text-3xl leading-tight sm:text-4xl">The same person arrives three times, and nobody knows it.</h2>
          <p className="mt-5 leading-relaxed text-stone-600">
            Finde Rural&apos;s guests come back several times a year, but they arrive through three channels that do not talk to
            each other. Today the agency cannot say how many customers it really has, who its loyal ones are, or who it is
            legally allowed to email. Without a single source of truth it cannot tell the people who always go to the
            mountains that a new cottage has opened there, or win back someone who took one trip and never returned.
          </p>
        </div>

        <div className="mt-10 grid items-stretch gap-4 lg:grid-cols-[1fr_auto_0.9fr]">
          <div className="grid gap-3">
            {sources.map((s, i) => (
              <div key={s.name} className="flex items-start gap-4 rounded-2xl border border-stone-200/80 bg-white p-4">
                <span className="grid h-10 w-10 shrink-0 place-items-center rounded-xl bg-stone-100 text-lg">{s.icon}</span>
                <div className="min-w-0">
                  <div className="flex flex-wrap items-baseline gap-x-2">
                    <span className="font-medium">{s.name}</span>
                    <span className="font-mono text-[11px] text-stone-400">{s.id}</span>
                    <span className="text-xs text-stone-400">· {rowCounts[i] ?? "—"} rows</span>
                  </div>
                  <div className="truncate font-mono text-xs text-stone-600">{s.who}</div>
                  <div className="text-xs text-rose-700/80">{s.note}</div>
                </div>
              </div>
            ))}
          </div>
          <div className="flex items-center justify-center text-3xl text-stone-300 lg:px-2">
            <span className="hidden lg:inline">→</span><span className="lg:hidden">↓</span>
          </div>
          <Link href="/contactos/32" className="group flex flex-col justify-between rounded-2xl bg-emerald-900 p-6 text-white transition hover:bg-emerald-950">
            <div>
              <div className="flex items-center gap-2">
                <span className="rounded-md bg-white/10 px-2 py-1 font-mono text-xs">CRM ID #32</span>
                <span className="rounded-full bg-white/10 px-2 py-0.5 text-xs">{stageLabel[mario?.lifecycle_stage ?? ""] ?? "—"}</span>
              </div>
              <div className="font-display mt-4 text-3xl">{mario?.nombre ?? "—"}</div>
              <div className="mt-1 text-sm text-emerald-100/80">{[mario?.email_norm, mario?.phone_norm, mario?.ciudad].filter(Boolean).join(" · ")}</div>
            </div>
            <dl className="mt-6 grid grid-cols-3 gap-3 border-t border-white/10 pt-4 text-sm">
              <div><dt className="text-emerald-200/70 text-xs">Bookings</dt><dd className="font-display text-2xl">{mario?.num_reservas ?? "—"}</dd></div>
              <div><dt className="text-emerald-200/70 text-xs">Spend</dt><dd className="font-display text-2xl">€{Math.round(Number(mario?.gasto_total ?? 0))}</dd></div>
              <div><dt className="text-emerald-200/70 text-xs">Favourite</dt><dd className="text-sm leading-tight">{mario?.zona_favorita ?? "—"}</dd></div>
            </dl>
            <div className="mt-4 text-xs text-emerald-200/80 group-hover:text-white">Open the full record →</div>
          </Link>
        </div>
      </section>

      {/* NUMBERS */}
      {q && (
        <section className="rounded-3xl border border-stone-200/80 bg-white px-6 py-10 sm:px-10">
          <p className="text-xs font-semibold uppercase tracking-[0.22em] text-emerald-700">What the CRM found on day one</p>
          <div className="mt-6 grid gap-8 sm:grid-cols-4">
            <Big value={q.total_filas_fuente} label="source rows" />
            <Big value={q.total_contactos} label="distinct guests" accent />
            <Big value={q.total_filas_fuente - q.total_contactos} label={`duplicates resolved · ${pct(q.total_filas_fuente - q.total_contactos, q.total_filas_fuente)}`} />
            <Big value={q.con_consentimiento} label={`may be emailed · ${pct(q.con_consentimiento, q.total_contactos)}`} />
          </div>
        </section>
      )}

      {/* NAV */}
      <section>
        <h2 className="display mb-6 text-3xl">Inside the CRM</h2>
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {[
            ["01", "/contactos", "Contacts", "Every guest with their own CRM ID, lifecycle stage, consent and reachability."],
            ["02", "/identidad", "Identity rule", "Five passes, strongest signal first. What it merges, and what it refuses to."],
            ["03", "/modelo", "Data model", "Sources, link table, person and interactions: keys and cardinality on one page."],
            ["04", "/segmentos", "Segments", "Audiences saved as rules, recounted live, with a minimal CSV export."],
            ["05", "/calidad", "Data quality", "Six numbers, each with its denominator, that say what this base is worth."],
            ["06", "https://github.com/martapinnedo/finde-rural-crm", "Source code", "SQL, data generator, ground truth and documentation on GitHub."],
          ].map(([n, href, t, d]) => (
            <Link key={href} href={href} className="group rounded-2xl border border-stone-200/80 bg-white p-6 transition hover:-translate-y-0.5 hover:border-emerald-700/30 hover:shadow-lg">
              <div className="flex items-center justify-between">
                <span className="font-mono text-xs text-stone-400">{n}</span>
                <span className="text-stone-300 transition group-hover:translate-x-1 group-hover:text-emerald-700">→</span>
              </div>
              <div className="font-display mt-3 text-xl font-medium text-stone-900">{t}</div>
              <div className="mt-2 text-sm leading-relaxed text-stone-600">{d}</div>
            </Link>
          ))}
        </div>
      </section>
    </div>
  );
}

function Big({ value, label, accent }: { value: number; label: string; accent?: boolean }) {
  return (
    <div className="border-l border-stone-200 pl-5">
      <div className={`font-display text-5xl font-medium tabular-nums ${accent ? "text-emerald-800" : "text-stone-900"}`}>{value}</div>
      <div className="mt-2 text-sm text-stone-500">{label}</div>
    </div>
  );
}
