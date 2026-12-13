import Link from "next/link";
import { db, fecha, type Criteria } from "@/lib/supabase";
import SegmentBuilder from "./SegmentBuilder";

export const dynamic = "force-dynamic";

export default async function Segmentos({ searchParams }: { searchParams: Promise<{ id?: string }> }) {
  const { id } = await searchParams;
  const supabase = db();
  const [{ data: saved }, { data: casas }] = await Promise.all([
    supabase.from("segment").select("*").order("segment_id", { ascending: false }),
    supabase.from("casa").select("zona"),
  ]);
  const zonas = [...new Set((casas ?? []).map((c) => c.zona))].sort();
  const current = saved?.find((s) => String(s.segment_id) === id);

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-semibold">Segmentos</h1>
        <p className="max-w-3xl text-sm text-stone-600">
          Un segmento es una <b>regla</b> que devuelve una lista viva, no un archivo congelado. Al guardarlo se
          guarda la regla; al reabrirlo se vuelve a calcular, y si han entrado reservas nuevas, el número cambia.
          Las personas <b>sin consentimiento nunca aparecen</b>: ese filtro está en la base de datos y no se puede
          desmarcar.
        </p>
      </div>
      <div className="grid gap-6 lg:grid-cols-[1fr_18rem]">
        <SegmentBuilder key={id ?? "new"} zonas={zonas} initial={(current?.criteria as Criteria) ?? {}} initialName={current?.name ?? ""} initialDescription={current?.description ?? ""} />
        <aside className="space-y-2">
          <h2 className="font-semibold">Segmentos guardados</h2>
          {!saved?.length && <p className="text-sm text-stone-500">Todavía no hay ninguno.</p>}
          <ul className="space-y-2 text-sm">
            {saved?.map((s) => (
              <li key={s.segment_id} className={`rounded border p-2 ${String(s.segment_id) === id ? "border-emerald-600 bg-emerald-50" : "border-stone-200 bg-white"}`}>
                <Link href={`/segmentos?id=${s.segment_id}`} className="font-medium text-emerald-800 underline">{s.name}</Link>
                <div className="text-xs text-stone-500">Guardado el {fecha(s.created_at)}</div>
                <code className="block break-all text-[11px] text-stone-500">{JSON.stringify(s.criteria)}</code>
              </li>
            ))}
          </ul>
          <Link href="/segmentos" className="text-sm text-emerald-800 underline">+ Segmento nuevo</Link>
        </aside>
      </div>
    </div>
  );
}
