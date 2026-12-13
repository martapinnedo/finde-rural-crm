import { createClient } from "@supabase/supabase-js";

// Solo se usa en codigo de servidor (Server Components, Server Actions, Route Handlers).
// La service role key NUNCA llega al navegador: no lleva el prefijo NEXT_PUBLIC_.
export function db() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !key) {
    throw new Error(
      "Faltan NEXT_PUBLIC_SUPABASE_URL o SUPABASE_SERVICE_ROLE_KEY en las variables de entorno",
    );
  }
  return createClient(url, key, { auth: { persistSession: false } });
}

export const eur = (n: number | null | undefined) =>
  n == null ? "—" : Number(n).toLocaleString("es-ES", { style: "currency", currency: "EUR" });

export const fecha = (d: string | null | undefined) =>
  d ? new Date(d).toLocaleDateString("es-ES", { day: "2-digit", month: "short", year: "numeric" }) : "—";

export const pct = (n: number, total: number) =>
  total ? `${((n / total) * 100).toFixed(1).replace(".", ",")} %` : "—";

export type Criteria = {
  lifecycle?: string[];
  zona_favorita?: string;
  fuente_origen?: string;
  min_reservas?: number | string;
  max_reservas?: number | string;
  min_gasto?: number | string;
  sin_reserva_hace_meses?: number | string;
  reserva_en_ultimos_meses?: number | string;
  top_decil_valor?: boolean;
};
