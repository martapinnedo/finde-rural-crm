import Link from "next/link";
import { db, eur, fecha } from "@/lib/supabase";
import { ConsentBadge, StageBadge } from "@/app/components";

export const dynamic = "force-dynamic";
const PAGE = 25;

export default async function Contactos({ searchParams }: { searchParams: Promise<{ q?: string; p?: string }> }) {
  const { q = "", p = "1" } = await searchParams;
  const page = Math.max(1, parseInt(p) || 1);
  let query = db()
    .from("contact_profile")
    .select("contact_id, nombre, email_norm, phone_norm, ciudad, lifecycle_stage, consent_email, num_reservas, gasto_total, ultima_reserva, num_fuentes", { count: "exact" })
    .order("contact_id")
    .range((page - 1) * PAGE, page * PAGE - 1);
  const term = q.trim().replace(/[,()]/g, " ");
  if (term) query = query.or(`nombre.ilike.%${term}%,email_norm.ilike.%${term}%,phone_norm.ilike.%${term}%,ciudad.ilike.%${term}%`);
  const { data, count, error } = await query;
  if (error) throw new Error(error.message);
  const pages = Math.max(1, Math.ceil((count ?? 0) / PAGE));
  const link = (n: number) => `/contactos?${new URLSearchParams({ q, p: String(n) })}`;

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h1 className="text-2xl font-semibold">Contactos</h1>
          <p className="text-sm text-stone-600">{count} personas (los contactos fusionados no salen aquí).</p>
        </div>
        <form className="flex gap-2">
          <input name="q" defaultValue={q} placeholder="Buscar nombre, email, móvil o ciudad"
            className="w-72 rounded border border-stone-300 px-3 py-1.5 text-sm" />
          <button className="rounded bg-emerald-700 px-3 py-1.5 text-sm text-white">Buscar</button>
        </form>
      </div>
      <div className="overflow-x-auto rounded-lg border border-stone-200 bg-white">
        <table className="w-full text-sm">
          <thead className="bg-stone-100 text-left text-stone-600">
            <tr>
              <th className="px-3 py-2">ID</th><th className="px-3 py-2">Nombre</th><th className="px-3 py-2">Email</th>
              <th className="px-3 py-2">Móvil</th><th className="px-3 py-2">Etapa</th><th className="px-3 py-2">Consentimiento</th>
              <th className="px-3 py-2 text-right">Reservas</th><th className="px-3 py-2 text-right">Gasto</th>
              <th className="px-3 py-2">Última reserva</th><th className="px-3 py-2 text-right">Fuentes</th>
            </tr>
          </thead>
          <tbody>
            {data?.map((c) => (
              <tr key={c.contact_id} className="border-t border-stone-100 hover:bg-emerald-50">
                <td className="px-3 py-2 font-mono text-xs">
                  <Link href={`/contactos/${c.contact_id}`} className="text-emerald-800 underline">#{c.contact_id}</Link>
                </td>
                <td className="px-3 py-2"><Link href={`/contactos/${c.contact_id}`}>{c.nombre ?? <i className="text-stone-400">sin nombre</i>}</Link></td>
                <td className="px-3 py-2">{c.email_norm ?? <span className="text-stone-400">—</span>}</td>
                <td className="px-3 py-2">{c.phone_norm ?? <span className="text-stone-400">—</span>}</td>
                <td className="px-3 py-2"><StageBadge stage={c.lifecycle_stage} /></td>
                <td className="px-3 py-2"><ConsentBadge ok={c.consent_email} /></td>
                <td className="px-3 py-2 text-right">{c.num_reservas}</td>
                <td className="px-3 py-2 text-right">{eur(c.gasto_total)}</td>
                <td className="px-3 py-2">{fecha(c.ultima_reserva)}</td>
                <td className="px-3 py-2 text-right">{c.num_fuentes}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <div className="flex items-center gap-3 text-sm">
        {page > 1 && <Link href={link(page - 1)} className="text-emerald-800 underline">← Anterior</Link>}
        <span>Página {page} de {pages}</span>
        {page < pages && <Link href={link(page + 1)} className="text-emerald-800 underline">Siguiente →</Link>}
      </div>
    </div>
  );
}
