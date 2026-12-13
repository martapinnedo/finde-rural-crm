"use client";

import { useEffect, useState, useTransition } from "react";
import type { Criteria } from "@/lib/supabase";
import { previewSegment, saveSegment } from "./actions";

type Row = { contact_id: number; nombre: string | null; zona_favorita: string | null; num_reservas: number; gasto_total: number; ultima_reserva: string | null; lifecycle_stage: string };

const STAGES = ["prospecto", "cliente", "repetidor", "dormido"];

// Plantillas sacadas de la tabla de activacion del brief
const TEMPLATES: { name: string; description: string; criteria: Criteria }[] = [
  {
    name: "Reactivación: 9 meses sin escapada",
    description: "Consentido, sin reservar en 9 meses. Aviso de casas nuevas en su zona favorita. Parar tras 2 envíos sin abrir.",
    criteria: { min_reservas: 1, sin_reserva_hace_meses: 9 },
  },
  {
    name: "Conversión: newsletter que nunca reservó",
    description: "Prospecto con consentimiento que nunca ha reservado. La única audiencia donde un descuento tiene sentido.",
    criteria: { lifecycle: ["prospecto"] },
  },
  {
    name: "Top 10% por valor: acceso anticipado",
    description: "Mejores clientes por gasto. Sin descuento: reserva anticipada de las casas nuevas antes que nadie.",
    criteria: { top_decil_valor: true, reserva_en_ultimos_meses: 18 },
  },
  {
    name: "Journey: primera escapada, sin segunda",
    description: "Audiencia del trigger de bienvenida: exactamente 1 reserva, hecha en los últimos 12 meses.",
    criteria: { min_reservas: 1, max_reservas: 1, reserva_en_ultimos_meses: 12 },
  },
];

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
      <div className="flex flex-wrap gap-2 text-xs">
        <span className="self-center text-stone-500">Plantillas:</span>
        {TEMPLATES.map((t) => (
          <button key={t.name} type="button" onClick={() => { setC(t.criteria); setName(t.name); setDescription(t.description); }}
            className="rounded-full border border-emerald-700 px-2 py-1 text-emerald-800 hover:bg-emerald-50">{t.name}</button>
        ))}
      </div>

      <div className="grid gap-4 rounded-lg border border-stone-200 bg-white p-4 sm:grid-cols-2">
        <fieldset className="sm:col-span-2">
          <legend className="text-sm font-medium">Etapa del ciclo de vida</legend>
          <div className="mt-1 flex flex-wrap gap-3 text-sm">
            {STAGES.map((s) => (
              <label key={s} className="flex items-center gap-1"><input type="checkbox" checked={c.lifecycle?.includes(s) ?? false} onChange={() => toggleStage(s)} />{s}</label>
            ))}
          </div>
        </fieldset>
        <label className="text-sm">Zona favorita
          <select className="mt-1 w-full rounded border border-stone-300 px-2 py-1" value={c.zona_favorita ?? ""} onChange={(e) => set("zona_favorita", e.target.value)}>
            <option value="">Cualquiera</option>{zonas.map((z) => <option key={z}>{z}</option>)}
          </select>
        </label>
        <label className="text-sm">Llegó por primera vez por
          <select className="mt-1 w-full rounded border border-stone-300 px-2 py-1" value={c.fuente_origen ?? ""} onChange={(e) => set("fuente_origen", e.target.value)}>
            <option value="">Cualquier fuente</option><option value="web">Web</option><option value="telefono">Teléfono</option><option value="newsletter">Newsletter</option>
          </select>
        </label>
        <label className="text-sm">Mínimo de reservas
          <input type="number" min={0} className="mt-1 w-full rounded border border-stone-300 px-2 py-1" value={num("min_reservas")} onChange={(e) => set("min_reservas", e.target.value)} />
        </label>
        <label className="text-sm">Máximo de reservas
          <input type="number" min={0} className="mt-1 w-full rounded border border-stone-300 px-2 py-1" value={num("max_reservas")} onChange={(e) => set("max_reservas", e.target.value)} />
        </label>
        <label className="text-sm">Gasto total mínimo (€)
          <input type="number" min={0} className="mt-1 w-full rounded border border-stone-300 px-2 py-1" value={num("min_gasto")} onChange={(e) => set("min_gasto", e.target.value)} />
        </label>
        <label className="text-sm">Sin reservar desde hace más de (meses)
          <input type="number" min={0} className="mt-1 w-full rounded border border-stone-300 px-2 py-1" value={num("sin_reserva_hace_meses")} onChange={(e) => set("sin_reserva_hace_meses", e.target.value)} />
        </label>
        <label className="text-sm">Ha reservado en los últimos (meses)
          <input type="number" min={0} className="mt-1 w-full rounded border border-stone-300 px-2 py-1" value={num("reserva_en_ultimos_meses")} onChange={(e) => set("reserva_en_ultimos_meses", e.target.value)} />
        </label>
        <label className="flex items-center gap-2 self-end text-sm">
          <input type="checkbox" checked={!!c.top_decil_valor} onChange={(e) => set("top_decil_valor", e.target.checked || undefined)} /> Solo el 10 % que más gasta
        </label>
        <div className="sm:col-span-2 rounded bg-stone-100 p-2 text-xs text-stone-600">
          🔒 Siempre aplicado, no se puede quitar: <b>consentimiento de email = sí</b> y email válido.
        </div>
      </div>

      <div className="rounded-lg border border-emerald-700 bg-emerald-50 p-4">
        <div className="text-sm text-emerald-900">Personas en este segmento ahora mismo</div>
        <div className="text-4xl font-semibold text-emerald-900">{result ? result.count : "…"}{pending && <span className="ml-2 text-sm font-normal">calculando…</span>}</div>
        <code className="mt-1 block break-all text-xs text-emerald-900/70">regla: {clean}</code>
      </div>

      {result && result.sample.length > 0 && (
        <table className="w-full rounded-lg bg-white text-sm">
          <thead className="text-left text-stone-500"><tr><th className="px-2 py-1">ID</th><th>Nombre</th><th>Etapa</th><th>Zona favorita</th><th className="text-right">Reservas</th><th className="px-2 text-right">Gasto</th></tr></thead>
          <tbody>
            {result.sample.map((r) => (
              <tr key={r.contact_id} className="border-t border-stone-100">
                <td className="px-2 py-1 font-mono text-xs"><a className="text-emerald-800 underline" href={`/contactos/${r.contact_id}`}>#{r.contact_id}</a></td>
                <td>{r.nombre ?? "—"}</td><td>{r.lifecycle_stage}</td><td>{r.zona_favorita ?? "—"}</td>
                <td className="text-right">{r.num_reservas}</td><td className="px-2 text-right">{Number(r.gasto_total).toFixed(2)} €</td>
              </tr>
            ))}
          </tbody>
          <caption className="caption-bottom pt-1 text-left text-xs text-stone-500">Primeras 10 personas, de mayor a menor gasto.</caption>
        </table>
      )}

      <form action={saveSegment} className="grid gap-2 rounded-lg border border-stone-200 bg-white p-4 sm:grid-cols-[1fr_auto]">
        <input type="hidden" name="criteria" value={clean} />
        <input name="name" required value={name} onChange={(e) => setName(e.target.value)} placeholder="Nombre del segmento" className="rounded border border-stone-300 px-2 py-1 text-sm" />
        <button className="rounded bg-emerald-700 px-3 py-1 text-sm text-white">Guardar regla</button>
        <textarea name="description" value={description} onChange={(e) => setDescription(e.target.value)} placeholder="Para qué sirve" className="rounded border border-stone-300 px-2 py-1 text-sm sm:col-span-2" />
        <a href={`/segmentos/export?${new URLSearchParams({ criteria: clean, name: name || "segmento" })}`}
          className="text-sm text-emerald-800 underline sm:col-span-2">⬇ Exportar CSV ({result?.count ?? "…"} filas: solo ID, nombre de pila, email y zona favorita)</a>
      </form>
    </div>
  );
}
