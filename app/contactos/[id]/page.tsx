import { Fragment } from "react";
import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import { db, eur, date, sourceLabel } from "@/lib/supabase";
import { Card, ConsentBadge, StageBadge, methodLabel } from "@/app/components";

export const dynamic = "force-dynamic";

type SourceLink = { contact_id: number; source_name: string; source_row_id: number; source_record: string; match_pass: number; match_method: string; match_score: number };

const typeLabel: Record<string, string> = { reserva: "Booking", alta_newsletter: "Newsletter sign-up", baja_newsletter: "Newsletter unsubscribe" };

export default async function ContactPage({ params }: { params: Promise<{ id: string }> }) {
  const { id: raw } = await params;
  const id = Number(raw);
  if (!Number.isInteger(id)) notFound();
  const supabase = db();

  const { data: contact } = await supabase.from("contact").select("*").eq("contact_id", id).maybeSingle();
  if (!contact) notFound();
  // A "dead" (merged) ID still resolves: it redirects to the survivor.
  if (contact.merged_into) redirect(`/contactos/${contact.merged_into}?from=${id}`);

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
    const rids = (links as SourceLink[] | null)?.filter((l) => l.source_name === src).map((l) => l.source_row_id) ?? [];
    if (!rids.length) continue;
    const { data } = await supabase.from(table).select("*").in("raw_id", rids);
    data?.forEach((r) => (rawRows[`${src}:${r.raw_id}`] = r));
  }
  const rawSummary = (src: string, r?: Record<string, string>) => {
    if (!r) return "";
    if (src === "web") return `${r.nombre} · ${r.email || "(no email)"} · ${r.telefono}`;
    if (src === "telefono") return `${r.nombre_cliente} · ${r.movil || "(no mobile)"} · ${r.ciudad}`;
    return `${r.email} · ${r.estado === "baja" ? "unsubscribed" : "subscribed"}`;
  };

  const p = profile!;
  const facts: [string, React.ReactNode][] = [
    ["Bookings", p.num_reservas],
    ["Total spend", eur(p.gasto_total)],
    ["First booking", date(p.primera_reserva)],
    ["Last booking", <>{date(p.ultima_reserva)}{p.dias_desde_ultima_reserva != null && <span className="text-stone-500"> · {p.dias_desde_ultima_reserva} days ago</span>}</>],
    ["Favourite area", p.zona_favorita ?? "—"],
    ["First came through", sourceLabel[p.fuente_origen] ?? "—"],
  ];

  return (
    <div className="space-y-6">
      <Link href="/contactos" className="text-sm text-emerald-700 hover:underline">← All contacts</Link>
      <div className="flex flex-wrap items-center gap-3">
        <h1 className="text-4xl">{contact.nombre ?? "No name"}</h1>
        <span className="rounded-md bg-stone-900 px-2 py-1 font-mono text-xs text-white">CRM ID #{id}</span>
        <StageBadge stage={contact.lifecycle_stage} />
        <ConsentBadge ok={contact.consent_email} />
      </div>

      <div className="grid min-w-0 gap-4 md:grid-cols-2">
        <Card title="Who they are">
          <dl className="grid grid-cols-[7rem_minmax(0,1fr)] gap-x-3 gap-y-2 text-sm sm:grid-cols-[9rem_minmax(0,1fr)] [&_dd]:break-words">
            <dt className="text-stone-500">Email</dt><dd>{contact.email_norm ?? "—"}</dd>
            <dt className="text-stone-500">Mobile</dt><dd className="tabular-nums">{contact.phone_norm ?? "—"}</dd>
            <dt className="text-stone-500">City</dt><dd>{contact.ciudad ?? "—"}</dd>
            <dt className="text-stone-500">Consent</dt>
            <dd>{contact.consent_email ? `Yes, since ${date(contact.consent_date)} (${sourceLabel[contact.consent_source] ?? contact.consent_source})` : contact.consent_source ? `No: unsubscribed on ${date(contact.consent_date)}` : "Never given"}</dd>
          </dl>
          <div className="mt-5 border-t border-stone-100 pt-4">
            <div className="mb-2 text-[11px] font-semibold uppercase tracking-[0.16em] text-stone-500">Reachability</div>
            <ul className="space-y-1.5 text-sm">
              <li className="flex items-center gap-2">
                <span className={`h-2 w-2 rounded-full ${contact.email_norm && contact.consent_email ? "bg-emerald-600" : "bg-stone-300"}`} />
                <b className="w-16 shrink-0">Email</b>
                <span className="text-stone-600">{!contact.email_norm ? "no usable email" : contact.consent_email ? "allowed: can enter audiences" : "known, but no consent: never in an audience"}</span>
              </li>
              <li className="flex items-center gap-2">
                <span className="h-2 w-2 shrink-0 rounded-full bg-stone-300" />
                <b className="w-16 shrink-0">Mobile</b>
                <span className="text-stone-600">{contact.phone_norm ? "known, service messages only: no marketing consent is collected by phone" : "no usable mobile"}</span>
              </li>
            </ul>
          </div>
        </Card>
        <Card title={<>Derived attributes <span className="normal-case tracking-normal font-normal text-stone-400">· computed, never typed in</span></>}>
          <dl className="grid grid-cols-[7rem_minmax(0,1fr)] gap-x-3 gap-y-2 text-sm sm:grid-cols-[9rem_minmax(0,1fr)] [&_dd]:break-words">
            {facts.map(([k, v]) => (<Fragment key={k}><dt className="text-stone-500">{k}</dt><dd className="tabular-nums">{v}</dd></Fragment>))}
          </dl>
        </Card>
      </div>

      <Card title="Source rows resolved into this person">
        <p className="-mt-2 mb-3 text-sm text-stone-600">Each row exactly as it arrived, and the rule that decided it is this person.</p>
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="border-b border-stone-200 text-left text-xs uppercase tracking-wide text-stone-500">
              <tr><th className="py-2 pr-4">Source</th><th className="pr-4">Source ID</th><th className="pr-4">What arrived</th><th className="pr-4">Rule</th><th className="pr-4">Score</th><th>Original contact</th></tr>
            </thead>
            <tbody className="divide-y divide-stone-100">
              {(links as SourceLink[] | null)?.map((l) => (
                <tr key={`${l.source_name}-${l.source_row_id}`}>
                  <td className="py-2 pr-4 font-medium">{sourceLabel[l.source_name]}</td>
                  <td className="pr-4 font-mono text-xs">{l.source_record}</td>
                  <td className="pr-4 font-mono text-xs text-stone-600">{rawSummary(l.source_name, rawRows[`${l.source_name}:${l.source_row_id}`])}</td>
                  <td className="pr-4">{methodLabel[l.match_method] ?? l.match_method}</td>
                  <td className="pr-4 tabular-nums">{l.match_score}</td>
                  <td className="font-mono text-xs">#{l.contact_id}{l.contact_id !== id && " (merged)"}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        {!!merged?.length && (
          <p className="mt-4 rounded-lg bg-amber-50 p-3 text-sm text-amber-900 ring-1 ring-amber-600/20">
            ⚠ Flagged merge (pass 3): {merged.map((m) => `#${m.contact_id} (${m.email_norm})`).join(", ")} had the same mobile and a different email. The old ID is not deleted: it points to this contact, so the merge can be undone.
          </p>
        )}
        {!!reviews?.length && (
          <p className="mt-4 rounded-lg bg-sky-50 p-3 text-sm text-sky-900 ring-1 ring-sky-600/20">
            🔎 In review (pass 4): same name and city as{" "}
            {reviews.map((r) => { const other = r.contact_id === id ? r.candidate_id : r.contact_id; return <Link key={r.review_id} href={`/contactos/${other}`} className="mr-1 font-medium underline">#{other}</Link>; })}
            but no email or mobile in common. Not merged automatically: a person decides.
          </p>
        )}
      </Card>

      <Card title="Timeline · all sources, newest first">
        <ol className="relative space-y-3 border-l-2 border-emerald-100 pl-5 text-sm">
          {interactions?.map((i) => (
            <li key={i.interaction_id} className="relative">
              <span className={`absolute -left-[27px] top-1 h-3 w-3 rounded-full ring-4 ring-white ${i.type === "reserva" ? "bg-emerald-600" : i.type === "alta_newsletter" ? "bg-sky-500" : "bg-rose-500"}`} />
              <div className="flex flex-wrap items-baseline gap-x-3">
                <span className="w-28 text-stone-500 tabular-nums">{date(i.occurred_at)}</span>
                <span className="font-medium">{typeLabel[i.type] ?? i.type}</span>
                <span className="text-xs text-stone-500">via {sourceLabel[i.source_name] ?? i.channel}</span>
                {i.zona && <span className="text-stone-700">{i.casa_codigo ? `${i.casa_codigo} · ` : ""}{i.zona}</span>}
                {i.noches && <span className="text-stone-500">{i.noches} night{i.noches > 1 ? "s" : ""}, {i.personas} guests</span>}
                {i.amount_eur != null && <span className="font-semibold tabular-nums">{eur(i.amount_eur)}</span>}
              </div>
            </li>
          ))}
        </ol>
      </Card>
    </div>
  );
}
