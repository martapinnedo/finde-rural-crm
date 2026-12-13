import { db, pct } from "@/lib/supabase";

export const dynamic = "force-dynamic";

export default async function Calidad() {
  const { data: q, error } = await db().from("data_quality").select("*").single();
  if (error || !q) throw new Error(error?.message ?? "sin datos");
  const T = q.total_contactos;
  const dupRows = q.total_filas_fuente - T;

  const items = [
    ["Contactos con email válido", q.con_email_valido, T, "de los contactos",
      "Es el techo de cualquier audiencia por email."],
    ["Contactos con consentimiento", q.con_consentimiento, T, "de los contactos",
      "Es el techo legal real: a nadie más se le puede escribir."],
    ["Duplicados encontrados y unidos", dupRows, q.total_filas_fuente, "de las filas de origen",
      `Filas que eran una persona ya conocida (incluye ${q.contactos_fusionados_pasada3} fusiones por móvil y ${q.filas_duplicadas_exactas} filas duplicadas exactas). Es lo que el CRM aporta el primer día.`],
    ["Filas de origen sin resolver", q.filas_sin_resolver + q.en_revision, q.total_filas_fuente, "de las filas de origen",
      `${q.filas_sin_resolver} filas no coincidían con nadie y ${q.en_revision} esperan revisión manual.`],
    ["Sin ninguna interacción en 24 meses", q.sin_interaccion_24m, T, "de los contactos",
      "La base dormida: gente que pagamos por guardar y que quizá ya no se acuerda de nosotros."],
    ["Contactos sin ningún canal", q.sin_ningun_canal, T, "de los contactos",
      "Ni email ni móvil válido: no se les puede contactar de ninguna forma."],
  ] as const;

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-semibold">Calidad de datos</h1>
        <p className="text-sm text-stone-600">Calculado en vivo desde la base de datos (vista <code>data_quality</code> en <code>supabase/03_identity.sql</code>).</p>
      </div>
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {items.map(([t, n, d, of, why]) => (
          <div key={t} className="rounded-lg border border-stone-200 bg-white p-5">
            <div className="text-sm text-stone-600">{t}</div>
            <div className="mt-1 text-3xl font-semibold">{n}</div>
            <div className="text-sm text-stone-700">{pct(n, d)} {of} ({n} / {d})</div>
            <p className="mt-2 text-xs text-stone-500">{why}</p>
          </div>
        ))}
      </div>
    </div>
  );
}
