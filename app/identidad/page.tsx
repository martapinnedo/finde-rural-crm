import Link from "next/link";
import { db } from "@/lib/supabase";
import { Card, PageHeader } from "@/app/components";

export const dynamic = "force-dynamic";

export default async function IdentityRule() {
  const supabase = db();
  const [{ data: byPass }, { data: reviews }, { data: q }] = await Promise.all([
    supabase.from("contact_source_link").select("match_pass"),
    supabase.from("review_queue").select("review_id, contact_id, candidate_id, status").order("review_id"),
    supabase.from("data_quality").select("*").single(),
  ]);
  const rows = (n: number) => byPass?.filter((r) => r.match_pass === n).length ?? 0;

  const passes = [
    ["1", "Exact normalised email", "High", "Linked automatically", `${rows(1)} rows`, "bg-emerald-600"],
    ["2", "No email, exact normalised mobile", "High", "Linked automatically", `${rows(2)} rows`, "bg-emerald-500"],
    ["3", "Same mobile, different emails", "Medium", "Merged and flagged", `${q?.contactos_fusionados_pasada3 ?? 0} merges`, "bg-amber-500"],
    ["4", "Same name + same city, nothing else in common", "Low", "NOT merged: review queue", `${rows(4)} rows`, "bg-sky-500"],
    ["5", "Nothing matched", "—", "New contact, and counted", `${rows(5)} rows`, "bg-stone-400"],
  ];

  return (
    <div className="space-y-6">
      <PageHeader eyebrow="Single source of truth" title="Identity rule">
        Every person gets a <b>CRM ID</b> (#1, #2…) minted the first time they appear, and it never changes. Email and
        mobile are used to <i>find</i> someone, never as their identifier: people change email, share the family
        address, or book by phone without giving one.
      </PageHeader>

      <Card title="Before comparing: normalisation">
        <ul className="grid gap-2 text-sm text-stone-700 sm:grid-cols-2">
          <li><b>Email</b> · trimmed and lower-cased; must look like name@domain.tld</li>
          <li><b>Mobile</b> · digits only, +34 / 0034 removed, 9 digits starting with 6 or 7</li>
          <li><b>Name</b> · no accents, lower case, single spaces; digits in it → unusable</li>
          <li><b>Dates</b> · yyyy-mm-dd or dd/mm/yyyy, anything else → unusable</li>
        </ul>
        <p className="mt-3 text-sm text-stone-600">If a value cannot be read it becomes empty: <b>we never guess</b>. The source rows are never changed.</p>
      </Card>

      <Card title="Five passes, strongest signal first · a resolved row is never reconsidered">
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="border-b border-stone-200 text-left text-xs uppercase tracking-wide text-stone-500">
              <tr><th className="py-2 pr-4">Pass</th><th className="pr-4">Rule</th><th className="pr-4">Confidence</th><th className="pr-4">Action</th><th className="text-right">Result</th></tr>
            </thead>
            <tbody className="divide-y divide-stone-100">
              {passes.map(([n, r, conf, a, res, color]) => (
                <tr key={n}>
                  <td className="py-3 pr-4"><span className={`grid h-7 w-7 place-items-center rounded-full text-xs font-semibold text-white ${color}`}>{n}</span></td>
                  <td className="pr-4 font-medium">{r}</td><td className="pr-4">{conf}</td>
                  <td className="pr-4">{a}</td><td className="text-right font-semibold tabular-nums">{res}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </Card>

      {q && (
        <p className="rounded-xl bg-emerald-50 p-5 leading-relaxed text-emerald-900 ring-1 ring-emerald-600/20">
          Of <b>{q.total_filas_fuente}</b> source rows, <b>{rows(1)}</b> resolved on email, <b>{rows(2)}</b> on mobile,{" "}
          <b>{q.contactos_fusionados_pasada3}</b> contacts were merged and flagged, <b>{rows(4)}</b> were queued for review and{" "}
          <b>{rows(5)}</b> matched nothing. Result: <b>{q.total_contactos} distinct people</b>.
        </p>
      )}

      <div className="grid gap-4 md:grid-cols-2">
        <Card title="Why pass 4 does not merge">
          <p className="text-sm leading-relaxed text-stone-700">
            Two &quot;Lucía García&quot; from Madrid can be two different people. Merging on names destroys data and mixes
            booking histories and consent. Those cases are decided by a person.
          </p>
        </Card>
        <Card title="How a merge is undone">
          <p className="text-sm leading-relaxed text-stone-700">
            The losing contact is never deleted: it keeps <code className="rounded bg-stone-100 px-1">merged_into</code> pointing at
            the survivor, and every source row keeps, in the link table, the rule and score that linked it.
          </p>
        </Card>
      </div>

      <Card title={`Review queue (${reviews?.length ?? 0})`}>
        <ul className="grid gap-2 text-sm sm:grid-cols-2">
          {reviews?.map((r) => (
            <li key={r.review_id} className="flex items-center gap-2">
              <Link className="font-mono text-emerald-700 hover:underline" href={`/contactos/${r.contact_id}`}>#{r.contact_id}</Link>
              <span className="text-stone-400">↔</span>
              <Link className="font-mono text-emerald-700 hover:underline" href={`/contactos/${r.candidate_id}`}>#{r.candidate_id}</Link>
              <span className="text-stone-500">same name and city · {r.status === "pendiente" ? "pending" : r.status}</span>
            </li>
          ))}
        </ul>
      </Card>
    </div>
  );
}
