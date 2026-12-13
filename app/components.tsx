import { stageLabel } from "@/lib/supabase";

export function ConsentBadge({ ok }: { ok: boolean }) {
  return ok ? (
    <span className="inline-flex items-center gap-1.5 rounded-full bg-emerald-50 px-2.5 py-0.5 text-xs font-medium text-emerald-800 ring-1 ring-emerald-700/15">
      <span className="h-1.5 w-1.5 rounded-full bg-emerald-600" />Email consent
    </span>
  ) : (
    <span className="inline-flex items-center gap-1.5 rounded-full bg-rose-50 px-2.5 py-0.5 text-xs font-medium text-rose-800 ring-1 ring-rose-700/15">
      <span className="h-1.5 w-1.5 rounded-full bg-rose-500" />No consent
    </span>
  );
}

const stageColors: Record<string, string> = {
  prospecto: "bg-sky-50 text-sky-800 ring-sky-700/15",
  cliente: "bg-amber-50 text-amber-800 ring-amber-700/15",
  repetidor: "bg-emerald-50 text-emerald-800 ring-emerald-700/15",
  dormido: "bg-stone-100 text-stone-600 ring-stone-500/15",
};

export function StageBadge({ stage }: { stage: string }) {
  return (
    <span className={`rounded-full px-2.5 py-0.5 text-xs font-medium ring-1 ${stageColors[stage] ?? "bg-stone-100"}`}>
      {stageLabel[stage] ?? stage}
    </span>
  );
}

export function PageHeader({ eyebrow, title, children }: { eyebrow?: string; title: string; children?: React.ReactNode }) {
  return (
    <div className="mb-8">
      {eyebrow && <div className="mb-2 text-xs font-semibold uppercase tracking-[0.18em] text-emerald-700">{eyebrow}</div>}
      <h1 className="text-4xl text-stone-900">{title}</h1>
      {children && <div className="mt-3 max-w-3xl leading-relaxed text-stone-600">{children}</div>}
    </div>
  );
}

export function Card({ title, children, className = "" }: { title?: React.ReactNode; children: React.ReactNode; className?: string }) {
  return (
    <section className={`rounded-2xl border border-stone-200/80 bg-white p-6 shadow-[0_1px_2px_rgba(28,25,23,0.04)] ${className}`}>
      {title && <h2 className="mb-4 text-[11px] font-semibold uppercase tracking-[0.16em] text-stone-500">{title}</h2>}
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
