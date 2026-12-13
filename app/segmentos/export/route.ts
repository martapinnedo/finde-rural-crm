import { db } from "@/lib/supabase";

export const dynamic = "force-dynamic";

// Exporta SOLO lo que una campana de email necesita. Ni movil, ni gasto, ni ciudad:
// si no hace falta para enviar, no sale del CRM.
export async function GET(req: Request) {
  const url = new URL(req.url);
  let criteria = {};
  try {
    criteria = JSON.parse(url.searchParams.get("criteria") ?? "{}");
  } catch {
    return new Response("criterios no validos", { status: 400 });
  }
  const { data, error } = await db().rpc("segment_members", { criteria }).select("contact_id, nombre, email_norm, zona_favorita");
  if (error) return new Response(error.message, { status: 500 });
  const esc = (v: unknown) => `"${String(v ?? "").replace(/"/g, '""')}"`;
  const nombrePila = (n: string | null) => (n ?? "").split(" ")[0];
  const lines = ["contact_id,nombre_pila,email,zona_favorita"];
  for (const r of (Array.isArray(data) ? data : [])) lines.push([r.contact_id, nombrePila(r.nombre), r.email_norm, r.zona_favorita].map(esc).join(","));
  const name = (url.searchParams.get("name") ?? "segmento").replace(/[^a-z0-9_-]/gi, "_");
  return new Response(lines.join("\n") + "\n", {
    headers: {
      "Content-Type": "text/csv; charset=utf-8",
      "Content-Disposition": `attachment; filename="${name}.csv"`,
    },
  });
}
