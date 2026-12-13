import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import { db, eur, fecha } from "@/lib/supabase";
import { ConsentBadge, StageBadge, methodLabel } from "@/app/components";

export const dynamic = "force-dynamic";

type Link_ = { contact_id: number; source_name: string; source_row_id: number; source_record: string; match_pass: number; match_method: string; match_score: number };

export default async function Contacto({ params }: { params: Promise<{ id: string }> }) {
  const { id: raw } = await params;
  const id = Number(raw);
  if (!Number.isInteger(id)) notFound();
  const supabase = db();

  const { data: contact } = await supabase.from("contact").select("*").eq("contact_id", id).maybeSingle();
  if (!contact) notFound();
  // Un ID "muerto" (fusionado) sigue funcionando: lleva al superviviente.
  if (contact.merged_into) redirect(`/contactos/${contact.merged_into}?desde=${id}`);

  const { data: merged } = await supabase.from("contact").select("contact_id, email_norm, merged_at, merge_method").eq("merged_into", id);
  const ids = [id, ...(merged ?? []).map((m) => m.contact_id)];

  const [{ data: profile }, { data: interactions }, { data: links }, { data: reviews }] = await Promise.all([
    supabase.from("contact_profile").select("*").eq("contact_id", id).single(),
    supabase.from("interaction").select("*").eq("contact_id", id).order("occurred_at", { ascending: false }),
    supabase.from("contact_source_link").select("*").in("contact_id", ids).order("source_name"),
    supabase.from("review_queue").select("*").or(`contact_id.eq.${id},candidate_id.eq.${id}`),
  ]);

  const byTable = { web: "source_web", telefono: "source_telefono", newsletter: "source_newsletter" } as const;
  const rawRows: Record<string, Record<string, string>> = {};
  for (const [src, table] of Object.entries(byTable)) {
    const rids = (links as Link_[] | null)?.filter((l) => l.source_name === src).map((l) => l.source_row_id) ?? [];
    if (!rids.length) continue;
    const { data } = await supabase.from(table).select("*").in("raw_id", rids);
    data?.forEach((r) => (rawRows[`${src}:${r.raw_id}`] = r));
  }
  const rawSummary = (src: string, r?: Record<string, string>) => {
    if (!r) return "";
    if (src === "web") return `${r.nombre} · ${r.email || "(sin email)"} · ${r.telefono}`;
    if (src === "telefono") return `${r.nombre_cliente} · ${r.movil || "(sin móvil)"} · ${r.ciudad}`;
    return `${r.email} · ${r.estado}`;
  };

  const p = profile!;
  return (
    <div className="space-y-6">
      <Link href="/contactos" className="text-sm text-emerald-800 underline">← Contactos</Link>
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="text-2xl font-semibold">{contact.nombre ?? "Sin nombre"}</h1>
        <span className="rounded bg-stone-200 px-2 py-0.5 font-mono text-xs">ID CRM #{id}</span>
        <StageBadge stage={contact.lifecycle_stage} />
        <ConsentBadge ok={contact.consent_email} />
      </div>

      <div className="grid gap-4 md:grid-cols-2">
        <section className="rounded-lg border border-stone-200 bg-white p-4">
          <h2 className="mb-2 font-semibold">Datos de la persona</h2>
          <dl className="grid grid-cols-[10rem_1fr] gap-y-1 text-sm">
            <dt className="text-stone-500">Email</dt><dd>{contact.email_norm ?? "—"}</dd>
            <dt className="text-stone-500">Móvil</dt><dd>{contact.phone_norm ?? "—"}</dd>
            <dt className="text-stone-500">Ciudad</dt><dd>{contact.ciudad ?? "—"}</dd>
            <dt className="text-stone-500">Consentimiento</dt>
            <dd>{contact.consent_email ? `Sí, desde ${fecha(contact.consent_date)} (${contact.consent_source})` : contact.consent_source ? `No: se dio de baja el ${fecha(contact.consent_date)}` : "Nunca lo dio"}</dd>
          </dl>
        </section>
        <section className="rounded-lg border border-stone-200 bg-white p-4">
          <h2 className="mb-2 font-semibold">Atributos calculados <span className="text-xs font-normal text-stone-500">(nunca se escriben a mano)</span></h2>
          <dl className="grid grid-cols-[10rem_1fr] gap-y-1 text-sm">
            <dt className="text-stone-500">Reservas</dt><dd>{p.num_reservas}</dd>
            <dt className="text-stone-500">Gasto total</dt><dd>{eur(p.gasto_total)}</dd>
            <dt className="text-stone-500">Primera reserva</dt><dd>{fecha(p.primera_reserva)}</dd>
            <dt className="text-stone-500">Última reserva</dt><dd>{fecha(p.ultima_reserva)}{p.dias_desde_ultima_reserva != null && ` (hace ${p.dias_desde_ultima_reserva} días)`}</dd>
            <dt className="text-stone-500">Zona favorita</dt><dd>{p.zona_favorita ?? "—"}</dd>
            <dt className="text-stone-500">Llegó por</dt><dd>{p.fuente_origen}</dd>
          </dl>
        </section>
      </div>

      <section className="rounded-lg border border-stone-200 bg-white p-4">
        <h2 className="mb-1 font-semibold">Filas de origen unidas en esta persona</h2>
        <p className="mb-3 text-sm text-stone-600">Cada fila tal como llegó y la regla que decidió que es esta persona.</p>
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="text-left text-stone-500"><tr><th className="py-1 pr-3">Fuente</th><th className="pr-3">ID en la fuente</th><th className="pr-3">Lo que llegó</th><th className="pr-3">Regla</th><th className="pr-3">Confianza</th><th>Contacto original</th></tr></thead>
            <tbody>
              {(links as Link_[] | null)?.map((l) => (
                <tr key={`${l.source_name}-${l.source_row_id}`} className="border-t border-stone-100">
                  <td className="py-1 pr-3">{l.source_name}</td>
                  <td className="pr-3 font-mono text-xs">{l.source_record}</td>
                  <td className="pr-3 text-stone-700">{rawSummary(l.source_name, rawRows[`${l.source_name}:${l.source_row_id}`])}</td>
                  <td className="pr-3">{methodLabel[l.match_method] ?? l.match_method}</td>
                  <td className="pr-3">{l.match_score}</td>
                  <td className="font-mono text-xs">#{l.contact_id}{l.contact_id !== id && " (fusionado)"}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        {!!merged?.length && (
          <p className="mt-3 rounded bg-amber-50 p-2 text-sm text-amber-900">
            ⚠ Fusión marcada (pasada 3): {merged.map((m) => `#${m.contact_id} (${m.email_norm})`).join(", ")} tenía el mismo móvil y otro email. El ID antiguo no se borra: apunta a este contacto, y la fusión se puede deshacer.
          </p>
        )}
        {!!reviews?.length && (
          <p className="mt-3 rounded bg-sky-50 p-2 text-sm text-sky-900">
            🔎 En revisión (pasada 4): mismo nombre y ciudad que {reviews.map((r) => { const other = r.contact_id === id ? r.candidate_id : r.contact_id; return <Link key={r.review_id} href={`/contactos/${other}`} className="underline mr-1">#{other}</Link>; })} pero sin email ni móvil en común. No se fusiona automáticamente.
          </p>
        )}
      </section>

      <section className="rounded-lg border border-stone-200 bg-white p-4">
        <h2 className="mb-3 font-semibold">Historial (todas las fuentes, lo más reciente primero)</h2>
        <ol className="space-y-2 text-sm">
          {interactions?.map((i) => (
            <li key={i.interaction_id} className="flex flex-wrap gap-x-3 border-l-2 border-emerald-600 pl-3">
              <span className="w-28 text-stone-500">{fecha(i.occurred_at)}</span>
              <span className="font-medium">{i.type === "reserva" ? "Reserva" : i.type === "alta_newsletter" ? "Alta en newsletter" : "Baja de newsletter"}</span>
              <span className="text-stone-500">vía {i.channel}</span>
              {i.zona && <span>{i.casa_codigo ? `${i.casa_codigo} · ` : ""}{i.zona}</span>}
              {i.noches && <span>{i.noches} noches, {i.personas} pers.</span>}
              {i.amount_eur != null && <span className="font-medium">{eur(i.amount_eur)}</span>}
            </li>
          ))}
        </ol>
      </section>
    </div>
  );
}
