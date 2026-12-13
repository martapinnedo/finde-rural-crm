"use client";

import { useEffect, useState, useTransition } from "react";
import type { Criteria } from "@/lib/supabase";
import { previewSegment, saveSegment } from "./actions";

type Row = { contact_id: number; nombre: string | null; zona_favorita: string | null; num_reservas: number; gasto_total: number; ultima_reserva: string | null; lifecycle_stage: string };

const STAGES: [string, string][] = [["prospecto", "Prospect"], ["cliente", "Customer"], ["repetidor", "Repeat"], ["dormido", "Lapsed"]];
const stageLabel = Object.fromEntries(STAGES);

// Templates taken from the activation menu in the brief
const TEMPLATES: { name: string; description: string; criteria: Criteria }[] = [
  {
    name: "Reactivation: 9 months without a trip",
    description: "Consented, no booking in 9 months. New cottages in their favourite area. Stop after 2 unopened emails.",
    criteria: { min_reservas: 1, sin_reserva_hace_meses: 9 },
  },
  {
    name: "Conversion: newsletter, never booked",
    description: "Consented prospect who never booked. The only audience where a discount is justified.",
    criteria: { lifecycle: ["prospecto"] },
  },
  {
    name: "Top 10% by value: early access",
    description: "Best customers by spend. No discount: book new cottages 48 hours before everyone else.",
    criteria: { top_decil_valor: true, reserva_en_ultimos_meses: 18 },
  },
  {
    name: "Journey: first trip, no second",
    description: "Audience for the welcome trigger: exactly 1 booking, made in the last 12 months.",
    criteria: { min_reservas: 1, max_reservas: 1, reserva_en_ultimos_meses: 12 },
  },
];

const input = "mt-1 w-full rounded-lg border border-stone-300 bg-white px-3 py-2 text-sm shadow-sm focus:border-emerald-600 focus:outline-none";

