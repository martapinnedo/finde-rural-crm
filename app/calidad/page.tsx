import { db, pct } from "@/lib/supabase";
import { PageHeader } from "@/app/components";

export const dynamic = "force-dynamic";

export default async function DataQuality() {
  const { data: q, error } = await db().from("data_quality").select("*").single();
  if (error || !q) throw new Error(error?.message ?? "no data");
  const T = q.total_contactos;
  const dupRows = q.total_filas_fuente - T;

  const items = [
    ["Contacts with a usable email", q.con_email_valido, T, "of contacts", "Caps every email audience we will ever build."],
    ["Contacts with consent", q.con_consentimiento, T, "of contacts", "Caps it again, and legally this one is the real ceiling."],
    ["Duplicates found and merged", dupRows, q.total_filas_fuente, "of source rows",
      `Rows that turned out to be someone we already knew (includes ${q.contactos_fusionados_pasada3} mobile merges and ${q.filas_duplicadas_exactas} exact duplicate rows). What the CRM bought us on day one.`],
    ["Source rows left unresolved", q.filas_sin_resolver + q.en_revision, q.total_filas_fuente, "of source rows",
      `${q.filas_sin_resolver} rows matched nobody and ${q.en_revision} are waiting for manual review.`],
    ["No interaction in 24 months", q.sin_interaccion_24m, T, "of contacts", "Our stale base: people we pay to store who may have forgotten us."],
    ["Reachable on no channel", q.sin_ningun_canal, T, "of contacts", "No usable email or mobile: they cannot be contacted at all."],
  ] as const;

  return (
    <div>
      <PageHeader eyebrow="Evidence" title="Data quality">
        Six numbers computed live from the database (view <code className="rounded bg-stone-100 px-1">data_quality</code> in{" "}
        <code className="rounded bg-stone-100 px-1">supabase/03_identity.sql</code>). Each one comes with its denominator.
      </PageHeader>
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {items.map(([t, n, d, of, why]) => (
          <div key={t} className="rounded-2xl border border-stone-200/80 bg-white p-5">
            <div className="text-sm font-medium text-stone-600">{t}</div>
            <div className="mt-2 flex items-baseline gap-2">
              <span className="font-display text-5xl font-medium tabular-nums">{n}</span>
              <span className="text-lg font-medium text-emerald-700">{pct(n, d)}</span>
            </div>
            <div className="mt-3 h-1.5 overflow-hidden rounded-full bg-stone-100">
              <div className="h-full rounded-full bg-emerald-600" style={{ width: `${d ? (n / d) * 100 : 0}%` }} />
            </div>
            <div className="mt-1 text-xs text-stone-500 tabular-nums">{n} / {d} {of}</div>
            <p className="mt-3 text-sm text-stone-600">{why}</p>
          </div>
        ))}
      </div>
    </div>
  );
}
