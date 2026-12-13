-- =====================================================================
-- Finde Rural · CRM · Esquema
-- Ejecutar en Supabase > SQL Editor (en orden: 01, 02, 03).
-- Todos los datos son inventados.
-- =====================================================================

-- ---------- 1. FUENTES, tal como llegan (nunca se limpian aqui) ----------
-- Todas las columnas son texto: guardamos exactamente lo que llego.
-- raw_id es nuestro numero de fila de carga; el id de la fuente puede repetirse
-- (hay filas duplicadas exactas y queremos poder contarlas).

create table if not exists source_web (
  raw_id                bigserial primary key,
  reserva_id            text,
  nombre                text,
  email                 text,
  telefono              text,
  ciudad                text,
  casa_codigo           text,
  fecha_reserva         text,   -- yyyy-mm-dd
  fecha_llegada         text,
  noches                text,
  personas              text,
  importe_eur           text,
  acepta_comunicaciones text,   -- 'si' / 'no'
  loaded_at             timestamptz default now()
);

create table if not exists source_telefono (
  raw_id          bigserial primary key,
  id_llamada      text,
  nombre_cliente  text,
  movil           text,
  ciudad          text,
  casa_codigo     text,
  fecha_reserva   text,         -- dd/mm/yyyy
  fecha_llegada   text,
  noches          text,
  personas        text,
  importe_eur     text,
  loaded_at       timestamptz default now()
);

create table if not exists source_newsletter (
  raw_id          bigserial primary key,
  suscripcion_id  text,
  email           text,
  zona_interes    text,
  fecha_alta      text,
  estado          text,         -- 'alta' / 'baja'
  fecha_baja      text,
  loaded_at       timestamptz default now()
);

-- ---------- 2. CAPA DEL NEGOCIO: las casas y su zona ----------
create table if not exists casa (
  casa_codigo text primary key,
  nombre      text not null,
  zona        text not null
);

-- ---------- 3. LA PERSONA (registro dorado) ----------
-- contact_id lo genera el CRM. Nunca es el email ni el telefono.
create table if not exists contact (
  contact_id        bigserial primary key,
  email_norm        text unique,              -- email normalizado (atributo para encontrar, no la clave)
  phone_norm        text,                     -- movil normalizado, 9 digitos
  nombre            text,                     -- nombre para mostrar (el original mas reciente)
  nombre_norm       text,                     -- solo para comparar
  ciudad            text,
  lifecycle_stage   text not null default 'prospecto',  -- prospecto | cliente | repetidor | dormido
  consent_email     boolean not null default false,
  consent_source    text,
  consent_date      date,
  merged_into       bigint references contact(contact_id),  -- si se fusiono: apunta al superviviente
  merged_at         timestamptz,
  merge_method      text,
  created_at        timestamptz default now()
);
create index if not exists contact_phone_idx on contact(phone_norm);
create index if not exists contact_merged_idx on contact(merged_into);

-- ---------- 4. TABLA DE ENLACE: que fila de que fuente es que persona, y por que ----------
create table if not exists contact_source_link (
  link_id        bigserial primary key,
  contact_id     bigint not null references contact(contact_id),
  source_name    text not null,            -- 'web' | 'telefono' | 'newsletter'
  source_row_id  bigint not null,          -- raw_id de la tabla de origen
  source_record  text,                     -- id que trae la fuente (W-10001, T-5001, N-0001)
  match_pass     int  not null,            -- pasada que lo resolvio (1..5)
  match_method   text not null,            -- email_exact | phone_exact | new_contact
  match_score    numeric not null,
  linked_at      timestamptz default now(),
  unique (source_name, source_row_id)      -- una fila de origen -> como mucho una persona
);
create index if not exists link_contact_idx on contact_source_link(contact_id);

-- ---------- 5. COLA DE REVISION (pasada 4): NO se fusiona, lo decide una persona ----------
create table if not exists review_queue (
  review_id       bigserial primary key,
  contact_id      bigint not null references contact(contact_id),
  candidate_id    bigint not null references contact(contact_id),
  reason          text not null,
  match_score     numeric not null,
  status          text not null default 'pendiente',
  created_at      timestamptz default now(),
  unique (contact_id, candidate_id)
);

-- ---------- 6. INTERACCIONES: todo lo que hizo la persona ----------
create table if not exists interaction (
  interaction_id  bigserial primary key,
  contact_id      bigint not null references contact(contact_id),
  occurred_at     timestamptz not null,
  type            text not null,           -- reserva | alta_newsletter | baja_newsletter
  amount_eur      numeric,
  channel         text,                    -- web | telefono | email
  source_name     text not null,
  source_record   text not null,
  casa_codigo     text,
  zona            text,
  noches          int,
  personas        int,
  unique (source_name, source_record, type) -- una reserva duplicada no cuenta dos veces
);
create index if not exists interaction_contact_idx on interaction(contact_id);

-- ---------- 7. SEGMENTOS: se guarda la REGLA (json), no la lista ----------
create table if not exists segment (
  segment_id   bigserial primary key,
  name         text not null,
  description  text,
  criteria     jsonb not null,
  created_at   timestamptz default now()
);

-- ---------- 8. Registro de ejecuciones de la resolucion de identidad ----------
create table if not exists resolution_run (
  run_id      bigserial primary key,
  ran_at      timestamptz default now(),
  counts      jsonb not null
);

-- ---------- Seguridad ----------
-- RLS activado y SIN politicas: nadie puede leer con la clave publica (anon).
-- La app lee y escribe solo desde el servidor con la service role key.
alter table source_web           enable row level security;
alter table source_telefono      enable row level security;
alter table source_newsletter    enable row level security;
alter table casa                 enable row level security;
alter table contact              enable row level security;
alter table contact_source_link  enable row level security;
alter table review_queue         enable row level security;
alter table interaction          enable row level security;
alter table segment              enable row level security;
alter table resolution_run       enable row level security;

-- Permisos para la app (en proyectos nuevos de Supabase las tablas no se exponen solas)
grant usage on schema public to service_role;
grant all on all tables in schema public to service_role;
grant all on all sequences in schema public to service_role;
alter default privileges in schema public grant all on tables to service_role;
alter default privileges in schema public grant all on sequences to service_role;
alter default privileges in schema public grant execute on functions to service_role;