export default function SegmentBuilder({ zonas, initial, initialName, initialDescription }: { zonas: string[]; initial: Criteria; initialName: string; initialDescription: string }) {
  const [c, setC] = useState<Criteria>(initial);
  const [name, setName] = useState(initialName);
  const [description, setDescription] = useState(initialDescription);
  const [result, setResult] = useState<{ count: number; sample: Row[] } | null>(null);
  const [pending, start] = useTransition();

  useEffect(() => {
    const t = setTimeout(() => start(async () => setResult(await previewSegment(c))), 250);
    return () => clearTimeout(t);
  }, [c]);

  const set = (k: keyof Criteria, v: unknown) => setC((prev) => ({ ...prev, [k]: v === "" ? undefined : v }));
  const num = (k: keyof Criteria) => (c[k] as string | number | undefined) ?? "";
  const toggleStage = (s: string) => {
    const cur = new Set(c.lifecycle ?? []);
    if (cur.has(s)) cur.delete(s); else cur.add(s);
    set("lifecycle", cur.size ? [...cur] : undefined);
  };
  const clean = JSON.stringify(Object.fromEntries(Object.entries(c).filter(([, v]) => v !== undefined && v !== "" && v !== false)));

  return (
    <div className="space-y-4">
      <div>
        <div className="mb-2 text-xs font-semibold uppercase tracking-wide text-stone-500">Start from a template</div>
        <div className="flex flex-wrap gap-2">
          {TEMPLATES.map((t) => (
            <button key={t.name} type="button" onClick={() => { setC(t.criteria); setName(t.name); setDescription(t.description); }}
              className="rounded-full border border-emerald-700/40 bg-white px-3 py-1.5 text-xs font-medium text-emerald-800 shadow-sm hover:bg-emerald-50">{t.name}</button>
          ))}
        </div>
      </div>

      <div className="grid gap-4 rounded-xl border border-stone-200 bg-white p-5 shadow-sm sm:grid-cols-2">
        <fieldset className="sm:col-span-2">
          <legend className="text-sm font-medium">Lifecycle stage</legend>
          <div className="mt-2 flex flex-wrap gap-2 text-sm">
            {STAGES.map(([v, l]) => (
              <label key={v} className={`cursor-pointer rounded-lg border px-3 py-1.5 ${c.lifecycle?.includes(v) ? "border-emerald-600 bg-emerald-50 text-emerald-800" : "border-stone-300"}`}>
                <input type="checkbox" className="sr-only" checked={c.lifecycle?.includes(v) ?? false} onChange={() => toggleStage(v)} />{l}
              </label>
            ))}
          </div>
        </fieldset>
        <label className="text-sm font-medium">Favourite area
          <select className={input} value={c.zona_favorita ?? ""} onChange={(e) => set("zona_favorita", e.target.value)}>
            <option value="">Any</option>{zonas.map((z) => <option key={z}>{z}</option>)}
          </select>
        </label>
        <label className="text-sm font-medium">First came through
          <select className={input} value={c.fuente_origen ?? ""} onChange={(e) => set("fuente_origen", e.target.value)}>
            <option value="">Any source</option><option value="web">Web booking</option><option value="telefono">Phone / WhatsApp</option><option value="newsletter">Newsletter</option>
          </select>
        </label>
        <label className="text-sm font-medium">Minimum bookings
          <input type="number" min={0} className={input} value={num("min_reservas")} onChange={(e) => set("min_reservas", e.target.value)} />
        </label>
        <label className="text-sm font-medium">Maximum bookings
          <input type="number" min={0} className={input} value={num("max_reservas")} onChange={(e) => set("max_reservas", e.target.value)} />
        </label>
        <label className="text-sm font-medium">Minimum total spend (€)
          <input type="number" min={0} className={input} value={num("min_gasto")} onChange={(e) => set("min_gasto", e.target.value)} />
        </label>
        <label className="text-sm font-medium">No booking for more than (months)
          <input type="number" min={0} className={input} value={num("sin_reserva_hace_meses")} onChange={(e) => set("sin_reserva_hace_meses", e.target.value)} />
        </label>
        <label className="text-sm font-medium">Booked within the last (months)
          <input type="number" min={0} className={input} value={num("reserva_en_ultimos_meses")} onChange={(e) => set("reserva_en_ultimos_meses", e.target.value)} />
        </label>
        <label className="flex items-center gap-2 self-end pb-2 text-sm font-medium">
          <input type="checkbox" className="h-4 w-4 accent-emerald-700" checked={!!c.top_decil_valor} onChange={(e) => set("top_decil_valor", e.target.checked || undefined)} /> Top 10% by spend only
        </label>
        <div className="flex items-center gap-2 rounded-lg bg-stone-100 px-3 py-2 text-xs text-stone-600 sm:col-span-2">
          🔒 Always applied, cannot be removed: <b>email consent = yes</b> and a usable email.
        </div>
      </div>

      <div className="flex flex-wrap items-center justify-between gap-4 rounded-xl bg-emerald-800 p-5 text-white shadow-sm">
        <div>
          <div className="text-sm text-emerald-100">People in this segment right now</div>
          <div className="text-5xl font-semibold tabular-nums">{result ? result.count : "…"}</div>
        </div>
        <div className="max-w-md text-right">
          {pending && <div className="text-xs text-emerald-200">recounting…</div>}
          <code className="block break-all text-xs text-emerald-100/80">rule: {clean}</code>
        </div>
      </div>

      {result && result.sample.length > 0 && (
        <div className="overflow-x-auto rounded-xl border border-stone-200 bg-white shadow-sm">
          <table className="w-full text-sm">
            <thead className="border-b border-stone-200 bg-stone-50 text-left text-xs uppercase tracking-wide text-stone-500"><tr><th className="px-4 py-2">ID</th><th className="px-4">Name</th><th className="px-4">Stage</th><th className="px-4">Favourite area</th><th className="px-4 text-right">Bookings</th><th className="px-4 text-right">Spend</th></tr></thead>
            <tbody className="divide-y divide-stone-100">
              {result.sample.map((r) => (
                <tr key={r.contact_id}>
                  <td className="px-4 py-2 font-mono text-xs"><a className="text-emerald-700 hover:underline" href={`/contactos/${r.contact_id}`}>#{r.contact_id}</a></td>
                  <td className="px-4">{r.nombre ?? "—"}</td><td className="px-4">{stageLabel[r.lifecycle_stage] ?? r.lifecycle_stage}</td><td className="px-4">{r.zona_favorita ?? "—"}</td>
                  <td className="px-4 text-right tabular-nums">{r.num_reservas}</td><td className="px-4 text-right tabular-nums">€{Number(r.gasto_total).toFixed(2)}</td>
                </tr>
              ))}
            </tbody>
          </table>
          <div className="border-t border-stone-100 px-4 py-2 text-xs text-stone-500">First 10 people, highest spend first.</div>
        </div>
      )}

      <form action={saveSegment} className="grid gap-3 rounded-xl border border-stone-200 bg-white p-5 shadow-sm sm:grid-cols-[1fr_auto]">
        <input type="hidden" name="criteria" value={clean} />
        <input name="name" required value={name} onChange={(e) => setName(e.target.value)} placeholder="Segment name" className={input + " mt-0"} />
        <button className="rounded-lg bg-emerald-700 px-4 py-2 text-sm font-medium text-white shadow-sm hover:bg-emerald-800">Save rule</button>
        <textarea name="description" value={description} onChange={(e) => setDescription(e.target.value)} placeholder="What it is for" className={input + " mt-0 sm:col-span-2"} />
        <a href={`/segmentos/export?${new URLSearchParams({ criteria: clean, name: name || "segment" })}`}
          className="inline-flex w-fit items-center gap-2 rounded-lg border border-stone-300 px-4 py-2 text-sm font-medium hover:bg-stone-50 sm:col-span-2">
          ⬇ Export CSV · {result?.count ?? "…"} rows · only ID, first name, email and favourite area
        </a>
      </form>
    </div>
  );
}
