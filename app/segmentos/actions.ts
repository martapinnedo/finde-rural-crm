"use server";

import { redirect } from "next/navigation";
import { db, type Criteria } from "@/lib/supabase";

type Row = { contact_id: number; nombre: string | null; zona_favorita: string | null; num_reservas: number; gasto_total: number; ultima_reserva: string | null; lifecycle_stage: string };

// Recuento en vivo + muestra. El filtro de consentimiento esta dentro de la funcion SQL, no aqui.
export async function previewSegment(criteria: Criteria) {
  const supabase = db();
  const [{ data: count, error }, { data: sample }] = await Promise.all([
    supabase.rpc("segment_count", { criteria }),
    supabase.rpc("segment_members", { criteria }).select("contact_id, nombre, zona_favorita, num_reservas, gasto_total, ultima_reserva, lifecycle_stage").limit(10),
  ]);
  if (error) throw new Error(error.message);
  return { count: Number(count ?? 0), sample: (Array.isArray(sample) ? sample : []) as Row[] };
}

// Guardar un segmento guarda la REGLA, no la lista de personas.
export async function saveSegment(formData: FormData) {
  const name = String(formData.get("name") ?? "").trim();
  const description = String(formData.get("description") ?? "").trim();
  const criteria = JSON.parse(String(formData.get("criteria") ?? "{}"));
  if (!name) throw new Error("El segmento necesita un nombre");
  const { data, error } = await db().from("segment").insert({ name, description, criteria }).select("segment_id").single();
  if (error) throw new Error(error.message);
  redirect(`/segmentos?id=${data.segment_id}`);
}
