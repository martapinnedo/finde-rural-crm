import { createClient } from "@supabase/supabase-js";

// Server-only: used in Server Components, Server Actions and Route Handlers.
// The service role key never reaches the browser (no NEXT_PUBLIC_ prefix).
export function db() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !key) {
    throw new Error("Missing NEXT_PUBLIC_SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY");
  }
  return createClient(url, key, { auth: { persistSession: false } });
}

export const eur = (n: number | null | undefined) =>
  n == null ? "—" : Number(n).toLocaleString("en-GB", { style: "currency", currency: "EUR" });

export const date = (d: string | null | undefined) =>
  d ? new Date(d).toLocaleDateString("en-GB", { day: "2-digit", month: "short", year: "numeric" }) : "—";

export const pct = (n: number, total: number) => (total ? `${((n / total) * 100).toFixed(1)}%` : "—");

export const stageLabel: Record<string, string> = {
  prospecto: "Prospect",
  cliente: "Customer",
  repetidor: "Repeat",
  dormido: "Lapsed",
};

export const sourceLabel: Record<string, string> = {
  web: "Web booking",
  telefono: "Phone / WhatsApp",
  newsletter: "Newsletter",
};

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
