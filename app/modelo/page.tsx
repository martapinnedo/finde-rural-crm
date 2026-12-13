import { Card, PageHeader } from "@/app/components";

const box = "rounded-xl border bg-white p-4 text-sm";
function Table({ name, desc, fields, tone = "stone" }: { name: string; desc: string; fields: string[]; tone?: "stone" | "green" | "sky" | "amber" }) {
  const tones = {
    stone: "border-stone-200",
    green: "border-emerald-700/40 ring-4 ring-emerald-700/5",
    sky: "border-sky-700/25",
    amber: "border-amber-700/25",
  };
  return (
    <div className={`${box} ${tones[tone]}`}>
      <div className="font-mono text-[13px] font-semibold text-stone-900">{name}</div>
      <div className="mb-2 text-xs text-stone-500">{desc}</div>
      <ul className="space-y-0.5 font-mono text-[11.5px] text-stone-600">
        {fields.map((f) => <li key={f} className={f.startsWith("PK") ? "font-semibold text-emerald-800" : f.startsWith("FK") ? "text-sky-800" : ""}>{f}</li>)}
      </ul>
    </div>
  );
}

const Arrow = ({ label }: { label: string }) => (
  <div className="flex flex-col items-center justify-center px-1 py-2 text-[11px] text-stone-500">
    <span className="hidden lg:block">——→</span><span className="lg:hidden">↓</span>
    <span>{label}</span>
  </div>
);

export default function DataModel() {
  return (
    <div className="space-y-6">
      <PageHeader eyebrow="One page" title="Data model">
        Three kinds of table: the raw <b>sources</b>, exactly as they arrived; the <b>person</b>, one row per human with an
        ID minted by the CRM; and the <b>things that happen</b>. Between sources and person sits the <b>link table</b>, which
        records which row became which person and by which rule.
      </PageHeader>

      <Card title="Tables and relationships">
        <div className="grid items-center gap-2 lg:grid-cols-[1fr_auto_1fr_auto_1fr_auto_1fr]">
          <div className="space-y-2">
            <Table name="source_web" desc="one web booking, as it arrived" fields={["PK raw_id", "reserva_id", "nombre, email, telefono", "ciudad, casa_codigo", "fecha_reserva (yyyy-mm-dd)", "importe_eur", "acepta_comunicaciones"]} />
            <Table name="source_telefono" desc="one phone booking · NO email" fields={["PK raw_id", "id_llamada", "nombre_cliente, movil", "fecha (dd/mm/yyyy)", "importe_eur"]} />
            <Table name="source_newsletter" desc="one sign-up · email only" fields={["PK raw_id", "suscripcion_id", "email, zona_interes", "estado (alta/baja)"]} />
          </div>
          <Arrow label="1 row → ≤ 1 person" />
          <Table tone="sky" name="contact_source_link" desc="which source row is which person, and why" fields={["PK link_id", "FK contact_id", "source_name, source_row_id", "match_pass (1–5)", "match_method", "match_score"]} />
          <Arrow label="many → 1" />
          <Table tone="green" name="contact" desc="one person · customer or prospect" fields={["PK contact_id (minted by CRM)", "email_norm, phone_norm", "nombre, ciudad", "lifecycle_stage", "consent_email, consent_date", "FK merged_into → contact"]} />
          <Arrow label="1 → many" />
          <div className="space-y-2">
            <Table name="interaction" desc="one thing that happened" fields={["PK interaction_id", "FK contact_id", "occurred_at, type", "amount_eur, channel", "casa_codigo, zona"]} />
            <Table tone="amber" name="review_queue" desc="pass-4 doubts, never auto-merged" fields={["PK review_id", "FK contact_id", "FK candidate_id", "reason, status"]} />
            <Table name="segment" desc="an audience saved as a rule" fields={["PK segment_id", "name", "criteria (JSON)"]} />
          </div>
        </div>
      </Card>

      <div className="grid gap-4 md:grid-cols-2">
        <Card title="Said out loud">
          <ul className="space-y-2 text-sm leading-relaxed text-stone-700">
            <li>One contact has <b>many</b> interactions; one interaction belongs to <b>exactly one</b> contact.</li>
            <li>One contact has <b>many</b> source links; one source row resolves to <b>at most one</b> contact.</li>
            <li>The sources <b>never</b> point at a contact directly: only through the link table, because linking is a decision and decisions get recorded.</li>
            <li>A merged contact is not deleted: <code className="rounded bg-stone-100 px-1">merged_into</code> points at the survivor, so old IDs still resolve and the merge can be undone.</li>
          </ul>
        </Card>
        <Card title="Business layer · derived, never typed in">
          <ul className="space-y-2 text-sm leading-relaxed text-stone-700">
            <li><b>casa</b> table: each cottage and its mountain area.</li>
            <li><b>Favourite area</b>: the area a person books most. Drives the &quot;new cottage in your area&quot; emails.</li>
            <li><b>Recency, frequency, value</b>: last booking, number of bookings, total spend.</li>
            <li><b>Lifecycle</b>: Prospect (0 bookings) · Customer (1) · Repeat (2+) · Lapsed (no booking in 18 months).</li>
          </ul>
        </Card>
      </div>
    </div>
  );
}
