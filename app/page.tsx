import Link from "next/link";
import { db } from "@/lib/supabase";

export const dynamic = "force-dynamic";

export default async function Home() {
  const supabase = db();
  const [{ data: q }, { data: runs }] = await Promise.all([
    supabase.from("data_quality").select("*").single(),
    supabase.from("resolution_run").select("counts, ran_at").order("run_id").limit(1),
  ]);
  const first = runs?.[0]?.counts as Record<string, number> | undefined;

  return (
    <div className="space-y-8">
      <section className="space-y-3">
        <h1 className="text-3xl font-semibold">Finde Rural</h1>
        <p className="max-w-3xl text-stone-700">
          Finde Rural es una pequeña agencia que organiza escapadas de fin de semana a casas rurales y a la
          sierra. Sus clientes repiten varias veces al año, pero llegan por tres caminos que no se hablan entre
          sí: reservas en la web, reservas por WhatsApp o teléfono y la newsletter de &quot;avísame de nuevas
          casas&quot;. Hoy la misma persona puede aparecer tres veces con datos distintos, así que la agencia no
          sabe cuántos clientes tiene de verdad, quiénes son los fieles ni a quién puede escribir legalmente. Sin
          una única fuente de verdad no puede avisar a quien siempre va a la sierra cuando sale una casa nueva
          allí, ni recuperar a quien hizo una escapada y no volvió.
        </p>
      </section>

      {q && first && (
        <section className="rounded-lg border border-stone-200 bg-white p-5">
          <h2 className="mb-2 font-semibold">Lo que el CRM encontró el primer día</h2>
          <p className="text-stone-700">
            Las tres fuentes traían <b>{q.total_filas_fuente}</b> filas. Detrás hay <b>{q.total_contactos}</b>{" "}
            personas distintas. De ellas solo <b>{q.con_consentimiento}</b> nos han dado permiso para escribirles
            por email.
          </p>
        </section>
      )}

      <section className="grid gap-4 sm:grid-cols-2">
        {[
          ["/contactos", "Contactos", "Cada persona con su ID propio, su ciclo de vida y su consentimiento."],
          ["/identidad", "Regla de identidad", "Cómo decidimos que dos filas son la misma persona, con los recuentos."],
          ["/segmentos", "Segmentos", "Audiencias como reglas vivas, con recuento al momento y exportación."],
          ["/calidad", "Calidad de datos", "Seis números que dicen cuánto vale de verdad esta base."],
        ].map(([href, t, d]) => (
          <Link key={href} href={href} className="rounded-lg border border-stone-200 bg-white p-5 hover:border-emerald-600">
            <div className="font-semibold text-emerald-800">{t} →</div>
            <div className="text-sm text-stone-600">{d}</div>
          </Link>
        ))}
      </section>
    </div>
  );
}
