import Link from "next/link";
import { db } from "@/lib/supabase";

export const dynamic = "force-dynamic";

export default async function Identidad() {
  const supabase = db();
  const [{ data: runs }, { data: byPass }, { data: reviews }, { data: q }] = await Promise.all([
    supabase.from("resolution_run").select("counts, ran_at").order("run_id").limit(1),
    supabase.from("contact_source_link").select("match_pass"),
    supabase.from("review_queue").select("review_id, contact_id, candidate_id, reason, status").order("review_id"),
    supabase.from("data_quality").select("*").single(),
  ]);
  const c = (runs?.[0]?.counts ?? {}) as Record<string, number>;
  const rowsPass = (n: number) => byPass?.filter((r) => r.match_pass === n).length ?? 0;

  const passes = [
    ["1", "Email normalizado exacto", "Alta", "Se une automáticamente", `${rowsPass(1)} filas`],
    ["2", "Sin email, móvil normalizado exacto", "Alta", "Se une automáticamente", `${rowsPass(2)} filas`],
    ["3", "Mismo móvil, emails distintos", "Media", "Se fusiona y se marca para revisar", `${q?.contactos_fusionados_pasada3 ?? 0} fusiones`],
    ["4", "Mismo nombre + misma ciudad, nada más en común", "Baja", "NO se fusiona: va a la cola de revisión", `${rowsPass(4)} filas`],
    ["5", "Nada coincide", "—", "Contacto nuevo, y se cuenta", `${rowsPass(5)} filas`],
  ];

  return (
    <div className="space-y-6">
      <h1 className="text-2xl font-semibold">Regla de identidad</h1>
      <section className="max-w-3xl space-y-2 text-stone-700">
        <p>
          Cada persona tiene un <b>ID propio del CRM</b> (#1, #2…), que se crea la primera vez que aparece y no
          cambia nunca. El email y el móvil sirven para <i>encontrar</i> a alguien, pero no son su identificador:
          la gente cambia de email, comparte el de casa, o reserva por teléfono sin dar ninguno.
        </p>
        <p>
          Antes de comparar, se normaliza: email en minúsculas y sin espacios; móvil solo con sus 9 dígitos (sin
          +34 ni guiones); nombre sin tildes ni mayúsculas. Si un valor no se puede leer queda vacío: <b>nunca se
          adivina</b>. Las filas originales no se tocan.
        </p>
        <p>Las pasadas van en orden, de la señal más fuerte a la más débil, y una fila resuelta no se vuelve a mirar:</p>
      </section>

      <div className="overflow-x-auto rounded-lg border border-stone-200 bg-white">
        <table className="w-full text-sm">
          <thead className="bg-stone-100 text-left text-stone-600">
            <tr><th className="px-3 py-2">Pasada</th><th className="px-3 py-2">Regla</th><th className="px-3 py-2">Confianza</th><th className="px-3 py-2">Qué hace</th><th className="px-3 py-2 text-right">Resultado</th></tr>
          </thead>
          <tbody>
            {passes.map(([n, r, conf, a, res]) => (
              <tr key={n} className="border-t border-stone-100">
                <td className="px-3 py-2 font-semibold">{n}</td><td className="px-3 py-2">{r}</td><td className="px-3 py-2">{conf}</td>
                <td className="px-3 py-2">{a}</td><td className="px-3 py-2 text-right font-medium">{res}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {q && (
        <p className="max-w-3xl rounded-lg bg-emerald-50 p-4 text-emerald-900">
          De <b>{q.total_filas_fuente}</b> filas de origen: <b>{rowsPass(1)}</b> se resolvieron por email,{" "}
          <b>{rowsPass(2)}</b> por móvil, <b>{q.contactos_fusionados_pasada3}</b> contactos se fusionaron y marcaron,{" "}
          <b>{rowsPass(4)}</b> quedaron en revisión y <b>{rowsPass(5)}</b> no coincidían con nadie. Resultado:{" "}
          <b>{q.total_contactos}</b> personas distintas. Se crearon {c.pasada1_contactos_nuevos ?? "—"} contactos por email y{" "}
          {(c.pasada5_contactos_nuevos ?? 0) + (c.pasada4_en_revision ?? 0)} sin email.
        </p>
      )}

      <section className="max-w-3xl space-y-2 text-sm text-stone-700">
        <h2 className="text-lg font-semibold text-stone-900">Por qué la pasada 4 no fusiona</h2>
        <p>
          Dos &quot;Lucía García&quot; de Madrid pueden ser dos personas distintas. Fusionar por nombre destruye datos
          y mezcla historiales y consentimientos. Por eso esos casos los decide una persona.
        </p>
        <h2 className="text-lg font-semibold text-stone-900">Cómo se deshace una fusión</h2>
        <p>
          El contacto que &quot;pierde&quot; no se borra: queda con <code>merged_into</code> apuntando al superviviente, y
          cada fila de origen conserva en la tabla de enlace la regla y la confianza con que se unió.
        </p>
      </section>

      <section>
        <h2 className="mb-2 text-lg font-semibold">Cola de revisión ({reviews?.length ?? 0})</h2>
        <ul className="space-y-1 text-sm">
          {reviews?.map((r) => (
            <li key={r.review_id}>
              <Link className="text-emerald-800 underline" href={`/contactos/${r.contact_id}`}>#{r.contact_id}</Link> ↔{" "}
              <Link className="text-emerald-800 underline" href={`/contactos/${r.candidate_id}`}>#{r.candidate_id}</Link>{" "}
              · {r.reason} · <i>{r.status}</i>
            </li>
          ))}
        </ul>
      </section>
    </div>
  );
}
