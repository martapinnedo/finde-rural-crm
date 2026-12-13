import { stageLabel } from "@/lib/supabase";

export function ConsentBadge({ ok }: { ok: boolean }) {
  return ok ? (
    <span className="inline-flex items-center gap-1 rounded-full bg-emerald-50 px-2 py-0.5 text-xs font-medium text-emerald-700 ring-1 ring-emerald-600/20">
      <span className="h-1.5 w-1.5 rounded-full bg-emerald-500" />Email consent
    </span>
  ) : (
    <span className="inline-flex items-center gap-1 rounded-full bg-rose-50 px-2 py-0.5 text-xs font-medium text-rose-700 ring-1 ring-rose-600/20">
      <span className="h-1.5 w-1.5 rounded-full bg-rose-500" />No consent
    </span>
  );
}

const stageColors: Record<string, string> = {
  prospecto: "bg-sky-50 text-sky-700 ring-sky-600/20",
  cliente: "bg-amber-50 text-amber-700 ring-amber-600/20",
  repetidor: "bg-emerald-50 text-emerald-700 ring-emerald-600/20",
  dormido: "bg-stone-100 text-stone-600 ring-stone-500/20",
};

export function StageBadge({ stage }: { stage: string }) {
  return (
    <span className={`rounded-full px-2 py-0.5 text-xs font-medium ring-1 ${stageColors[stage] ?? "bg-stone-100"}`}>
      {stageLabel[stage] ?? stage}
    </span>
  );
}

export function PageHeader({ title, children }: { title: string; children?: React.ReactNode }) {
  return (
    <div className="mb-6">
      <h1 className="text-2xl font-semibold tracking-tight text-stone-900">{title}</h1>
      {children && <div className="mt-1 max-w-3xl text-sm leading-relaxed text-stone-600">{children}</div>}
    </div>
  );
}

export function Card({ title, children, className = "" }: { title?: React.ReactNode; children: React.ReactNode; className?: string }) {
  return (
    <section className={`rounded-xl border border-stone-200 bg-white p-5 shadow-sm ${className}`}>
      {title && <h2 className="mb-3 text-sm font-semibold uppercase tracking-wide text-stone-500">{title}</h2>}
      {children}
    </section>
  );
}

export const methodLabel: Record<string, string> = {
  email_exact: "Pass 1 · exact email",
  phone_exact: "Pass 2 · exact mobile",
  new_contact_in_review: "Pass 4 · in review (not merged)",
  new_contact: "Pass 5 · no match, new contact",
};
