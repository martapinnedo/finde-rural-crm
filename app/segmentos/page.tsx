import Link from "next/link";
import { db, date, type Criteria } from "@/lib/supabase";
import { PageHeader } from "@/app/components";
import SegmentBuilder from "./SegmentBuilder";

export const dynamic = "force-dynamic";

export default async function Segments({ searchParams }: { searchParams: Promise<{ id?: string }> }) {
  const { id } = await searchParams;
  const supabase = db();
  const [{ data: saved }, { data: casas }] = await Promise.all([
    supabase.from("segment").select("*").order("segment_id", { ascending: false }),
    supabase.from("casa").select("zona"),
  ]);
  const zonas = [...new Set((casas ?? []).map((c) => c.zona))].sort();
  const current = saved?.find((s) => String(s.segment_id) === id);

  return (
    <div>
      <PageHeader eyebrow="Activation" title="Segments">
        A segment is a <b>rule</b> that returns a live list, not a frozen file. Saving it stores the rule; reopening it
        runs it again, so if new bookings have come in, the count changes. People <b>without consent never appear</b>:
        that filter lives in the database and cannot be switched off.
      </PageHeader>
      <div className="grid gap-6 lg:grid-cols-[1fr_19rem]">
        <SegmentBuilder key={id ?? "new"} zonas={zonas} initial={(current?.criteria as Criteria) ?? {}} initialName={current?.name ?? ""} initialDescription={current?.description ?? ""} />
        <aside className="space-y-3">
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-semibold uppercase tracking-wide text-stone-500">Saved segments</h2>
            <Link href="/segmentos" className="text-sm text-emerald-700 hover:underline">+ New</Link>
          </div>
          {!saved?.length && <p className="text-sm text-stone-500">None yet. Pick a template and save it.</p>}
          <ul className="space-y-2 text-sm">
            {saved?.map((s) => (
              <li key={s.segment_id} className={`rounded-xl border p-3 ${String(s.segment_id) === id ? "border-emerald-600 bg-emerald-50" : "border-stone-200 bg-white"}`}>
                <Link href={`/segmentos?id=${s.segment_id}`} className="font-medium text-emerald-800 hover:underline">{s.name}</Link>
                <div className="text-xs text-stone-500">Saved {date(s.created_at)}</div>
                <code className="mt-1 block break-all text-[11px] text-stone-500">{JSON.stringify(s.criteria)}</code>
              </li>
            ))}
          </ul>
        </aside>
      </div>
    </div>
  );
}
