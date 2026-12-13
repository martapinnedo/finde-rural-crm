import Link from "next/link";
import { db, eur, date } from "@/lib/supabase";
import { ConsentBadge, StageBadge, PageHeader } from "@/app/components";

export const dynamic = "force-dynamic";
const PAGE = 25;

export default async function Contacts({ searchParams }: { searchParams: Promise<{ q?: string; p?: string }> }) {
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
    <div>
      <div className="flex flex-wrap items-end justify-between gap-4">
        <PageHeader title="Contacts">{count} people. Merged records are hidden here; their old IDs still redirect to the survivor.</PageHeader>
        <form className="mb-6 flex gap-2">
          <input name="q" defaultValue={q} placeholder="Search name, email, mobile or city"
            className="w-72 rounded-lg border border-stone-300 bg-white px-3 py-2 text-sm shadow-sm focus:border-emerald-600 focus:outline-none" />
          <button className="rounded-lg bg-emerald-700 px-4 py-2 text-sm font-medium text-white shadow-sm hover:bg-emerald-800">Search</button>
        </form>
      </div>
      <div className="overflow-x-auto rounded-xl border border-stone-200 bg-white shadow-sm">
        <table className="w-full text-sm">
          <thead className="border-b border-stone-200 bg-stone-50 text-left text-xs uppercase tracking-wide text-stone-500">
            <tr>
              <th className="px-4 py-3">ID</th><th className="px-4 py-3">Name</th><th className="px-4 py-3">Email</th>
              <th className="px-4 py-3">Mobile</th><th className="px-4 py-3">Stage</th><th className="px-4 py-3">Consent</th>
              <th className="px-4 py-3 text-right">Bookings</th><th className="px-4 py-3 text-right">Spend</th>
              <th className="px-4 py-3">Last booking</th><th className="px-4 py-3 text-right">Sources</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-stone-100">
            {data?.map((c) => (
              <tr key={c.contact_id} className="hover:bg-emerald-50/50">
                <td className="px-4 py-2.5 font-mono text-xs">
                  <Link href={`/contactos/${c.contact_id}`} className="text-emerald-700 hover:underline">#{c.contact_id}</Link>
                </td>
                <td className="px-4 py-2.5 font-medium"><Link href={`/contactos/${c.contact_id}`} className="hover:text-emerald-800">{c.nombre ?? <i className="font-normal text-stone-400">no name</i>}</Link></td>
                <td className="px-4 py-2.5 text-stone-600">{c.email_norm ?? <span className="text-stone-300">—</span>}</td>
                <td className="px-4 py-2.5 tabular-nums text-stone-600">{c.phone_norm ?? <span className="text-stone-300">—</span>}</td>
                <td className="px-4 py-2.5"><StageBadge stage={c.lifecycle_stage} /></td>
                <td className="px-4 py-2.5"><ConsentBadge ok={c.consent_email} /></td>
                <td className="px-4 py-2.5 text-right tabular-nums">{c.num_reservas}</td>
                <td className="px-4 py-2.5 text-right tabular-nums">{eur(c.gasto_total)}</td>
                <td className="px-4 py-2.5 text-stone-600">{date(c.ultima_reserva)}</td>
                <td className="px-4 py-2.5 text-right tabular-nums">{c.num_fuentes}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <div className="mt-4 flex items-center gap-4 text-sm text-stone-600">
        {page > 1 && <Link href={link(page - 1)} className="rounded-lg border border-stone-300 bg-white px-3 py-1.5 hover:bg-stone-100">← Previous</Link>}
        <span>Page {page} of {pages}</span>
        {page < pages && <Link href={link(page + 1)} className="rounded-lg border border-stone-300 bg-white px-3 py-1.5 hover:bg-stone-100">Next →</Link>}
      </div>
    </div>
  );
}
