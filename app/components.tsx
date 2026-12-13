export function ConsentBadge({ ok }: { ok: boolean }) {
  return ok ? (
    <span className="rounded-full bg-emerald-100 px-2 py-0.5 text-xs font-medium text-emerald-800">✓ Acepta email</span>
  ) : (
    <span className="rounded-full bg-red-100 px-2 py-0.5 text-xs font-medium text-red-800">✕ Sin consentimiento</span>
  );
}

const stageColors: Record<string, string> = {
  prospecto: "bg-sky-100 text-sky-800",
  cliente: "bg-amber-100 text-amber-800",
  repetidor: "bg-emerald-100 text-emerald-800",
  dormido: "bg-stone-200 text-stone-700",
};

export function StageBadge({ stage }: { stage: string }) {
  return <span className={`rounded-full px-2 py-0.5 text-xs font-medium ${stageColors[stage] ?? "bg-stone-100"}`}>{stage}</span>;
}

export const methodLabel: Record<string, string> = {
  email_exact: "Pasada 1 · email exacto",
  phone_exact: "Pasada 2 · móvil exacto",
  new_contact_in_review: "Pasada 4 · en revisión (no fusionado)",
  new_contact: "Pasada 5 · sin coincidencia, contacto nuevo",
};
