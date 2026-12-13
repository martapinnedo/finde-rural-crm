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
-- =====================================================================
-- Finde Rural · Carga de datos (generado por scripts/build_seed_sql.py)
-- Las filas se cargan EXACTAMENTE como estan en los CSV de /data.
-- =====================================================================

truncate source_web, source_telefono, source_newsletter restart identity;

insert into casa (casa_codigo, nombre, zona) values
  ('GRE-01', 'El Pajar de Gredos', 'Sierra de Gredos'),
  ('GRE-02', 'Casa del Tormes', 'Sierra de Gredos'),
  ('GUA-01', 'La Cabaña del Puerto', 'Sierra de Guadarrama'),
  ('GUA-02', 'Casona de Rascafría', 'Sierra de Guadarrama'),
  ('GUA-03', 'El Mirador de Peñalara', 'Sierra de Guadarrama'),
  ('VER-01', 'La Garganta', 'La Vera'),
  ('VER-02', 'Casa de los Cerezos', 'La Vera'),
  ('RIA-01', 'La Pizarra Negra', 'Sierra de Ayllón'),
  ('RIA-02', 'El Hayedo', 'Sierra de Ayllón'),
  ('CAZ-01', 'Cortijo del Guadalquivir', 'Sierra de Cazorla'),
  ('PIC-01', 'Casa de la Braña', 'Picos de Europa'),
  ('PIC-02', 'El Hórreo', 'Picos de Europa')
on conflict (casa_codigo) do update set nombre = excluded.nombre, zona = excluded.zona;

-- reservas_web.csv: 471 filas
insert into source_web (reserva_id, nombre, email, telefono, ciudad, casa_codigo, fecha_reserva, fecha_llegada, noches, personas, importe_eur, acepta_comunicaciones) values
  ('W-10376', 'Nerea Rodríguez Núñez', 'nerea.rodriguez@example.net', '+34 639 439 491', 'Segovia', 'VER-02', '2025-04-30', '2025-05-05', '2', '6', '323.32', 'no'),
  ('W-10398', 'Irene Alonso Vázquez', 'irene.alonso63@example.org', '+34 693 529 750', 'Getafe', 'PIC-02', '2025-09-29', '2025-10-15', '1', '2', '108.95', 'no'),
  ('W-10411', 'Rubén Medina Gil', 'RUBEN.MEDINA55@EXAMPLE.NET', '638 64 82 37', 'Alcalá de Henares', 'GUA-02', '2025-09-12', '2025-10-06', '2', '2', '228.82', 'si'),
  ('W-10305', '  Rubén  Castro Martínez', 'RUBEN.CASTRO@EXAMPLE.ORG', '603613873', 'Valladolid', 'GUA-02', '2024-05-20', '2024-06-11', '2', '4', '231.77', 'si'),
  ('W-10195', 'Manuel Morales Rodríguez', 'MANUEL.MORALES@EXAMPLE.NET', '679299239', 'Alcalá de Henares', 'PIC-02', '2024-06-29', '2024-08-06', '1', '6', '183.95', 'no'),
  ('W-10324', 'Nerea Sánchez Torres', 'NEREA.SANCHEZ55@EXAMPLE.NET', '+34 677 333 743', 'Getafe', 'PIC-02', '2023-09-07', '2023-09-26', '2', '2', '214.64', 'no'),
  ('W-10325', 'Nerea Sánchez Torres', '  nerea.sanchez55@example.net ', '677 33 37 43', 'Getafe', 'PIC-02', '2024-03-16', '2024-04-12', '2', '4', '299.93', 'no'),
  ('W-10197', 'Daniel Morales Torres', 'daniel.morales13@example.org', '0034648506635', 'Alcalá de Henares', 'CAZ-01', '2026-03-19', '2026-03-31', '3', '6', '462.78', 'si'),
  ('W-10024', 'Lucas Ruiz Álvarez', '  lucas.ruiz@example.net ', '0034676472587', 'Valladolid', 'VER-01', '2025-12-07', '2025-12-20', '2', '2', '215.30', 'no'),
  ('W-10089', 'Álvaro Romero Domínguez', 'alvaro.romero@example.net', '0034621283576', 'Valladolid', 'GUA-02', '2024-03-26', '2024-04-30', '1', '2', '102.83', 'no'),
  ('W-10154', 'Paula Sánchez López', 'PAULA.SANCHEZ48@EXAMPLE.COM', '660278046', 'Salamanca', 'VER-01', '2024-03-13', '2024-03-22', '2', '4', '284.58', 'si'),
  ('W-10248', 'Carla Jiménez Molina', 'Carla.jimenez12@example.net', '+34 638 312 947', 'Madrid', 'RIA-01', '2025-06-01', '2025-07-07', '2', '2', '190.49', 'no'),
  ('W-10239', '  Pablo  Núñez Martín', 'Pablo.nunez90@example.net', '684427820', 'Salamanca', 'PIC-02', '2023-08-11', '2023-09-12', '3', '2', '320.95', 'si'),
  ('W-10151', 'Mateo Núñez Castro', 'mateo.nunez14@example.com', '619 88 90 42', 'Valladolid', 'VER-02', '2025-06-27', '2025-07-30', '3', '2', '339.90', 'si'),
  ('W-10348', 'Iván Garrido Iglesias', 'IVAN.GARRIDO97@EXAMPLE.COM', '+34 652 225 043', 'Getafe', 'GRE-01', '2024-05-12', '2024-05-19', '2', '4', '288.05', 'no'),
  ('W-10031', 'Daniela Díaz Moreno', 'DANIELA.DIAZ21@EXAMPLE.NET', '617-56-82-05', 'Madrid', 'GUA-01', '2024-08-23', '2024-09-09', '2', '4', '288.83', 'no'),
  ('W-10439', 'Mateo Sanz Serrano', 'mateo.sanzx93@example.org', '+34 603 074 899', 'Salamanca', 'RIA-01', '2023-10-14', '2023-10-29', '2', '2', '188.16', 'si'),
  ('W-10208', 'Mateo Serrano Hernández', 'mateo.serrano13@example.net', '678 27 60 82', 'Ávila', 'VER-01', '2024-10-23', '2024-11-07', '1', '2', '97.97', 'no'),
  ('W-10313', 'María Romero', '', '+34 604 172 614', 'Madrid', 'RIA-02', '2025-11-06', '2025-12-10', '3', '2', '303.06', 'no'),
  ('W-10025', '  Lucas  Ruiz Álvarez', 'lucas.ruiz@example.net', '676-47-25-87', 'Valladolid', 'GRE-02', '2024-03-18', '2024-04-09', '2', '4', '314.60', 'no'),
  ('W-10286', 'Noa Gómez Blanco', 'noa.gomez16@example.net', '0034674514351', 'Madrid', 'RIA-02', '2024-08-14', '2024-09-23', '1', '4', '128.38', 'si'),
  ('W-10213', 'David López Morales', 'david.lopez44@example.com', '612433516', 'Madrid', 'GRE-02', '2025-08-16', '2025-09-06', '2', '2', '170.64', 'no'),
  ('W-10384', 'María Hernández Gutiérrez', 'maria.hernandez61@example.com', '0034676415249', 'Madrid', 'RIA-02', '2024-08-01', '2024-09-10', '2', '4', '252.40', 'no'),
  ('W-10085', 'Emma Navarro', 'EMMA.NAVARRO91@EXAMPLE.ORG', '680 70 01 59', 'Guadalajara', 'VER-01', '2023-09-15', '2023-09-29', '2', '2', '170.42', 'si'),
  ('W-10199', 'Diego Martín Navarro', 'DIEGO.MARTIN@EXAMPLE.ORG', '673-48-12-41', 'Salamanca', 'RIA-02', '2024-09-24', '2024-10-23', '2', '2', '196.25', 'si'),
  ('W-10444', 'Óscar Castro', 'OSCAR.CASTRO@EXAMPLE.ORG', '640 14 86 12', 'Madrid', 'CAZ-01', '2025-12-02', '2025-12-26', '1', '4', '157.54', 'si'),
  ('W-10260', 'Martín Alonso Álvarez', 'martin.alonso@example.com', '+34 661 515 753', 'Getafe', 'VER-02', '2024-05-10', '2024-06-05', '3', '4', '456.50', 'si'),
  ('W-10128', '  Noa  Vázquez Rodríguez', 'Noa.vazquez@example.org', '611136179', 'Segovia', 'PIC-02', '2023-08-07', '2023-08-24', '3', '2', '291.12', 'si'),
  ('W-10410', '  Rubén  Medina Gil', 'RUBEN.MEDINA55@EXAMPLE.NET', '638-64-82-37', 'Alcalá de Henares', 'GUA-01', '2025-08-02', '2025-09-08', '1', '4', '149.29', 'si'),
  ('W-10157', 'Emma Romero Iglesias', 'EMMA.ROMERO62@EXAMPLE.NET', '0034629601796', 'Segovia', 'GUA-03', '2024-02-18', '2024-03-03', '2', '4', '267.99', 'si'),
  ('W-10210', '  Elena  Gómez', 'Elena.gomez@example.org', '0034665501351', 'Getafe', 'PIC-02', '2026-01-09', '2026-02-15', '2', '6', '337.16', 'no'),
  ('W-10269', 'Álvaro Núñez Martínez', 'ALVARO.NUNEZ25@EXAMPLE.NET', '+34 630 747 776', 'Getafe', 'PIC-02', '2024-01-31', '2024-02-10', '1', '4', '157.70', 'si'),
  ('W-10389', 'Hugo Marín Rubio', 'Hugo.marin@example.com', '690452931', 'Getafe', 'GRE-02', '2026-11-21', '2026-11-26', '1', '4', '120.38', 'si'),
  ('W-10177', 'Alba Hernández Sanz', '  alba.hernandez@example.org ', '624-64-66-86', 'Getafe', 'RIA-01', '2026-10-21', '2026-11-08', '2', '4', '285.69', 'no'),
  ('W-10327', 'Marta Rubio Pérez', '', '+34 632 168 707', 'Alcalá de Henares', 'VER-02', '2024-08-22', '2024-09-12', '2', '2', '170.45', 'no'),
  ('W-10204', '  Inés  Gómez', 'Ines.gomez@example.net', '683-70-95-06', 'Madrid', 'GRE-02', '2024-06-24', '2024-07-28', '2', '2', '225.28', 'si'),
  ('W-10317', 'Julia Delgado Ortega', 'julia.delgado@example.org', '0034658938329', 'Guadalajara', 'CAZ-01', '2024-03-04', '2024-04-12', '3', '6', '604.55', 'si'),
  ('W-10012', 'Rubén Molina Delgado', 'RUBEN.MOLINA@EXAMPLE.ORG', '0034653477876', 'Valladolid', 'RIA-02', '2024-05-24', '2024-06-07', '2', '2', '212.26', 'no'),
  ('W-10145', 'Valeria Garrido Torres', 'valeria.garrido97@example.net', '669 79 61 56', 'Toledo', 'RIA-01', '2024-05-25', '2024-06-05', '2', '6', '359.13', 'no'),
  ('W-10355', 'Paula García', 'paula.garcia56@example.org', '0034602320930', 'Madrid', 'CAZ-01', '2024-03-12', '2024-03-30', '2', '4', '233.62', 'si'),
  ('W-10132', 'Emma Blanco Molina', 'Emma.blanco57@example.com', '686-21-07-61', 'Madrid', 'GUA-02', '2024-11-02', '2024-11-24', '2', '2', '219.12', 'si'),
  ('W-10127', 'Mateo Muñoz', 'mateo.munoz80@example.org', '665-01-33-27', 'Salamanca', 'RIA-02', '2024-01-03', '2024-02-10', '2', '4', '296.77', 'no'),
  ('W-10158', 'María Alonso Sánchez', '  maria.alonso@example.net ', '0034663478923', 'Madrid', 'RIA-02', '2024-04-17', '2024-05-01', '2', '4', '303.47', 'si'),
  ('W-10304', 'Andrea Álvarez Alonso', 'Andrea.alvarez@example.net', '644-51-99-55', 'Valladolid', 'RIA-01', '2024-04-06', '2024-05-16', '3', '2', '314.70', 'si'),
  ('W-10170', 'Sergio Suárez Suárez', 'sergio.suarez82@example.org', '+34 660 553 848', 'Guadalajara', 'GRE-02', '2026-03-20', '2026-04-05', '2', '2', '207.75', 'si'),
  ('W-10039', '  Óscar  González', 'oscar.gonzalez88@example.org', '693-97-61-58', 'Alcalá de Henares', 'RIA-02', '2026-02-16', '2026-03-04', '2', '4', '247.03', 'si'),
  ('W-10073', 'Lucía Morales Vázquez', 'LUCIA.MORALES@EXAMPLE.ORG', '673-54-86-43', 'Getafe', 'VER-01', '2026-11-23', '2026-12-09', '2', '2', '165.71', 'si'),
  ('W-10352', '  Sofía  González', 'sofia.gonzalez69@example.net', '0034629775748', 'Madrid', 'VER-01', '2024-05-10', '2024-06-15', '2', '2', '191.03', 'si'),
  ('W-10291', '  Nerea  Vázquez Gómez', 'Nerea.vazquez2@example.com', '677-13-27-44', 'Segovia', 'VER-01', '2025-03-09', '2025-04-16', '1', '4', '141.62', 'si'),
  ('W-10036', 'Paula García Ramírez', 'Paula.garcia13@example.org', '660013041', 'Getafe', 'GUA-01', '2025-01-31', '2025-02-08', '2', '4', '288.94', 'si'),
  ('W-10427', 'María Gutiérrez Fernández', 'MARIA.GUTIERREZ11@EXAMPLE.ORG', '0034674448607', 'Alcalá de Henares', 'CAZ-01', '2025-04-24', '2025-05-07', '3', '4', '372.23', 'no'),
  ('W-10096', 'Daniel Muñoz Ortega', 'Daniel.munoz@example.net', '+34 660 739 273', 'Alcalá de Henares', 'VER-01', '2025-06-28', '2025-07-07', '2', '4', '283.92', 'si'),
  ('W-10003', 'Óscar Martínez Pérez', 'oscar.martinez45@example.org', '+34 617 075 364', 'Getafe', 'GUA-02', '2024-04-22', '2024-05-14', '3', '6', '498.34', 'si'),
  ('W-10274', 'Nerea Hernández', 'nerea.hernandez49@example.net', '654 61 80 75', 'Ávila', 'VER-01', '2025-08-24', '2025-08-31', '2', '2', '167.90', 'si'),
  ('W-10358', 'David Martínez', 'DAVID.MARTINEZ@EXAMPLE.COM', '676287204', 'Madrid', 'VER-02', '2025-11-25', '2025-12-31', '1', '6', '169.61', 'si'),
  ('W-10189', 'Diego Sánchez Ramírez', 'DIEGO.SANCHEZ@EXAMPLE.COM', '661146351', 'Guadalajara', 'VER-02', '2024-05-08', '2024-06-04', '1', '2', '103.78', 'si'),
  ('W-10353', 'Paula García Ortega', 'PAULA.GARCIA56@EXAMPLE.ORG', '602320930', 'Madrid', 'CAZ-01', '2026-08-18', '2026-09-21', '2', '6', '341.73', 'si'),
  ('W-10404', 'Mateo Alonso Serrano', 'mateo.alonso@example.org', '668-57-21-30', 'Madrid', 'CAZ-01', '2025-12-09', '2026-01-06', '3', '2', '290.34', 'si'),
  ('W-10035', '  Paula  García Ramírez', 'paula.garcia13@example.org', '660-01-30-41', 'Getafe', 'CAZ-01', '2026-12-02', '2026-12-24', '3', '4', '435.67', 'si'),
  ('W-10019', 'María Navarro Garrido', 'maria.navarro77@example.com', '697283792', 'Salamanca', 'PIC-01', '2025-10-06', '2025-10-12', '1', '4', '151.88', 'si'),
  ('W-10160', 'Daniela Hernández Molina', '  daniela.hernandez@example.com ', '615-61-05-91', 'Toledo', 'RIA-01', '2023-06-12', '2023-07-20', '2', '2', '202.70', 'no'),
  ('W-10283', 'Manuel Jiménez Gómez', 'manuel.jimenez6@example.org', '0034603575058', 'Salamanca', 'VER-01', '2025-09-03', '2025-09-23', '3', '4', '348.48', 'si'),
  ('W-10368', 'Daniela Pérez Romero', 'DANIELA.PEREZ@EXAMPLE.ORG', '662-03-25-88', 'Guadalajara', 'RIA-02', '2025-10-28', '2025-11-20', '2', '4', '270.89', 'no'),
  ('W-10314', 'Daniela Navarro Martín', '  daniela.navarro3@example.net ', '665-76-75-26', 'Madrid', 'GUA-01', '2025-05-12', '2025-05-24', '1', '4', '142.11', 'si'),
  ('W-10340', 'Adrián Serrano Muñoz', 'Adrian.serrano@example.net', '+34 665 351 904', 'Segovia', 'CAZ-01', '2026-03-29', '2026-04-30', '2', '4', '274.42', 'no'),
  ('W-10306', 'Alejandro Ortega', 'ALEJANDRO.ORTEGA96@EXAMPLE.ORG', '+34 678 605 183', 'Alcalá de Henares', 'VER-01', '2024-01-14', '2024-02-14', '3', '2', '306.48', 'no'),
  ('W-10396', '  Alba  Pérez', 'alba.perez@example.net', '672575509', 'Valladolid', 'PIC-01', '2023-10-07', '2023-11-03', '2', '4', '279.26', 'no'),
  ('W-10172', 'Julia Iglesias Medina', 'julia.iglesias@example.net', '+34 667 090 727', 'Madrid', 'GUA-02', '2026-04-24', '2026-05-24', '2', '2', '199.56', 'si'),
  ('W-10014', 'Daniela Blanco Ortega', 'daniela.blanco@example.net', '+34 672 671 475', 'Getafe', 'RIA-01', '2023-04-06', '2023-04-14', '2', '2', '226.83', 'no'),
  ('W-10126', 'Javier Ortega Alonso', 'javier.ortega54@example.org', '+34 698 556 830', 'Ávila', 'GRE-02', '2026-09-19', '2026-10-21', '2', '4', '315.52', 'no'),
  ('W-10387', 'Leo Torres Ramos', 'leo.torres@example.org', '0034600110875', 'Madrid', 'RIA-01', '2026-09-22', '2026-09-28', '1', '4', '140.43', 'si'),
  ('W-10421', 'Claudia Medina', 'claudia.medina54@example.net', '+34 605 548 958', 'Madrid', 'PIC-01', '2024-01-02', '2024-01-27', '3', '2', '301.60', 'no'),
  ('W-10214', 'Alejandro Castro', 'alejandro.castro@example.com', '654316103', 'Madrid', 'PIC-01', '2024-10-25', '2024-11-01', '2', '6', '368.25', 'si'),
  ('W-10182', 'Alba Muñoz Navarro', 'Alba.munoz73@example.org', '653494042', 'Salamanca', 'RIA-01', '2024-02-16', '2024-03-14', '3', '4', '439.22', 'si'),
  ('W-10148', 'Javier Fernández Pérez', 'javier.fernandez@example.com', '+34 664 644 033', 'Alcalá de Henares', 'PIC-01', '2024-03-06', '2024-04-08', '2', '2', '200.97', 'si'),
  ('W-10234', '  Andrea  Rubio Serrano', 'andrea.rubio32@example', '620-98-76-95', 'Madrid', 'VER-01', '2023-10-21', '2023-11-10', '1', '6', '191.59', 'si'),
  ('W-10209', 'Noa Delgado Domínguez', 'Noa.delgado52@example.net', '607 00 22 38', 'Toledo', 'GRE-02', '2023-02-13', '2023-03-13', '2', '4', '273.34', 'no'),
  ('W-10134', 'Daniela Fernández Ramírez', 'daniela.fernandez@example.com', '661-48-83-61', 'Madrid', 'PIC-02', '2024-09-11', '2024-10-03', '2', '4', '272.56', 'si'),
  ('W-10271', 'Álvaro Núñez Martínez', 'ALVARO.NUNEZ25@EXAMPLE.NET', '0034630747776', 'Getafe', 'GRE-02', '2023-12-01', '2023-12-16', '1', '6', '188.51', 'si'),
  ('W-10161', 'Marta Castro Ortiz', 'marta.castro@example.net', '+34 681 378 522', 'Madrid', 'RIA-01', '2026-01-04', '2026-01-26', '2', '4', '266.17', 'no'),
  ('W-10365', 'Daniela Pérez Romero', 'daniela.perez@example.org', '0034662032588', 'Guadalajara', 'VER-02', '2025-06-01', '2025-06-26', '2', '4', '314.54', 'no'),
  ('W-10374', 'David Gómez Ortiz', 'DAVID.GOMEZ14@EXAMPLE.COM', '654015672', 'Ávila', 'VER-01', '2026-04-11', '2026-04-18', '2', '2', '178.27', 'si'),
  ('W-10395', '  Nerea  Sanz Ramos', '', '656-79-95-17', 'Ávila', 'RIA-01', '2023-01-11', '2023-02-01', '1', '2', '97.75', 'si'),
  ('W-10346', 'Julia Muñoz Morales', 'julia.munoz@example.org', '0034604997916', 'Alcalá de Henares', 'GUA-03', '2023-07-26', '2023-08-15', '1', '4', '133.56', 'no'),
  ('W-10459', '  Óscar  Jiménez Castro', 'OSCAR.JIMENEZX@EXAMPLE.NET', '646-31-21-27', 'Guadalajara', 'PIC-02', '2023-12-23', '2024-01-28', '2', '4', '228.80', 'si'),
  ('W-10335', '  Manuel  Sanz', 'manuel.sanz49@example.com', '667 66 69 71', 'Madrid', 'VER-02', '2025-02-16', '2025-03-28', '3', '6', '531.74', 'si'),
  ('W-10150', '  Mateo  Núñez Castro', 'mateo.nunez14@example.com', '619-88-90-42', 'Valladolid', 'GUA-02', '2024-05-01', '2024-05-15', '2', '4', '248.81', 'si'),
  ('W-10046', 'Adrián Ramírez Álvarez', 'adrian.ramirez44@example.com', '0034629128084', 'Alcalá de Henares', 'GUA-02', '2025-09-28', '2025-10-05', '2', '2', '207.49', 'no'),
  ('W-10109', 'Hugo Ruiz Suárez', 'hugo.ruiz44@example.com', '+34 612 061 769', 'Segovia', 'VER-02', '2024-02-23', '2024-03-25', '2', '2', '178.49', 'no'),
  ('W-10056', 'Lucas Morales Suárez', 'lucas.morales@example.org', '+34 688 357 951', 'Madrid', 'RIA-01', '2024-02-21', '2024-03-08', '2', '4', '280.71', 'si'),
  ('W-10316', 'Julia Delgado Ortega', 'JULIA.DELGADO@EXAMPLE.ORG', '658 93 83 29', 'Guadalajara', 'CAZ-01', '2024-03-16', '2024-04-22', '1', '6', '149.10', 'si'),
  ('W-10436', 'Claudia Ortega Ramos', '', '0034602671868', 'Getafe', 'GUA-01', '2025-01-27', '2025-02-22', '2', '6', '320.63', 'si'),
  ('W-10323', 'Inés Gómez', 'Ines.gomez32@example.org', '0034659660268', 'Toledo', 'RIA-02', '2026-06-09', '2026-06-15', '3', '2', '316.58', 'si'),
  ('W-10379', 'Paula Álvarez Morales', '  paula.alvarez@example.net ', '0034649920404', 'Segovia', 'VER-02', '2024-11-23', '2024-12-10', '1', '2', '88.48', 'no'),
  ('W-10051', 'Noa Jiménez Alonso', 'Noa.jimenez83@example.org', '0034684526309', 'Getafe', 'RIA-01', '2025-05-17', '2025-06-17', '2', '4', '256.28', 'si'),
  ('W-10414', 'Rubén Ramos López', 'Ruben.ramos22@example.net', '617 85 71 04', 'Madrid', 'VER-01', '2026-05-25', '2026-06-20', '2', '2', '169.79', 'si'),
  ('W-10458', 'Óscar Jiménez Castro', 'OSCAR.JIMENEZ87@EXAMPLE.NET', '646 31 21 27', 'Guadalajara', 'PIC-01', '2024-08-18', '2024-08-29', '1', '6', '164.37', 'si'),
  ('W-10047', 'Andrea Morales Fernández', 'andrea.morales26@example.org', '682 65 38 45', 'Madrid', 'CAZ-01', '2024-08-30', '2024-09-30', '2', '2', '220.58', 'no'),
  ('W-10131', 'Emma Blanco Molina', '  emma.blanco57@example.com ', '686 21 07 61', 'Madrid', 'CAZ-01', '2025-06-02', '2025-07-12', '1', '2', '102.60', 'si'),
  ('W-10022', 'Pablo Núñez Torres', 'PABLO.NUNEZ@EXAMPLE.ORG', '0034693186032', 'Valladolid', 'GUA-02', '2023-05-18', '2023-06-12', '2', '2', '213.92', 'si'),
  ('W-10100', 'Adrián Delgado Rodríguez', '  adrian.delgado67@example.org ', '0034636087243', 'Valladolid', 'CAZ-01', '2024-04-19', '2024-05-28', '2', '2', '216.48', 'si'),
  ('W-10115', 'Alejandro Álvarez Rodríguez', 'ALEJANDRO.ALVAREZ@EXAMPLE.ORG', '0034694260791', 'Valladolid', 'GUA-02', '2024-12-11', '2024-12-16', '1', '2', '82.74', 'si'),
  ('W-10066', 'Claudia Gómez Torres', 'claudia.gomez@example.net', '0034696775003', 'Salamanca', 'RIA-01', '2023-06-06', '2023-07-16', '2', '2', '224.16', 'si'),
  ('W-10296', 'Alba Vázquez Martín', 'Alba.vazquez51@example.net', '+34 642 651 162', 'Madrid', 'PIC-02', '2025-08-26', '2025-09-13', '2', '2', '168.93', 'no'),
  ('W-10268', 'David Vázquez', 'david.vazquez83@example.net', '+34 694 266 981', 'Toledo', 'GUA-01', '2023-06-12', '2023-06-22', '1', '2', '94.15', 'si'),
  ('W-10135', 'Daniela Fernández Ramírez', '', '0034661488361', 'Madrid', 'PIC-01', '2025-09-05', '2025-09-18', '1', '4', '142.88', 'si'),
  ('W-10282', 'Manuel Jiménez', '', '603575058', 'Salamanca', 'CAZ-01', '2026-08-17', '2026-09-20', '2', '2', '192.23', 'si'),
  ('W-10338', 'Carla Gómez Gutiérrez', 'carla.gomez@example.org', '+34 690 047 184', 'Alcalá de Henares', 'GRE-02', '2024-03-29', '2024-04-19', '3', '2', '318.29', 'si'),
  ('W-10021', 'Lucía Rodríguez', 'lucia.rodriguez@example.com', '0034654751779', 'Valladolid', 'GUA-02', '2025-09-09', '2025-10-13', '2', '4', '284.13', 'si'),
  ('W-10276', 'Emma Romero Ramos', 'EMMA.ROMERO71@EXAMPLE.COM', '641220284', 'Toledo', 'GUA-01', '2026-04-18', '2026-04-26', '1', '6', '184.00', 'si'),
  ('W-10295', 'Alba Vázquez Martín', '  alba.vazquez51@example.net ', '642 65 11 62', 'Madrid', 'GRE-02', '2025-07-14', '2025-08-22', '2', '4', '314.67', 'no'),
  ('W-10009', 'Sergio Moreno Gómez', '', '681-96-72-73', 'Madrid', 'VER-01', '2025-01-15', '2025-02-04', '2', '4', '263.19', 'si'),
  ('W-10416', 'Rubén Ramos', 'Ruben.ramos22@example.net', '617-85-71-04', 'Madrid', 'RIA-02', '2024-03-27', '2024-04-14', '2', '2', '213.77', 'si'),
  ('W-10231', 'Leo Ortega Marín', 'LEO.ORTEGA@EXAMPLE.COM', '651648078', 'Toledo', 'GUA-03', '2025-04-14', '2025-05-23', '2', '4', '260.39', 'si'),
  ('W-10311', '  María  Romero Díaz', 'maria.romero@example.com', '604 17 26 14', 'Madrid', 'RIA-02', '2025-08-21', '2025-09-07', '3', '2', '247.27', 'no'),
  ('W-10055', 'Irene Castro Martín', 'irene.castro49@example.net', '693 21 57 11', 'Salamanca', 'RIA-02', '2026-10-09', '2026-10-30', '3', '2', '281.79', 'si'),
  ('W-10328', '  Marta  Rubio Pérez', 'Marta.rubio65@example.org', '+34 632 168 707', 'Alcalá de Henares', 'GUA-01', '2025-07-22', '2025-08-25', '2', '6', '344.39', 'no'),
  ('W-10303', 'Nerea Díaz García', 'Nerea.diaz48@example.com', '+34 690 619 227', 'Alcalá de Henares', 'RIA-01', '2025-08-25', '2025-09-06', '1', '2', '106.44', 'si'),
  ('W-10139', 'Marta Álvarez Serrano', '  marta.alvarez41@example.net ', '0034635161994', 'Madrid', 'GRE-02', '2024-07-25', '2024-08-12', '2', '4', '292.20', 'si'),
  ('W-10255', 'Nerea Delgado Navarro', 'nerea.delgado48@example.com', '648-10-13-31', 'Madrid', 'PIC-02', '2025-11-22', '2025-12-21', '2', '2', '171.77', 'si'),
  ('W-10279', 'Jorge Gil', '  jorge.gil53@example.com ', '+34 679 785 575', 'Madrid', 'GUA-01', '2023-09-25', '2023-10-19', '2', '6', '287.35', 'no'),
  ('W-10307', '  Alejandro  Ortega García', '  alejandro.ortega96@example.org ', '678 60 51 83', 'Alcalá de Henares', 'RIA-01', '2024-02-17', '2024-03-14', '2', '4', '270.82', 'no'),
  ('W-10030', 'Daniela Díaz Moreno', '  daniela.diaz21@example.net ', '0034617568205', 'Madrid', 'GUA-01', '2026-11-09', '2026-11-24', '2', '4', '301.26', 'no'),
  ('W-10233', 'Andrea Rubio Serrano', '  andrea.rubio32@example.com ', '620987695', 'Madrid', 'VER-01', '2023-01-21', '2023-01-31', '1', '4', '118.87', 'si'),
  ('W-10402', 'Sofía Morales', 'sofia.morales@example.org', '0034622808569', 'Madrid', 'PIC-01', '2024-12-17', '2025-01-03', '2', '4', '316.42', 'no'),
  ('W-10267', 'Alba Navarro Ruiz', 'ALBA.NAVARRO4@EXAMPLE.ORG', '+34 645 618 634', 'Segovia', 'VER-02', '2023-10-09', '2023-10-14', '2', '4', '238.28', 'no'),
  ('W-10200', 'Diego Martín', 'diego.martin@example.org', '673-48-12-41', 'Salamanca', 'CAZ-01', '2024-02-29', '2024-03-28', '3', '2', '323.40', 'si'),
  ('W-10088', 'Carla Pérez Ruiz', 'carla.perez95@example.org', '663-60-82-44', 'Madrid', 'VER-02', '2024-11-04', '2024-11-22', '1', '2', '84.03', 'si'),
  ('W-10243', '  Nerea  Díaz López', 'Nerea.diaz15@example.net', '0034674664323', 'Valladolid', 'CAZ-01', '2025-02-22', '2025-03-10', '3', '4', '472.99', 'si'),
  ('W-10205', '  Iván  Blanco García', '  ivan.blanco@example.org ', '615 17 80 13', 'Getafe', 'PIC-01', '2023-08-18', '2023-09-24', '3', '2', '299.67', 'si'),
  ('W-10075', 'Mario Castro Gutiérrez', 'mario.castro85@example.org', '+34 691 889 575', 'Valladolid', 'PIC-01', '2024-08-17', '2024-09-14', '2', '2', '190.11', 'no'),
  ('W-10174', '  Julia  Iglesias Medina', 'JULIA.IGLESIAS@EXAMPLE.NET', '667090727', 'Madrid', 'GUA-02', '2024-03-16', '2024-04-08', '2', '4', '280.95', 'si'),
  ('W-10220', '  Irene  Delgado Garrido', 'IRENE.DELGADO@EXAMPLE.ORG', '+34 663 787 760', 'Guadalajara', 'RIA-02', '2026-08-17', '2026-09-07', '3', '2', '279.42', 'si'),
  ('W-10259', 'Lucía Ortiz Hernández', 'lucia.ortiz@example.com', '681-95-96-10', 'Valladolid', 'GUA-01', '2024-03-21', '2024-04-07', '3', '2', '342.15', 'si'),
  ('W-10399', 'Nerea Romero', 'NEREA.ROMERO@EXAMPLE.COM', '614 38 15 96', 'Alcalá de Henares', 'PIC-02', '2024-01-12', '2024-02-20', '2', '2', '173.83', 'no'),
  ('W-10065', 'Claudia Gómez Torres', 'claudia.gomez@example.net', '+34 696 775 003', 'Salamanca', 'RIA-01', '2025-01-01', '2025-01-17', '2', '2', '201.20', 'si'),
  ('W-10434', 'Claudia Ortega', 'Claudia.ortega@example.net', '0034602671868', 'Getafe', 'GUA-03', '2026-08-22', '2026-09-11', '3', '4', '470.03', 'si'),
  ('W-10258', 'Lucía Ortiz Hernández', 'LUCIA.ORTIZ@EXAMPLE.COM', '+34 681 959 610', 'Valladolid', 'GRE-02', '2024-06-04', '2024-07-13', '3', '2', '265.39', 'si'),
  ('W-10273', 'María Gutiérrez Romero', 'maria.gutierrez82@example.org', '+34 686 134 069', 'Madrid', 'PIC-01', '2024-01-22', '2024-01-27', '2', '6', '298.39', 'si'),
  ('W-10336', 'Javier Rubio Sánchez', 'javier.rubio89@example.org', '+34 684 099 379', 'Salamanca', 'GRE-01', '2025-02-17', '2025-03-28', '1', '2', '105.39', 'si'),
  ('W-10137', 'Marta Álvarez Serrano', 'MARTA.ALVAREZ41@EXAMPLE.NET', '635 16 19 94', 'Madrid', 'GUA-03', '2025-06-12', '2025-06-29', '2', '2', '168.92', 'si'),
  ('W-10266', 'Marta Álvarez Ortega', '  marta.alvarez47@example.org ', '659 49 80 65', 'Madrid', 'GUA-01', '2026-08-11', '2026-08-29', '2', '6', '376.29', 'no'),
  ('W-10397', 'Irene Alonso Vázquez', 'irene.alonso63@example.org', '693 52 97 50', 'Getafe', 'PIC-01', '2026-07-31', '2026-09-02', '2', '4', '250.46', 'no'),
  ('W-10334', 'Manuel Sanz Molina', 'Manuel.sanz49@example.com', '+34 667 666 971', 'Madrid', 'VER-02', '2025-10-15', '2025-11-19', '1', '2', '82.45', 'si'),
  ('W-10102', 'Daniela Ramírez Gil', 'Daniela.ramirez11@example.com', '633 04 28 45', 'Madrid', 'VER-02', '2023-12-04', '2023-12-19', '2', '4', '227.10', 'si'),
  ('W-10253', 'Paula López Alonso', 'paula.lopez37@example.net', '694 60 96 58', 'Alcalá de Henares', 'VER-02', '2023-07-05', '2023-08-10', '2', '2', '173.73', 'si'),
  ('W-10173', 'Julia Iglesias Medina', 'julia.iglesias@example.net', '0034667090727', 'Madrid', 'GUA-02', '2025-08-04', '2025-08-18', '2', '4', '281.33', 'si'),
  ('W-10435', '  Claudia  Ortega Ramos', 'CLAUDIA.ORTEGA@EXAMPLE.NET', '+34 602 671 868', 'Getafe', 'CAZ-01', '2025-11-08', '2025-11-24', '1', '2', '112.28', 'si'),
  ('W-10292', 'Alejandro Romero', 'Alejandro.romero@example.net', '624-31-43-35', 'Segovia', 'RIA-01', '2026-08-22', '2026-09-13', '1', '2', '112.34', 'no'),
  ('W-10373', 'Sergio Marín Gil', 'sergio.marin@example.com', '0034695309552', 'Madrid', 'VER-01', '2025-05-24', '2025-06-02', '2', '2', '169.09', 'si'),
  ('W-10405', 'Mateo Alonso Serrano', 'MATEO.ALONSO@EXAMPLE.ORG', '0034668572130', 'Madrid', 'GUA-03', '2026-08-18', '2026-08-31', '2', '2', '207.98', 'si'),
  ('W-10302', 'Nerea Díaz', 'nerea.diaz48@example.com', '690-61-92-27', 'Alcalá de Henares', 'RIA-02', '2024-06-23', '2024-07-07', '2', '2', '207.48', 'si'),
  ('W-10167', 'Paula Morales Navarro', 'paula.morales@example.net', '+34 642 014 613', 'Getafe', 'VER-02', '2023-08-04', '2023-08-16', '2', '4', '245.11', 'si'),
  ('W-10339', 'Rubén Domínguez Domínguez', '  ruben.dominguez@example.com ', '643 97 44 02', 'Madrid', 'PIC-02', '2024-08-01', '2024-08-17', '2', '6', '298.76', 'si'),
  ('W-10256', 'Nerea Delgado Navarro', 'nerea.delgado48@example.com', '648-10-13-31', 'Madrid', 'RIA-01', '2026-08-19', '2026-09-19', '2', '2', '214.57', 'si'),
  ('W-10221', '  Irene  Delgado', 'irene.delgado@example', '663 78 77 60', 'Guadalajara', 'RIA-02', '2025-04-07', '2025-05-02', '3', '4', '466.78', 'si'),
  ('W-10362', 'Leo Ramos Serrano', '  leo.ramos17@example.com ', '0034620559328', 'Madrid', 'CAZ-01', '2025-01-30', '2025-02-28', '2', '2', '222.59', 'no'),
  ('W-10394', 'Nerea Sanz Ramos', 'NEREA.SANZ73@EXAMPLE.ORG', '+34 656 799 517', 'Ávila', 'RIA-02', '2024-10-16', '2024-10-23', '2', '2', '173.02', 'si'),
  ('W-10461', 'Adrián Fernández Martínez', '  adrian.fernandezx@example.com ', '677 44 65 12', 'Madrid', 'PIC-01', '2024-11-09', '2024-12-09', '2', '2', '174.44', 'si'),
  ('W-10114', 'Sara Molina', 'SARA.MOLINA@EXAMPLE.NET', '+34 637 298 711', 'Madrid', 'PIC-01', '2025-05-31', '2025-06-30', '1', '4', '146.57', 'si'),
  ('W-10112', 'Sara Molina Marín', '  sara.molina@example.net ', '637-29-87-11', 'Madrid', 'CAZ-01', '2023-06-16', '2023-07-16', '2', '4', '304.00', 'si'),
  ('W-10184', 'Iván García López', 'Ivan.garcia@example.net', '600 52 00 70', 'Madrid', 'VER-02', '2025-06-16', '2025-07-18', '3', '2', '288.58', 'si'),
  ('W-10446', 'Diego Marín González', '  diego.marin@example.com ', '0034627069834', 'Madrid', 'GUA-01', '2026-02-12', '2026-03-02', '2', '2', '207.00', 'no'),
  ('W-10061', 'Lucas Ramírez Marín', 'lucas.ramirez16@example.org', '+34 632 792 645', 'Toledo', 'CAZ-01', '2024-01-07', '2024-02-06', '1', '4', '151.03', 'no'),
  ('W-10412', 'Rubén Medina Gil', 'ruben.medina55@example.net', '0034638648237', 'Alcalá de Henares', 'GUA-01', '2025-08-24', '2025-09-08', '2', '2', '174.27', 'si'),
  ('W-10108', 'Noa Ortega Torres', 'NOA.ORTEGA@EXAMPLE.ORG', '642 71 05 12', 'Toledo', 'RIA-02', '2024-08-09', '2024-09-09', '2', '2', '212.08', 'no'),
  ('W-10032', 'Javier Díaz Pérez', 'JAVIER.DIAZ@EXAMPLE.COM', '0034648939494', 'Salamanca', 'VER-02', '2023-07-07', '2023-08-02', '2', '4', '238.98', 'no'),
  ('W-10105', '  Irene  García', '', '607418288', 'Salamanca', 'VER-01', '2024-03-13', '2024-03-26', '2', '2', '211.15', 'no'),
  ('W-10104', 'Irene García Alonso', 'Irene.garcia@example.org', '0034607418288', 'Salamanca', 'GUA-01', '2024-05-23', '2024-06-09', '3', '6', '587.16', 'no'),
  ('W-10375', 'Daniela Pérez Gil', 'DANIELA.PEREZ43@EXAMPLE.COM', '644 55 84 19', 'Segovia', 'GRE-01', '2024-05-27', '2024-06-10', '3', '4', '429.99', 'si'),
  ('W-10146', 'Lucas García Domínguez', 'lucas.garcia@example.net', '+34 654 705 670', 'Toledo', 'PIC-01', '2024-03-23', '2024-04-24', '2', '2', '164.77', 'no'),
  ('W-10423', 'Paula Díaz Vázquez', 'paula.diaz96@example.net', '649368636', 'Madrid', 'GRE-01', '2026-06-10', '2026-07-04', '2', '6', '318.22', 'si'),
  ('W-10293', '  Alejandro  Romero Ruiz', 'ALEJANDRO.ROMERO@EXAMPLE.NET', '0034624314335', 'Segovia', 'VER-01', '2024-01-29', '2024-02-27', '1', '2', '98.84', 'no'),
  ('W-10149', 'Mateo Núñez', 'MATEO.NUNEZ14@EXAMPLE.COM', '+34 619 889 042', 'Valladolid', 'VER-01', '2026-09-28', '2026-10-20', '2', '2', '190.25', 'si'),
  ('W-10123', 'Jorge Gómez Blanco', 'jorge.gomez72@example.org', '+34 670 940 985', 'Toledo', 'PIC-01', '2026-07-22', '2026-07-27', '1', '4', '149.71', 'no'),
  ('W-10281', 'Marta Delgado Molina', 'MARTA.DELGADO@EXAMPLE.COM', '+34 677 483 640', 'Madrid', 'VER-01', '2026-05-20', '2026-06-04', '2', '2', '173.11', 'no'),
  ('W-10457', 'Lucas García Núñez', '  lucas.garciax@example.net ', '642-30-40-54', 'Madrid', 'GUA-01', '2024-07-01', '2024-07-06', '3', '6', '513.04', 'si'),
  ('W-10038', 'Óscar González Gil', 'Oscar.gonzalez88@example.org', '693-97-61-58', 'Alcalá de Henares', 'RIA-01', '2026-10-22', '2026-11-13', '2', '2', '229.02', 'si'),
  ('W-10315', 'Daniela Navarro Martín', 'daniela.navarro3@example.net', '665-76-75-26', 'Madrid', 'GUA-02', '2025-07-22', '2025-08-11', '2', '2', '183.55', 'si'),
  ('W-10351', 'Daniela Serrano Ruiz', 'daniela.serrano37@example.net', '604810352', 'Madrid', 'CAZ-01', '2025-02-17', '2025-03-03', '2', '2', '227.74', 'si'),
  ('W-10409', '  Rubén  Medina Gil', '  ruben.medina55@example.net ', '638648237', 'Alcalá de Henares', 'GUA-01', '2024-05-05', '2024-05-22', '2', '2', '183.55', 'si'),
  ('W-10300', '  Nerea  Delgado Castro', '  nerea.delgado@example.com ', '+34 630 226 549', 'Segovia', 'PIC-02', '2025-07-23', '2025-08-05', '3', '4', '433.75', 'si'),
  ('W-10451', 'Adrián González Muñoz', '  adrian.gonzalezx84@example.org ', '664-27-05-75', 'Ávila', 'GRE-01', '2023-08-11', '2023-09-07', '2', '4', '240.74', 'no'),
  ('W-10448', 'Sara Suárez Martínez', 'sara.suarez89@example.net', '+34 627 243 298', 'Salamanca', 'GUA-03', '2024-10-15', '2024-10-26', '3', '4', '453.72', 'no'),
  ('W-10078', 'Irene Romero Suárez', '  irene.romero@example.net ', '685-56-89-83', 'Madrid', 'PIC-01', '2024-06-19', '2024-06-30', '3', '2', '254.32', 'no'),
  ('W-10124', 'Jorge Gómez Blanco', 'jorge.gomez72@example.org', '670-94-09-85', 'Toledo', 'PIC-01', '2026-01-29', '2026-02-04', '2', '4', '301.48', 'no'),
  ('W-10076', 'Iván Ruiz Álvarez', 'Ivan.ruiz27@example.net', '+34 686 193 073', 'Segovia', 'GRE-02', '2024-08-10', '2024-09-17', '2', '2', '180.90', 'no'),
  ('W-10345', 'Julia Muñoz Morales', '  julia.munoz@example.org ', '604 99 79 16', 'Alcalá de Henares', 'GUA-03', '2023-01-31', '2023-03-07', '2', '2', '182.91', 'no'),
  ('W-10193', 'Manuel Morales Rodríguez', 'Manuel.morales@example.net', '0034679299239', 'Alcalá de Henares', 'PIC-01', '2023-08-21', '2023-09-06', '1', '6', '172.77', 'no'),
  ('W-10097', 'Adrián Delgado', 'adrian.delgado67@example.org', '636087243', 'Valladolid', 'CAZ-01', '2024-12-29', '2025-01-07', '1', '2', '90.80', 'si'),
  ('W-10180', 'Nerea Molina Torres', 'NEREA.MOLINA16@EXAMPLE.COM', '+34 616 886 561', 'Guadalajara', 'GUA-02', '2023-12-05', '2024-01-14', '3', '2', '265.80', 'no'),
  ('W-10432', 'Nerea Ramírez Castro', 'Nerea.ramirez62@example.net', '690-11-25-15', 'Valladolid', 'GUA-01', '2026-11-25', '2026-12-19', '2', '2', '175.04', 'no'),
  ('W-10392', 'María Medina Martín', '  maria.medina5@example.org ', '644 08 18 69', 'Toledo', 'VER-01', '2024-03-25', '2024-04-17', '2', '6', '295.60', 'si'),
  ('W-10424', 'Martina Serrano Gutiérrez', 'Martina.serrano19@example.net', '673-59-64-85', 'Madrid', 'GRE-02', '2023-06-08', '2023-07-17', '2', '6', '299.43', 'si'),
  ('W-10326', 'Marta Álvarez Gil', 'MARTA.ALVAREZ@EXAMPLE.COM', '0034681183317', 'Madrid', 'GUA-02', '2025-09-17', '2025-10-09', '2', '2', '229.77', 'no'),
  ('W-10156', 'Emma Romero Iglesias', 'Emma.romero62@example.net', '629 60 17 96', 'Segovia', 'GUA-02', '2024-07-20', '2024-07-30', '2', '2', '225.51', 'si'),
  ('W-10155', '  Emma  Romero Iglesias', 'emma.romero62@example.net', '0034629601796', 'Segovia', 'GUA-03', '2024-05-03', '2024-05-25', '2', '2', '166.62', 'si'),
  ('W-10217', 'Inés Pérez', 'ines.perez@example.net', '+34 682 386 135', 'Madrid', 'PIC-02', '2023-08-12', '2023-08-28', '2', '2', '218.08', 'si'),
  ('W-10237', '  Sergio  Delgado Sanz', 'sergio.delgado@example.com', '0034660028220', 'Valladolid', 'GUA-02', '2024-07-06', '2024-08-02', '1', '2', '113.09', 'si'),
  ('W-10415', 'Rubén Ramos López', 'ruben.ramos22@example.net', '617 85 71 04', 'Madrid', 'VER-01', '2025-06-10', '2025-06-22', '2', '4', '225.72', 'si'),
  ('W-10083', 'Sergio Fernández Garrido', '  sergio.fernandez@example.com ', '644 22 48 52', 'Madrid', 'GUA-01', '2024-05-14', '2024-06-09', '2', '2', '194.24', 'no'),
  ('W-10433', 'Nerea Ramírez Castro', 'Nerea.ramirez62@example.net', '+34 690 112 515', 'Valladolid', 'GUA-02', '2025-10-05', '2025-10-25', '2', '2', '186.45', 'no'),
  ('W-10401', 'Sofía Morales Torres', 'sofia.morales@example.org', '+34 622 808 569', 'Madrid', 'PIC-02', '2023-11-20', '2023-12-22', '2', '2', '223.54', 'no'),
  ('W-10040', 'Óscar González', 'Oscar.gonzalez88@example.org', '+34 693 976 158', 'Alcalá de Henares', 'CAZ-01', '2026-02-13', '2026-03-07', '2', '2', '169.00', 'si'),
  ('W-10308', 'Alejandro Ortega García', 'alejandro.ortega96@example.org', '+34 678 605 183', 'Alcalá de Henares', 'RIA-02', '2024-09-09', '2024-09-26', '3', '4', '406.72', 'no'),
  ('W-10015', '  Daniela  Blanco Ortega', 'daniela.blanco@example.net', '0034672671475', 'Getafe', 'CAZ-01', '2024-09-25', '2024-10-26', '1', '4', '154.00', 'no'),
  ('W-10245', 'Manuel Sanz Jiménez', 'Manuel.sanz85@example.org', '641-53-44-79', 'Madrid', 'GRE-01', '2026-11-21', '2026-12-10', '1', '2', '100.04', 'no'),
  ('W-10284', 'Martín Gutiérrez Domínguez', 'martin.gutierrez@example.net', '0034691016992', 'Valladolid', 'GUA-02', '2024-06-15', '2024-07-02', '2', '2', '173.72', 'si'),
  ('W-10163', '  Javier  Fernández', 'javier.fernandez@example.org', '634704247', 'Alcalá de Henares', 'GUA-02', '2026-12-05', '2026-12-25', '2', '2', '225.56', 'no'),
  ('W-10201', 'Alejandro Gil', 'alejandro.gil91@example.com', '+34 629 092 082', 'Segovia', 'GUA-03', '2023-10-25', '2023-11-05', '1', '6', '185.52', 'si'),
  ('W-10223', 'Inés Ramos', '  ines.ramos@example.net ', '654242764', 'Guadalajara', 'GUA-02', '2026-04-20', '2026-05-22', '3', '4', '380.91', 'si'),
  ('W-10214', 'Alejandro Castro', 'alejandro.castro@example.com', '654316103', 'Madrid', 'PIC-01', '2024-10-25', '2024-11-01', '2', '6', '368.25', 'si'),
  ('W-10196', 'Martina Gómez Suárez', 'MARTINA.GOMEZ@EXAMPLE.ORG', '618-61-58-12', 'Ávila', 'CAZ-01', '2025-11-24', '2025-12-15', '2', '4', '269.55', 'no'),
  ('W-10310', 'Javier Ramos', 'JAVIER.RAMOS64@EXAMPLE.COM', '673 26 44 52', 'Valladolid', 'CAZ-01', '2026-06-15', '2026-07-25', '2', '6', '335.90', 'no'),
  ('W-10289', 'Mario Blanco Hernández', 'mario.blanco@example.com', '+34 667 471 473', 'Toledo', 'PIC-02', '2024-09-17', '2024-10-06', '1', '2', '97.10', 'si'),
  ('W-10359', 'Diego Ortiz Sánchez', 'diego.ortiz@example.com', '643-37-60-01', 'Getafe', 'GUA-03', '2023-12-08', '2023-12-26', '2', '2', '174.60', 'no'),
  ('W-10275', 'Nerea Hernández Marín', 'NEREA.HERNANDEZ49@EXAMPLE.NET', '0034654618075', 'Ávila', 'VER-01', '2026-01-17', '2026-02-10', '2', '4', '229.43', 'si'),
  ('W-10429', 'Sara Martínez Sánchez', 'SARA.MARTINEZ@EXAMPLE.ORG', '0034640554589', 'Valladolid', 'PIC-01', '2026-07-11', '2026-08-11', '1', '2', '104.23', 'no'),
  ('W-10377', 'Nerea Rodríguez Núñez', '', '+34 639 439 491', 'Segovia', 'VER-01', '2026-07-20', '2026-08-09', '2', '6', '382.39', 'no'),
  ('W-10250', 'Alba Iglesias Núñez', '  alba.iglesias50@example.org ', '629207425', 'Alcalá de Henares', 'GRE-01', '2024-05-22', '2024-06-28', '1', '4', '155.73', 'no'),
  ('W-10278', 'Iván Rodríguez Jiménez', 'IVAN.RODRIGUEZ67@EXAMPLE.NET', '657978176', 'Ávila', 'RIA-02', '2025-08-05', '2025-09-06', '2', '2', '211.27', 'no'),
  ('W-10169', 'Hugo Hernández Rodríguez', 'hugo.hernandez@example.com', '651478658', 'Ávila', 'GRE-01', '2025-05-05', '2025-05-13', '2', '6', '302.32', 'si'),
  ('W-10070', 'Carla Gutiérrez Martínez', 'carla.gutierrez@example.com', '+34 668 982 104', 'Salamanca', 'GRE-02', '2024-12-03', '2024-12-17', '2', '2', '228.14', 'si'),
  ('W-10224', 'Inés Ramos Delgado', 'ines.ramos@example.net', '654-24-27-64', 'Guadalajara', 'GUA-02', '2026-04-05', '2026-04-17', '2', '2', '229.16', 'si'),
  ('W-10107', '  Noa  Ortega Torres', '  noa.ortega@example.org ', '642 71 05 12', 'Toledo', 'GUA-01', '2023-04-26', '2023-05-21', '3', '2', '276.08', 'no'),
  ('W-10356', 'Paula García Ortega', 'PAULA.GARCIA56@EXAMPLE.ORG', '602-32-09-30', 'Madrid', 'CAZ-01', '2025-12-15', '2026-01-12', '2', '4', '303.11', 'si'),
  ('W-10418', 'Nerea Suárez Delgado', 'NEREA.SUAREZ@EXAMPLE.NET', '+34 652 285 395', 'Alcalá de Henares', 'PIC-02', '2023-04-04', '2023-04-14', '2', '2', '216.30', 'no'),
  ('W-10236', 'Sergio Delgado', 'SERGIO.DELGADO@EXAMPLE.COM', '+34 660 028 220', 'Valladolid', 'GUA-01', '2026-09-23', '2026-11-02', '3', '4', '436.91', 'si'),
  ('W-10140', 'Marta Álvarez Serrano', 'Marta.alvarez41@example.net', '635161994', 'Madrid', 'GRE-02', '2025-11-09', '2025-12-01', '2', '4', '315.08', 'si'),
  ('W-10082', 'Sergio Fernández', 'sergio.fernandez@example.com', '+34 644 224 852', 'Madrid', 'GUA-03', '2023-10-30', '2023-12-02', '2', '6', '367.69', 'no'),
  ('W-10190', 'Diego Sánchez Ramírez', 'DIEGO.SANCHEZ@EXAMPLE.COM', '661146351', 'Guadalajara', 'VER-02', '2024-04-27', '2024-05-13', '1', '2', '85.39', 'si'),
  ('W-10080', 'Irene Romero Suárez', 'Irene.romero@example.net', '685568983', 'Madrid', 'PIC-02', '2023-03-29', '2023-04-03', '2', '2', '172.45', 'no'),
  ('W-10263', 'Sara Moreno Suárez', 'SARA.MORENO54@EXAMPLE.ORG', '0034633697951', 'Ávila', 'PIC-02', '2024-07-07', '2024-08-02', '2', '2', '213.21', 'no'),
  ('W-10380', 'Paula Álvarez Morales', '  paula.alvarez@example.net ', '0034649920404', 'Segovia', 'VER-01', '2024-04-22', '2024-05-04', '2', '6', '371.13', 'no'),
  ('W-10277', 'Iván Rodríguez', 'Ivan.rodriguez67@example.net', '657 97 81 76', 'Ávila', 'RIA-01', '2024-05-07', '2024-05-13', '2', '2', '174.67', 'no'),
  ('W-10034', '  Paula  García Ramírez', 'paula.garcia13@example.org', '+34 660 013 041', 'Getafe', 'GUA-01', '2024-08-10', '2024-09-17', '1', '2', '95.51', 'si'),
  ('W-10403', 'Sofía Morales Torres', 'Sofia.morales@example.org', '622 80 85 69', 'Madrid', 'PIC-01', '2025-09-18', '2025-09-27', '3', '6', '596.79', 'no'),
  ('W-10130', 'María Sánchez López', 'maria.sanchez@example.com', '627-61-13-87', 'Alcalá de Henares', 'VER-02', '2024-01-16', '2024-02-05', '1', '2', '103.60', 'si'),
  ('W-10320', 'Manuel Sanz Blanco', 'manuel.sanz91@example.net', '637689177', 'Segovia', 'VER-01', '2023-09-01', '2023-09-08', '2', '2', '176.95', 'si'),
  ('W-10407', 'Alejandro Molina Ramos', 'alejandro.molina@example.net', '605 26 51 70', 'Alcalá de Henares', 'GUA-02', '2023-11-06', '2023-12-06', '1', '4', '120.92', 'si'),
  ('W-10343', 'Julia Muñoz Morales', 'julia.munoz@example.org', '604997916', 'Alcalá de Henares', 'PIC-01', '2023-09-03', '2023-09-21', '3', '4', '394.09', 'no'),
  ('W-10052', 'Noa Jiménez', 'noa.jimenez83@example.org', '684-52-63-09', 'Getafe', 'RIA-01', '2025-08-21', '2025-09-07', '1', '2', '98.94', 'si'),
  ('W-10378', 'Paula Álvarez Morales', 'PAULA.ALVAREZ@EXAMPLE.NET', '649 92 04 04', 'Segovia', 'VER-02', '2023-11-02', '2023-11-18', '3', '6', '595.88', 'no'),
  ('W-10364', 'Martina Martínez Álvarez', '', '0034657612652', 'Toledo', 'GUA-01', '2025-10-16', '2025-11-10', '2', '2', '166.97', 'no'),
  ('W-10091', 'Sergio Sánchez Ramos', 'Sergio.sanchez@example.com', '697 97 80 25', 'Ávila', 'CAZ-01', '2024-08-16', '2024-08-21', '1', '2', '84.78', 'no'),
  ('W-10202', 'Alejandro Gil Martín', '', '0034629092082', 'Segovia', 'GUA-02', '2023-03-11', '2023-04-18', '2', '4', '286.55', 'si'),
  ('W-10058', 'Lucas Ramírez Marín', '', '+34 632 792 645', 'Toledo', 'PIC-02', '2025-05-18', '2025-05-29', '2', '2', '187.92', 'no'),
  ('W-10413', 'Inés Gómez Suárez', 'ines.gomez@example.org', '656-03-49-60', 'Alcalá de Henares', 'GUA-03', '2024-11-02', '2024-12-11', '2', '2', '186.54', 'si'),
  ('W-10360', 'Diego Ortiz Sánchez', 'diego.ortiz@example.com', '0034643376001', 'Getafe', 'GUA-02', '2024-05-28', '2024-07-05', '2', '2', '192.25', 'no'),
  ('W-10241', 'Nerea Díaz López', '  nerea.diaz15@example.net ', '674 66 43 23', 'Valladolid', 'CAZ-01', '2025-11-22', '2026-01-01', '2', '6', '319.12', 'si'),
  ('W-10094', 'Daniel Muñoz Ortega', 'DANIEL.MUNOZ@EXAMPLE.NET', '660739273', 'Alcalá de Henares', 'CAZ-01', '2025-10-13', '2025-10-19', '2', '4', '242.86', 'si'),
  ('W-10342', 'Adrián Serrano Muñoz', 'adrian.serrano@example.net', '665 35 19 04', 'Segovia', 'CAZ-01', '2026-05-13', '2026-06-13', '2', '4', '296.41', 'no'),
  ('W-10178', 'Irene Sanz Castro', '  irene.sanz@example.net ', '699-74-53-58', 'Guadalajara', 'RIA-02', '2024-02-15', '2024-03-06', '1', '2', '90.78', 'no'),
  ('W-10382', '  Elena  Torres González', 'Elena.torres32@example.org', '0034691965200', 'Madrid', 'GRE-01', '2023-07-23', '2023-07-29', '1', '2', '112.24', 'no'),
  ('W-10361', 'Leo Ramos Serrano', 'LEO.RAMOS17@EXAMPLE.COM', '0034620559328', 'Madrid', 'CAZ-01', '2024-09-22', '2024-10-07', '1', '4', '113.42', 'no'),
  ('W-10171', 'Julia Iglesias Medina', 'JULIA.IGLESIAS@EXAMPLE.NET', '667 09 07 27', 'Madrid', 'GUA-02', '2024-01-28', '2024-02-26', '2', '6', '376.58', 'si'),
  ('W-10005', 'Óscar Martínez', 'oscar.martinez45@example.org', '617075364', 'Getafe', 'GUA-03', '2024-01-02', '2024-01-31', '2', '2', '214.22', 'si'),
  ('W-10006', 'Paula Torres Martínez', 'Paula.torres91@example.org', '684472940', 'Segovia', 'GUA-03', '2025-06-18', '2025-07-09', '2', '4', '292.86', 'si'),
  ('W-10388', 'María Medina Pérez', 'maria.medina@example.org', '+34 637 910 172', 'Alcalá de Henares', 'PIC-01', '2023-08-06', '2023-08-13', '2', '4', '311.53', 'si'),
  ('W-10027', 'Lucas Ruiz Álvarez', 'LUCAS.RUIZ@EXAMPLE.NET', '0034676472587', 'Valladolid', 'GRE-01', '2024-09-12', '2024-10-03', '2', '2', '187.51', 'no'),
  ('W-10312', 'María Romero', '  maria.romero@example.com ', '0034604172614', 'Madrid', 'RIA-01', '2025-06-19', '2025-07-08', '3', '2', '321.97', 'no'),
  ('W-10211', 'Elena Gómez', 'Elena.gomez@example.org', '665501351', 'Getafe', 'PIC-02', '2026-03-09', '2026-03-28', '2', '2', '220.74', 'no'),
  ('W-10026', 'Lucas Ruiz Álvarez', '  lucas.ruiz@example.net ', '676472587', 'Valladolid', 'GRE-01', '2026-05-20', '2026-06-07', '3', '2', '321.31', 'no'),
  ('W-10186', 'Martina Hernández', 'martina.hernandez5@example.net', '673305703', 'Madrid', 'GRE-01', '2024-04-04', '2024-05-03', '2', '2', '203.55', 'si'),
  ('W-10101', 'Jorge Rodríguez Domínguez', 'JORGE.RODRIGUEZ@EXAMPLE.ORG', '682819539', 'Salamanca', 'GUA-02', '2026-08-13', '2026-08-22', '2', '6', '306.31', 'si'),
  ('W-10011', '  Rubén  Molina', 'ruben.molina@example.org', '653 47 78 76', 'Valladolid', 'RIA-02', '2025-04-19', '2025-05-04', '2', '4', '291.09', 'no'),
  ('W-10229', 'Mario Molina Sanz', 'MARIO.MOLINA52@EXAMPLE.ORG', '0034668771099', 'Madrid', 'RIA-02', '2024-08-10', '2024-09-07', '2', '2', '175.24', 'no'),
  ('W-10188', '  Martina  Hernández Sanz', '', '+34 673 305 703', 'Madrid', 'GRE-01', '2024-04-21', '2024-04-30', '1', '6', '147.06', 'si'),
  ('W-10120', 'Irene Alonso Gil', 'irene.alonso83@example.com', '+34 652 136 295', 'Madrid', 'GRE-02', '2024-12-20', '2024-12-27', '1', '2', '84.04', 'si'),
  ('W-10251', '  Alba  Iglesias Núñez', 'alba.iglesias50@example.org', '629-20-74-25', 'Alcalá de Henares', 'GRE-01', '2024-09-18', '2024-09-26', '2', '6', '369.66', 'no'),
  ('W-10299', '  Mario  Moreno Fernández', 'mario.moreno@example.net', '607-14-65-55', 'Madrid', 'PIC-02', '2024-10-08', '2024-10-30', '2', '6', '332.13', 'si'),
  ('W-10381', 'Elena Torres González', 'elena.torres32@example.org', '+34 691 965 200', 'Madrid', 'GRE-02', '2025-01-18', '2025-02-12', '1', '6', '154.22', 'no'),
  ('W-10121', 'Javier Castro Ramos', 'javier.castro@example.org', '0034645732840', 'Guadalajara', 'GRE-02', '2025-03-23', '2025-04-02', '1', '4', '152.27', 'no'),
  ('W-10008', 'Sergio Moreno Gómez', 'sergio.moreno16@example.net', '681-96-72-73', 'Madrid', 'RIA-02', '2024-07-08', '2024-07-19', '2', '6', '298.65', 'si'),
  ('W-10363', 'Martina Martínez Álvarez', 'martina.martinez@example.com', '657 61 26 52', 'Toledo', 'GUA-03', '2024-08-29', '2024-09-06', '3', '6', '600.59', 'no'),
  ('W-10164', 'Javier Fernández Ortiz', 'JAVIER.FERNANDEZ@EXAMPLE.ORG', '+34 634 704 247', 'Alcalá de Henares', 'GUA-02', '2026-05-30', '2026-06-27', '2', '2', '220.16', 'no'),
  ('W-10345', 'Julia Muñoz Morales', '  julia.munoz@example.org ', '604 99 79 16', 'Alcalá de Henares', 'GUA-03', '2023-01-31', '2023-03-07', '2', '2', '182.91', 'no'),
  ('W-10322', 'Inés Gómez Hernández', 'ines.gomez32@example.org', '659-66-02-68', 'Toledo', 'RIA-02', '2025-12-24', '2025-12-31', '1', '4', '149.36', 'si'),
  ('W-10244', 'Manuel Sanz Jiménez', 'manuel.sanz85@example.org', '641-53-44-79', 'Madrid', 'RIA-02', '2026-04-12', '2026-05-19', '3', '2', '332.08', 'no'),
  ('W-10062', 'Javier Iglesias Romero', 'javier.iglesias82@example.org', '+34 652 814 497', 'Madrid', 'VER-01', '2024-12-02', '2024-12-30', '3', '4', '463.47', 'no'),
  ('W-10452', 'Óscar Torres García', 'oscar.torres@example.com', '639 29 23 91', 'Valladolid', 'CAZ-01', '2026-05-30', '2026-06-29', '3', '2', '255.72', 'no'),
  ('W-10049', 'Marta Vázquez Castro', 'MARTA.VAZQUEZ@EXAMPLE.ORG', '642 10 83 94', 'Guadalajara', 'CAZ-01', '2024-01-01', '2024-01-18', '2', '2', '164.46', 'no'),
  ('W-10059', 'Lucas Ramírez', 'Lucas.ramirez16@example.org', '0034632792645', 'Toledo', 'GUA-01', '2025-12-04', '2025-12-24', '2', '2', '228.78', 'no'),
  ('W-10419', 'Leo Núñez Díaz', 'LEO.NUNEZ@EXAMPLE.ORG', '+34 609 511 790', 'Madrid', 'GUA-01', '2026-09-02', '2026-10-03', '2', '2', '210.40', 'no'),
  ('W-10153', 'Paula Sánchez', 'Paula.sanchez48@example.com', '0034660278046', 'Salamanca', 'VER-02', '2024-12-19', '2025-01-17', '2', '4', '309.48', 'si'),
  ('W-10238', 'Pablo Núñez Martín', 'Pablo.nunez90@example.net', '684-42-78-20', 'Salamanca', 'PIC-02', '2023-12-12', '2023-12-20', '2', '2', '224.86', 'si'),
  ('W-10308', 'Alejandro Ortega García', 'alejandro.ortega96@example.org', '+34 678 605 183', 'Alcalá de Henares', 'RIA-02', '2024-09-09', '2024-09-26', '3', '4', '406.72', 'no'),
  ('W-10138', 'Marta Álvarez Serrano', 'marta.alvarez41@example.net', '635 16 19 94', 'Madrid', 'PIC-02', '2023-07-09', '2023-08-02', '1', '4', '140.49', 'si'),
  ('W-10228', 'Mario Molina Sanz', 'Mario.molina52@example.org', '668 77 10 99', 'Madrid', 'RIA-01', '2023-12-26', '2024-01-27', '2', '2', '203.24', 'no'),
  ('W-10261', '  Lucas  Alonso Rubio', 'lucas.alonso37@example.com', '0034609218890', 'Guadalajara', 'GRE-01', '2024-11-11', '2024-12-18', '2', '2', '230.13', 'no'),
  ('W-10125', 'Jorge Gómez Blanco', 'JORGE.GOMEZ72@EXAMPLE.ORG', '0034670940985', 'Toledo', 'PIC-01', '2025-07-04', '2025-07-12', '2', '4', '280.31', 'no'),
  ('W-10064', 'Claudia Gómez Torres', 'claudia.gomez@example.net', '0034696775003', 'Salamanca', 'RIA-02', '2024-07-30', '2024-08-11', '1', '2', '88.48', 'si'),
  ('W-10144', 'Jorge Blanco Jiménez', 'Jorge.blanco26@example.net', '+34 684 441 930', 'Alcalá de Henares', 'RIA-02', '2024-03-28', '2024-04-11', '2', '2', '223.76', 'no'),
  ('W-10093', 'Javier Álvarez Rodríguez', '  javier.alvarez31@example.net ', '619-81-52-47', 'Madrid', 'CAZ-01', '2025-05-31', '2025-06-29', '1', '2', '104.59', 'no'),
  ('W-10063', '  Martín  Ramírez Torres', 'MARTIN.RAMIREZ@EXAMPLE.COM', '0034678836550', 'Madrid', 'VER-02', '2025-06-11', '2025-07-02', '2', '2', '179.62', 'no'),
  ('W-10142', 'Jorge Blanco Jiménez', '', '684-44-19-30', 'Alcalá de Henares', 'PIC-02', '2026-06-10', '2026-06-15', '2', '4', '243.43', 'no'),
  ('W-10090', 'Claudia Martínez', 'CLAUDIA.MARTINEZ@EXAMPLE.COM', '658 88 14 40', 'Valladolid', 'GRE-01', '2025-11-25', '2025-12-23', '2', '4', '283.99', 'no'),
  ('W-10048', 'Iván Morales Marín', 'IVAN.MORALES90@EXAMPLE.COM', '632 62 70 58', 'Getafe', 'GUA-03', '2024-08-29', '2024-09-25', '3', '2', '330.48', 'no'),
  ('W-10333', 'Pablo Navarro Pérez', 'Pablo.navarro@example.org', '647260012', 'Valladolid', 'RIA-02', '2026-02-10', '2026-03-20', '2', '2', '201.53', 'si'),
  ('W-10067', 'Claudia Gómez Torres', 'claudia.gomez@example.net', '696-77-50-03', 'Salamanca', 'PIC-02', '2025-06-10', '2025-06-21', '1', '4', '136.95', 'si'),
  ('W-10457', 'Lucas García Núñez', '  lucas.garciax@example.net ', '642-30-40-54', 'Madrid', 'GUA-01', '2024-07-01', '2024-07-06', '3', '6', '513.04', 'si'),
  ('W-10417', '  Nerea  Suárez Delgado', 'nerea.suarez@example.net', '0034652285395', 'Alcalá de Henares', 'PIC-02', '2024-06-29', '2024-07-11', '1', '4', '114.18', 'no'),
  ('W-10329', 'Noa Medina Martínez', 'Noa.medina48@example.net', '636-75-12-72', 'Valladolid', 'RIA-01', '2024-09-17', '2024-10-08', '2', '2', '202.21', 'no'),
  ('W-10349', 'Sofía Romero Hernández', 'SOFIA.ROMERO25@EXAMPLE.ORG', '638 17 21 68', 'Getafe', 'GRE-01', '2025-05-12', '2025-05-29', '2', '4', '254.63', 'si'),
  ('W-10198', 'Daniel Morales Torres', 'daniel.morales13@example.org', '648506635', 'Alcalá de Henares', 'CAZ-01', '2024-05-08', '2024-06-13', '1', '2', '108.99', 'si'),
  ('W-10453', 'Óscar Torres García', 'oscar.torresx@example.net', '639-29-23-91', 'Valladolid', 'PIC-02', '2025-09-07', '2025-10-10', '2', '4', '241.64', 'no'),
  ('W-10095', 'Daniel Muñoz Ortega', 'Daniel.munoz@example.net', '0034660739273', 'Alcalá de Henares', 'VER-02', '2025-01-26', '2025-02-22', '2', '2', '184.21', 'si'),
  ('W-10098', 'Adrián Delgado Rodríguez', 'Adrian.delgado67@example.org', '636-08-72-43', 'Valladolid', 'CAZ-01', '2024-10-16', '2024-10-21', '1', '4', '156.09', 'si'),
  ('W-10136', 'Daniela Fernández', 'daniela.fernandez@example.com', '661488361', 'Madrid', 'PIC-01', '2025-12-05', '2025-12-14', '3', '6', '598.73', 'si'),
  ('W-10203', 'Alejandro Gil Martín', 'alejandro.gil91@example.com', '629092082', 'Segovia', 'GUA-03', '2024-10-03', '2024-10-26', '3', '2', '262.71', 'si'),
  ('W-10408', 'Alejandro Molina', 'Alejandro.molina@example.net', '605265170', 'Alcalá de Henares', 'GUA-03', '2024-12-13', '2025-01-05', '1', '4', '124.79', 'si'),
  ('W-10232', 'Andrea Rubio Serrano', 'andrea.rubio32@example.com', '620-98-76-95', 'Madrid', 'VER-01', '2023-09-21', '2023-10-23', '2', '2', '168.00', 'si'),
  ('W-10116', '  Leo  Romero Blanco', 'leo.romero@example.net', '0034644796745', 'Valladolid', 'GRE-01', '2023-07-04', '2023-08-09', '2', '2', '186.98', 'si'),
  ('W-10152', 'Paula Sánchez López', 'PAULA.SANCHEZ48@example', '0034660278046', 'Salamanca', 'VER-02', '2025-01-05', '2025-01-13', '3', '4', '361.66', 'si'),
  ('W-10235', 'Sergio Delgado Sanz', 'Sergio.delgado@example', '660-02-82-20', 'Valladolid', 'GUA-03', '2026-04-10', '2026-05-16', '2', '2', '179.63', 'si'),
  ('W-10016', 'María Martínez García', 'maria.martinez6@example.net', '698 19 33 19', 'Valladolid', 'GUA-03', '2024-03-31', '2024-04-06', '2', '6', '388.40', 'no'),
  ('W-10141', 'Rubén Delgado Ruiz', 'RUBEN.DELGADO38@EXAMPLE.NET', '+34 664 089 487', 'Segovia', 'RIA-02', '2024-09-08', '2024-10-02', '3', '6', '451.08', 'no'),
  ('W-10176', 'Alba Hernández', 'alba.hernandez@example.org', '624-64-66-86', 'Getafe', 'GUA-02', '2026-03-06', '2026-03-26', '3', '2', '272.58', 'no'),
  ('W-10450', 'Adrián González', '  adrian.gonzalez42@example.com ', '664270575', 'Ávila', 'GRE-02', '2024-04-22', '2024-05-05', '2', '4', '271.63', 'no'),
  ('W-10270', 'Álvaro Núñez Martínez', 'Alvaro.nunez25@example.net', '+34 630 747 776', 'Getafe', 'GRE-01', '2024-02-01', '2024-02-09', '3', '6', '432.58', 'si'),
  ('W-10029', 'Daniela Díaz Moreno', 'DANIELA.DIAZ21@EXAMPLE.NET', '0034617568205', 'Madrid', 'GUA-02', '2025-04-16', '2025-05-25', '2', '2', '192.58', 'no'),
  ('W-10430', '  Nerea  Ramírez Castro', 'Nerea.ramirez62@example.net', '0034690112515', 'Valladolid', 'GUA-03', '2025-06-09', '2025-07-03', '2', '2', '222.87', 'no'),
  ('W-10437', 'Claudia Ortega Ramos', 'Claudia.ortega@example.net', '0034602671868', 'Getafe', 'RIA-02', '2025-11-23', '2025-12-17', '2', '4', '311.79', 'si'),
  ('W-10287', 'Noa Gómez', 'noa.gomez16@example.net', '674-51-43-51', 'Madrid', 'PIC-01', '2025-03-20', '2025-04-23', '2', '6', '317.03', 'si'),
  ('W-10262', '  Sara  Moreno Suárez', '  sara.moreno54@example.org ', '0034633697951', 'Ávila', 'GRE-01', '2025-07-06', '2025-07-26', '2', '2', '165.93', 'no'),
  ('W-10023', 'Lucía Gómez Medina', 'LUCIA.GOMEZ69@EXAMPLE.COM', '+34 638 222 646', 'Segovia', 'CAZ-01', '2024-03-21', '2024-04-21', '2', '2', '227.02', 'si'),
  ('W-10254', 'Paula López Alonso', 'paula.lopez37@example.net', '694609658', 'Alcalá de Henares', 'VER-01', '2023-07-31', '2023-08-25', '2', '4', '288.83', 'si'),
  ('W-10272', 'Álvaro Núñez Martínez', 'ALVARO.NUNEZ25@EXAMPLE.NET', '630 74 77 76', 'Getafe', 'GRE-02', '2024-05-14', '2024-06-12', '2', '6', '380.25', 'si'),
  ('W-10372', '  Valeria  Romero Muñoz', '  valeria.romero32@example.org ', '0034635772108', 'Madrid', 'GUA-01', '2026-02-13', '2026-03-22', '2', '2', '178.61', 'si'),
  ('W-10044', 'Valeria Jiménez Núñez', 'valeria.jimenez@example.org', '0034610285940', 'Madrid', 'GRE-02', '2025-09-05', '2025-09-13', '2', '4', '278.13', 'si'),
  ('W-10069', 'Irene Molina', 'IRENE.MOLINA20@EXAMPLE.COM', '695183801', 'Getafe', 'CAZ-01', '2024-05-08', '2024-05-15', '2', '4', '227.58', 'si'),
  ('W-10367', 'Daniela Pérez Romero', 'daniela.perez@example.org', '662-03-25-88', 'Guadalajara', 'VER-01', '2023-11-02', '2023-11-20', '3', '4', '465.01', 'no'),
  ('W-10428', '  Mario  Moreno Sánchez', 'Mario.moreno20@example.org', '645 31 45 30', 'Segovia', 'RIA-02', '2024-08-13', '2024-09-19', '3', '2', '333.74', 'no'),
  ('W-10297', 'Alba Vázquez', 'alba.vazquez51@example.net', '0034642651162', 'Madrid', 'PIC-02', '2025-11-08', '2025-12-07', '2', '2', '216.81', 'no'),
  ('W-10087', '  Mateo  Díaz Gutiérrez', 'mateo.diaz@example.org', '678-97-13-31', 'Ávila', 'GUA-01', '2025-03-23', '2025-04-07', '2', '4', '244.32', 'si'),
  ('W-10385', 'Leo Torres', 'leo.torres@example.org', '0034600110875', 'Madrid', 'VER-01', '2026-03-25', '2026-04-16', '1', '6', '146.93', 'si'),
  ('W-10071', 'Elena Morales', 'elena.morales42@example.com', '+34 655 559 747', 'Ávila', 'GUA-01', '2026-04-01', '2026-04-20', '3', '2', '298.26', 'si'),
  ('W-10077', 'Iván Ruiz Álvarez', '  ivan.ruiz27@example.net ', '686-19-30-73', 'Segovia', 'RIA-01', '2023-09-15', '2023-10-18', '2', '4', '236.93', 'no'),
  ('W-10017', 'María Martínez García', 'MARIA.MARTINEZ6@EXAMPLE.NET', '698-19-33-19', 'Valladolid', 'RIA-02', '2024-10-09', '2024-11-06', '3', '4', '347.97', 'no'),
  ('W-10206', 'Iván Blanco García', 'IVAN.BLANCO@EXAMPLE.ORG', '+34 615 178 013', 'Getafe', 'RIA-02', '2023-06-14', '2023-06-29', '3', '4', '419.81', 'si'),
  ('W-10438', 'Mateo Sanz Serrano', 'MATEO.SANZ11@EXAMPLE.NET', '603 07 48 99', 'Salamanca', 'RIA-01', '2023-02-13', '2023-03-15', '1', '2', '100.21', 'si'),
  ('W-10240', 'Nerea Díaz López', 'nerea.diaz15@example.net', '0034674664323', 'Valladolid', 'CAZ-01', '2025-09-12', '2025-10-21', '3', '2', '344.14', 'si'),
  ('W-10422', '  Iván  Ramos Sánchez', 'Ivan.ramos92@example.com', '625 89 66 49', 'Toledo', 'PIC-01', '2025-01-12', '2025-02-16', '2', '2', '208.72', 'si'),
  ('W-10391', 'Hugo Marín', 'hugo.marin@example.com', '0034690452931', 'Getafe', 'GRE-02', '2024-12-19', '2025-01-22', '3', '4', '389.77', 'si'),
  ('W-10215', 'Alejandro Castro Rodríguez', '  alejandro.castro@example.com ', '654 31 61 03', 'Madrid', 'GUA-03', '2025-10-03', '2025-10-20', '1', '4', '135.06', 'si'),
  ('W-10321', 'Manuel Sanz Blanco', '', '637 68 91 77', 'Segovia', 'VER-02', '2023-02-02', '2023-02-20', '2', '4', '308.99', 'si'),
  ('W-10002', 'Óscar Martínez Pérez', 'OSCAR.MARTINEZ45@EXAMPLE.ORG', '617-07-53-64', 'Getafe', 'GRE-02', '2025-09-17', '2025-10-20', '3', '2', '295.76', 'si'),
  ('W-10110', '  Lucía  Medina', 'Lucia.medina@example', '616 34 99 92', 'Madrid', 'RIA-01', '2025-02-11', '2025-02-28', '2', '4', '253.34', 'si'),
  ('W-10004', 'Óscar Martínez Pérez', 'oscar.martinez45@example.org', '617-07-53-64', 'Getafe', 'GRE-02', '2024-01-02', '2024-01-22', '1', '6', '195.89', 'si'),
  ('W-10099', '  Adrián  Delgado Rodríguez', '  adrian.delgado67@example.org ', '+34 636 087 243', 'Valladolid', 'CAZ-01', '2024-02-08', '2024-03-09', '2', '4', '224.93', 'si'),
  ('W-10086', 'Noa Martínez Serrano', 'noa.martinez21@example.net', '663 23 37 35', 'Ávila', 'CAZ-01', '2025-10-05', '2025-11-08', '2', '2', '204.30', 'si'),
  ('W-10072', 'Elena Morales Garrido', 'elena.morales42@example.com', '655-55-97-47', 'Ávila', 'GUA-02', '2025-08-27', '2025-10-01', '2', '4', '254.95', 'si'),
  ('W-10092', 'Javier Álvarez Rodríguez', '  javier.alvarez31@example.net ', '619815247', 'Madrid', 'CAZ-01', '2025-01-25', '2025-02-17', '3', '2', '321.11', 'no'),
  ('W-10168', 'Hugo Hernández Rodríguez', 'Hugo.hernandez@example.com', '651-47-86-58', 'Ávila', 'GUA-02', '2024-07-10', '2024-08-17', '2', '4', '257.82', 'si'),
  ('W-10079', 'Irene Romero Suárez', 'irene.romero@example.net', '685-56-89-83', 'Madrid', 'PIC-02', '2023-05-27', '2023-07-03', '2', '2', '226.61', 'no'),
  ('W-10290', 'Mario Blanco', 'mario.blanco@example.com', '667471473', 'Toledo', 'PIC-01', '2024-07-13', '2024-08-03', '2', '2', '166.00', 'si'),
  ('W-10178', 'Irene Sanz Castro', '  irene.sanz@example.net ', '699-74-53-58', 'Guadalajara', 'RIA-02', '2024-02-15', '2024-03-06', '1', '2', '90.78', 'no'),
  ('W-10007', 'Daniel Marín Ortiz', 'DANIEL.MARIN54@EXAMPLE.NET', '616 89 76 84', 'Valladolid', 'GRE-01', '2024-05-15', '2024-05-24', '3', '6', '449.54', 'si'),
  ('W-10183', 'Diego López Ortiz', 'diego.lopez48@example.net', '+34 644 602 619', 'Madrid', 'GUA-02', '2023-03-15', '2023-04-11', '2', '2', '172.09', 'si'),
  ('W-10166', 'Javier Fernández Ortiz', 'Javier.fernandez@example.org', '0034634704247', 'Alcalá de Henares', 'GUA-01', '2026-03-13', '2026-03-20', '2', '2', '210.13', 'no'),
  ('W-10386', 'Leo Torres Ramos', '  leo.torres@example.org ', '0034600110875', 'Madrid', 'VER-02', '2024-10-19', '2024-11-19', '2', '2', '230.29', 'si'),
  ('W-10252', 'Adrián Sánchez Suárez', 'adrian.sanchez93@example.org', '0034663452606', 'Guadalajara', 'VER-01', '2025-05-11', '2025-05-30', '3', '4', '389.82', 'si'),
  ('W-10447', 'Diego Marín', 'Diego.marinx@example.org', '+34 627 069 834', 'Madrid', 'GUA-01', '2025-12-19', '2026-01-23', '2', '6', '293.22', 'no'),
  ('W-10383', 'María Hernández Gutiérrez', 'maria.hernandez61@example.com', '676 41 52 49', 'Madrid', 'RIA-02', '2024-07-09', '2024-08-08', '2', '4', '241.90', 'no'),
  ('W-10053', 'Javier Jiménez Delgado', 'Javier.jimenez@example.org', '625-82-20-18', 'Madrid', 'PIC-01', '2025-09-25', '2025-10-24', '2', '6', '371.23', 'si'),
  ('W-10246', '  Sara  López Castro', 'Sara.lopez91@example.net', '+34 690 332 126', 'Salamanca', 'GUA-03', '2026-09-09', '2026-10-15', '2', '4', '236.45', 'no'),
  ('W-10010', 'Javier Álvarez Ortiz', 'JAVIER.ALVAREZ@EXAMPLE.COM', '+34 648 876 634', 'Toledo', 'PIC-01', '2026-09-05', '2026-09-28', '2', '4', '308.93', 'no'),
  ('W-10033', 'Pablo Jiménez', 'PABLO.JIMENEZ9@EXAMPLE.ORG', '0034605218549', 'Ávila', 'PIC-02', '2025-11-05', '2025-12-06', '2', '2', '180.34', 'no'),
  ('W-10225', '  Marta  Álvarez Iglesias', 'marta.alvarez30@example.net', '0034666047139', 'Valladolid', 'VER-02', '2026-05-22', '2026-07-01', '2', '2', '214.45', 'no'),
  ('W-10454', 'Rubén Fernández Domínguez', 'RUBEN.FERNANDEZ16@EXAMPLE.NET', '+34 647 196 683', 'Valladolid', 'RIA-01', '2024-11-19', '2024-12-03', '2', '2', '204.29', 'si'),
  ('W-10445', 'Óscar Castro Ramos', 'oscar.castrox@example.org', '640148612', 'Madrid', 'GUA-03', '2024-11-15', '2024-11-20', '1', '2', '81.94', 'si'),
  ('W-10249', '  Alba  Iglesias Núñez', 'ALBA.IGLESIAS50@EXAMPLE.ORG', '629 20 74 25', 'Alcalá de Henares', 'VER-01', '2024-05-10', '2024-06-02', '2', '4', '230.84', 'no'),
  ('W-10242', 'Nerea Díaz López', '  nerea.diaz15@example.net ', '+34 674 664 323', 'Valladolid', 'CAZ-01', '2024-02-07', '2024-03-13', '3', '4', '470.12', 'si'),
  ('W-10222', 'Irene Delgado Garrido', 'Irene.delgado@example.org', '0034663787760', 'Guadalajara', 'RIA-02', '2025-09-18', '2025-10-26', '1', '2', '102.80', 'si'),
  ('W-10133', 'Daniela Fernández Ramírez', 'daniela.fernandez@example.com', '+34 661 488 361', 'Madrid', 'PIC-02', '2026-03-02', '2026-03-22', '1', '2', '93.34', 'si'),
  ('W-10159', '  María  Alonso', 'Maria.alonso@example.net', '0034663478923', 'Madrid', 'RIA-02', '2023-11-01', '2023-12-05', '2', '4', '269.64', 'si'),
  ('W-10165', 'Javier Fernández Ortiz', 'JAVIER.FERNANDEZ@EXAMPLE.ORG', '634 70 42 47', 'Alcalá de Henares', 'GUA-03', '2024-03-30', '2024-05-04', '2', '2', '213.21', 'no'),
  ('W-10257', '  Lucía  Ortiz Hernández', 'lucia.ortiz@example.com', '0034681959610', 'Valladolid', 'GRE-02', '2025-11-19', '2025-12-13', '1', '2', '91.99', 'si'),
  ('W-10371', 'Noa Díaz Marín', '', '0034685100294', 'Madrid', 'RIA-01', '2024-07-28', '2024-08-09', '3', '4', '379.60', 'si'),
  ('W-10265', 'Sara Moreno', '  sara.moreno54@example.org ', '+34 633 697 951', 'Ávila', 'PIC-02', '2024-02-04', '2024-02-09', '2', '6', '302.96', 'no'),
  ('W-10280', 'Inés Medina Delgado', 'INES.MEDINA@EXAMPLE.ORG', '667088785', 'Madrid', 'CAZ-01', '2025-09-14', '2025-09-20', '2', '2', '177.51', 'no'),
  ('W-10431', 'Nerea Ramírez Castro', 'nerea.ramirez62@example.net', '690 11 25 15', 'Valladolid', 'GUA-01', '2025-08-25', '2025-09-25', '2', '2', '180.94', 'no'),
  ('W-10162', 'Leo Álvarez Marín', 'Leo.alvarez@example.net', '675332571', 'Ávila', 'PIC-02', '2025-09-28', '2025-10-13', '2', '2', '166.39', 'no'),
  ('W-10081', 'Sergio Fernández Garrido', 'SERGIO.FERNANDEZ@EXAMPLE.COM', '644 22 48 52', 'Madrid', 'GUA-02', '2023-11-11', '2023-12-20', '2', '6', '289.63', 'no'),
  ('W-10370', 'Noa Díaz Marín', 'Noa.diaz@example.org', '+34 685 100 294', 'Madrid', 'RIA-02', '2023-11-15', '2023-12-20', '2', '4', '235.32', 'si'),
  ('W-10390', 'Hugo Marín Rubio', 'hugo.marin@example.com', '690 45 29 31', 'Getafe', 'CAZ-01', '2026-10-15', '2026-11-15', '1', '2', '113.44', 'si'),
  ('W-10001', 'Valeria Navarro Ortega', 'valeria.navarro94@example.net', '0034613998698', 'Segovia', 'GUA-02', '2023-09-19', '2023-10-29', '2', '4', '257.06', 'si'),
  ('W-10084', 'Sara Martín', 'sara.martin@example.org', '0034697804385', 'Ávila', 'PIC-01', '2024-01-08', '2024-01-26', '2', '6', '298.63', 'si'),
  ('W-10350', 'Sofía Romero Hernández', 'sofia.romero25@example.org', '638172168', 'Getafe', 'GRE-02', '2024-01-19', '2024-02-19', '1', '4', '113.77', 'si'),
  ('W-10425', 'Mario Ortiz Martínez', 'mario.ortiz@example.org', '606 41 97 11', 'Madrid', 'GUA-01', '2023-01-18', '2023-02-02', '2', '2', '206.60', 'si'),
  ('W-10194', 'Manuel Morales', 'MANUEL.MORALES@EXAMPLE.NET', '679 29 92 39', 'Alcalá de Henares', 'PIC-02', '2023-10-26', '2023-11-29', '1', '4', '137.84', 'no'),
  ('W-10187', 'Martina Hernández Sanz', 'MARTINA.HERNANDEZ5@EXAMPLE.NET', '+34 673 305 703', 'Madrid', 'VER-02', '2025-03-30', '2025-05-03', '2', '6', '315.97', 'si'),
  ('W-10420', 'Emma Martínez Ramírez', 'EMMA.MARTINEZ90@EXAMPLE.NET', '614-46-13-43', 'Madrid', 'GRE-01', '2025-11-22', '2025-12-10', '1', '2', '104.53', 'no'),
  ('W-10113', 'Sara Molina Marín', '', '637 29 87 11', 'Madrid', 'GRE-02', '2024-10-28', '2024-11-08', '1', '2', '105.20', 'si'),
  ('W-10357', 'David Martínez', 'DAVID.MARTINEZ@EXAMPLE.COM', '+34 676 287 204', 'Madrid', 'VER-01', '2024-02-11', '2024-03-05', '2', '2', '218.90', 'si'),
  ('W-10196', 'Martina Gómez Suárez', 'MARTINA.GOMEZ@EXAMPLE.ORG', '618-61-58-12', 'Ávila', 'CAZ-01', '2025-11-24', '2025-12-15', '2', '4', '269.55', 'no'),
  ('W-10344', 'Julia Muñoz Morales', 'julia.munoz@example.org', '+34 604 997 916', 'Alcalá de Henares', 'GUA-02', '2024-05-22', '2024-06-07', '1', '6', '201.60', 'no'),
  ('W-10013', 'Rubén Molina Delgado', 'RUBEN.MOLINA@EXAMPLE.ORG', '+34 653 477 876', 'Valladolid', 'RIA-02', '2024-07-02', '2024-07-16', '3', '2', '334.66', 'no'),
  ('W-10216', 'Carla Sánchez Domínguez', 'carla.sanchez84@example.com', '605 11 48 29', 'Madrid', 'GRE-02', '2024-02-18', '2024-02-27', '2', '4', '240.41', 'si'),
  ('W-10054', 'Irene Castro Martín', 'irene.castro49@example.net', '0034693215711', 'Salamanca', 'RIA-02', '2026-06-25', '2026-07-20', '2', '2', '215.79', 'si'),
  ('W-10347', 'Sergio Ruiz', '  sergio.ruiz95@example.net ', '670788745', 'Ávila', 'RIA-01', '2025-06-11', '2025-06-17', '1', '2', '98.49', 'no'),
  ('W-10143', 'Jorge Blanco Jiménez', 'JORGE.BLANCO26@EXAMPLE.NET', '684441930', 'Alcalá de Henares', 'RIA-02', '2024-02-09', '2024-03-11', '2', '2', '208.02', 'no'),
  ('W-10028', 'Daniela Díaz Moreno', '  daniela.diaz21@example.net ', '0034617568205', 'Madrid', 'GUA-01', '2024-10-17', '2024-11-02', '1', '2', '85.25', 'no'),
  ('W-10057', '  Elena  Jiménez Navarro', 'ELENA.JIMENEZ26@EXAMPLE.COM', '0034688557652', 'Toledo', 'GUA-01', '2024-08-06', '2024-08-17', '2', '2', '165.31', 'no'),
  ('W-10219', 'Inés Pérez Rubio', '  ines.perez@example.net ', '+34 682 386 135', 'Madrid', 'GRE-02', '2023-01-30', '2023-02-06', '2', '2', '204.19', 'si'),
  ('W-10207', 'Mateo Serrano Hernández', 'mateo.serrano13@example.net', '678 27 60 82', 'Ávila', 'VER-02', '2023-06-29', '2023-08-01', '1', '2', '99.76', 'no'),
  ('W-10179', 'Álvaro Ruiz Moreno', 'alvaro.ruiz93@example.net', '634 96 77 04', 'Guadalajara', 'VER-01', '2024-09-08', '2024-09-22', '2', '6', '298.01', 'no'),
  ('W-10191', 'Andrea González Fernández', 'Andrea.gonzalez97@example.com', '603004263', 'Getafe', 'CAZ-01', '2026-03-12', '2026-04-10', '2', '6', '399.27', 'no'),
  ('W-10366', '  Daniela  Pérez Romero', 'daniela.perez@example.org', '+34 662 032 588', 'Guadalajara', 'VER-02', '2025-07-05', '2025-08-12', '3', '2', '269.46', 'no'),
  ('W-10192', 'Martín Domínguez Ruiz', 'martin.dominguez@example.com', '630-12-67-08', 'Salamanca', 'GRE-02', '2026-07-24', '2026-08-29', '2', '2', '175.30', 'no'),
  ('W-10426', 'Nerea Rubio Rodríguez', 'nerea.rubio@example.org', '0034675142930', 'Madrid', 'VER-02', '2024-04-06', '2024-04-22', '2', '2', '203.06', 'si'),
  ('W-10106', 'Elena Castro Gil', 'ELENA.CASTRO@EXAMPLE.COM', '0034613006681', 'Valladolid', 'GUA-01', '2023-11-12', '2023-12-20', '2', '6', '300.20', 'no'),
  ('W-10117', 'Leo Romero Blanco', 'leo.romero@example.net', '644-79-67-45', 'Valladolid', 'GRE-01', '2024-01-15', '2024-02-05', '2', '4', '313.67', 'si'),
  ('W-10170', 'Sergio Suárez Suárez', 'sergio.suarez82@example.org', '+34 660 553 848', 'Guadalajara', 'GRE-02', '2026-03-20', '2026-04-05', '2', '2', '207.75', 'si'),
  ('W-10331', 'Noa Medina Martínez', 'noa.medina48@example.net', '636 75 12 72', 'Valladolid', 'RIA-01', '2024-03-07', '2024-04-09', '2', '6', '331.36', 'no'),
  ('W-10138', 'Marta Álvarez Serrano', 'marta.alvarez41@example.net', '635 16 19 94', 'Madrid', 'PIC-02', '2023-07-09', '2023-08-02', '1', '4', '140.49', 'si'),
  ('W-10122', 'Jorge Gómez Blanco', 'Jorge.gomez72@example.org', '670 94 09 85', 'Toledo', 'GUA-03', '2026-12-04', '2026-12-13', '1', '2', '105.36', 'no'),
  ('W-10341', 'Adrián Serrano Muñoz', 'ADRIAN.SERRANO@EXAMPLE.NET', '665351904', 'Segovia', 'CAZ-01', '2025-03-30', '2025-04-15', '2', '2', '229.99', 'no'),
  ('W-10288', 'Noa Gómez Blanco', '  noa.gomez16@example.net ', '674 51 43 51', 'Madrid', 'PIC-02', '2026-03-13', '2026-03-24', '1', '4', '142.76', 'si'),
  ('W-10460', 'Adrián Fernández Martínez', 'ADRIAN.FERNANDEZ@EXAMPLE.NET', '+34 677 446 512', 'Madrid', 'VER-02', '2024-08-28', '2024-09-28', '1', '4', '132.58', 'si'),
  ('W-10354', 'Paula García Ortega', 'PAULA.GARCIA56@EXAMPLE.ORG', '+34 602 320 930', 'Madrid', 'CAZ-01', '2026-02-20', '2026-03-16', '2', '4', '290.45', 'si'),
  ('W-10218', 'Inés Pérez', 'Ines.perez@example.net', '0034682386135', 'Madrid', 'CAZ-01', '2024-06-30', '2024-07-22', '2', '2', '230.01', 'si'),
  ('W-10037', 'Paula García', 'paula.garcia13@example.org', '660013041', 'Getafe', 'CAZ-01', '2026-07-03', '2026-08-08', '3', '2', '288.25', 'si'),
  ('W-10285', 'Martín Gutiérrez Domínguez', 'Martin.gutierrez@example.net', '+34 691 016 992', 'Valladolid', 'GUA-03', '2025-02-02', '2025-03-01', '1', '2', '84.89', 'si'),
  ('W-10319', 'Manuel Sanz Blanco', 'manuel.sanz91@example.net', '637689177', 'Segovia', 'GUA-03', '2023-09-25', '2023-10-30', '2', '6', '312.72', 'si'),
  ('W-10247', 'Carla Jiménez', 'carla.jimenez12@example.net', '638312947', 'Madrid', 'CAZ-01', '2024-03-10', '2024-03-26', '2', '2', '199.17', 'no'),
  ('W-10298', '  Óscar  Fernández Ruiz', 'OSCAR.FERNANDEZ40@EXAMPLE.COM', '610 52 86 59', 'Valladolid', 'CAZ-01', '2025-07-23', '2025-07-30', '1', '2', '99.19', 'no'),
  ('W-10318', 'Daniela Moreno Martínez', 'DANIELA.MORENO49@EXAMPLE.ORG', '657 06 01 69', 'Valladolid', 'RIA-01', '2024-07-25', '2024-08-06', '2', '2', '199.31', 'si'),
  ('W-10175', 'Valeria Álvarez Pérez', 'valeria.alvarez5@example.org', '+34 663 343 701', 'Madrid', 'PIC-02', '2024-07-18', '2024-08-05', '2', '2', '184.26', 'si'),
  ('W-10332', 'Noa Medina Martínez', 'noa.medina48@example.net', '636 75 12 72', 'Valladolid', 'RIA-01', '2026-04-27', '2026-05-06', '2', '6', '367.13', 'no'),
  ('W-10111', 'Lucía Medina Álvarez', 'lucia.medina@example.com', '616 34 99 92', 'Madrid', 'RIA-02', '2024-05-09', '2024-06-13', '2', '2', '226.39', 'si'),
  ('W-10264', '  Sara  Moreno Suárez', '', '0034633697951', 'Ávila', 'PIC-02', '2025-09-02', '2025-09-23', '2', '6', '349.40', 'no'),
  ('W-10226', 'Martín Rodríguez Alonso', '  martin.rodriguez55@example.net ', '665-70-96-05', 'Salamanca', 'PIC-01', '2023-04-08', '2023-04-25', '2', '2', '216.57', 'no'),
  ('W-10018', 'María Navarro Garrido', 'MARIA.NAVARRO77@EXAMPLE.COM', '+34 697 283 792', 'Salamanca', 'CAZ-01', '2025-08-06', '2025-08-28', '1', '2', '100.34', 'si'),
  ('W-10442', 'Diego Sánchez Hernández', 'DIEGO.SANCHEZ@EXAMPLE.ORG', '+34 678 538 129', 'Madrid', 'CAZ-01', '2025-05-14', '2025-05-31', '2', '4', '310.44', 'si'),
  ('W-10443', 'Diego Sánchez', 'DIEGO.SANCHEZX59@EXAMPLE.ORG', '678 53 81 29', 'Madrid', 'CAZ-01', '2024-09-10', '2024-10-20', '3', '2', '279.45', 'si'),
  ('W-10455', 'Rubén Fernández Domínguez', 'RUBEN.FERNANDEZX@EXAMPLE.ORG', '+34 647 196 683', 'Valladolid', 'PIC-02', '2026-05-14', '2026-06-14', '2', '4', '260.89', 'si'),
  ('W-10050', '  Diego  Medina Garrido', 'DIEGO.MEDINA@EXAMPLE.NET', '681-12-65-84', 'Madrid', 'RIA-01', '2024-03-16', '2024-03-31', '1', '2', '83.18', 'si'),
  ('W-10301', 'Nerea Delgado Castro', '', '630 22 65 49', 'Segovia', 'GRE-01', '2025-03-17', '2025-04-24', '3', '2', '270.33', 'si'),
  ('W-10185', '  Iván  García López', 'IVAN.GARCIA@EXAMPLE.NET', '600 52 00 70', 'Madrid', 'VER-02', '2025-03-14', '2025-04-16', '2', '4', '257.10', 'si'),
  ('W-10227', 'Martín Rodríguez Alonso', 'MARTIN.RODRIGUEZ55@EXAMPLE.NET', '665 70 96 05', 'Salamanca', 'PIC-01', '2023-07-09', '2023-08-14', '3', '2', '299.75', 'no'),
  ('W-10212', 'Elena Gómez Suárez', 'Elena.gomez@example.org', '0034665501351', 'Getafe', 'RIA-02', '2025-09-24', '2025-10-02', '2', '2', '177.02', 'no'),
  ('W-10129', 'Noa Vázquez Rodríguez', 'NOA.VAZQUEZ@EXAMPLE.ORG', '611 13 61 79', 'Segovia', 'RIA-01', '2024-03-15', '2024-04-13', '2', '2', '215.01', 'si'),
  ('W-10400', '  Sofía  Morales Torres', '', '622808569', 'Madrid', 'RIA-01', '2023-09-19', '2023-10-11', '2', '4', '293.20', 'no'),
  ('W-10119', 'Irene Alonso Gil', '  irene.alonso83@example.com ', '+34 652 136 295', 'Madrid', 'GRE-02', '2024-08-22', '2024-09-20', '2', '2', '204.21', 'si'),
  ('W-10449', '  Sara  Suárez Martínez', 'sara.suarezx64@example.org', '627 24 32 98', 'Salamanca', 'VER-02', '2024-12-24', '2025-02-01', '2', '2', '191.41', 'no'),
  ('W-10337', 'Carla Gómez Gutiérrez', 'Carla.gomez@example.org', '+34 690 047 184', 'Alcalá de Henares', 'VER-01', '2023-03-06', '2023-04-10', '3', '2', '344.63', 'si'),
  ('W-10286', 'Noa Gómez Blanco', 'noa.gomez16@example.net', '0034674514351', 'Madrid', 'RIA-02', '2024-08-14', '2024-09-23', '1', '4', '128.38', 'si'),
  ('W-10068', 'Irene Molina Ortega', 'IRENE.MOLINA20@EXAMPLE.COM', '+34 695 183 801', 'Getafe', 'CAZ-01', '2023-03-10', '2023-04-13', '1', '4', '112.41', 'si'),
  ('W-10440', 'Lucía Domínguez Romero', 'lucia.dominguez11@example.org', '0034659865846', 'Toledo', 'PIC-01', '2026-05-14', '2026-05-26', '2', '6', '320.22', 'si'),
  ('W-10441', 'Lucía Domínguez Romero', 'LUCIA.DOMINGUEZX@EXAMPLE.COM', '+34 659 865 846', 'Toledo', 'PIC-01', '2026-01-16', '2026-01-31', '2', '2', '187.97', 'si'),
  ('W-10147', 'Javier Fernández Pérez', 'javier.fernandez@example.com', '664644033', 'Alcalá de Henares', 'PIC-02', '2024-07-18', '2024-08-23', '2', '4', '279.36', 'si'),
  ('W-10118', 'Leo Romero Blanco', 'Leo.romero@example.net', '0034644796745', 'Valladolid', 'GRE-01', '2023-12-01', '2023-12-18', '2', '2', '206.83', 'si'),
  ('W-10045', 'Andrea Ramírez Garrido', '  andrea.ramirez@example.com ', '0034622808864', 'Madrid', 'GUA-01', '2025-03-24', '2025-04-29', '1', '6', '199.70', 'si'),
  ('W-10103', 'Iván Pérez Blanco', 'Ivan.perez@example.com', '605 78 03 70', 'Segovia', 'GUA-02', '2024-01-03', '2024-02-08', '2', '6', '345.17', 'si'),
  ('W-10043', 'Valeria Jiménez Núñez', 'VALERIA.JIMENEZ@EXAMPLE.ORG', '610285940', 'Madrid', 'CAZ-01', '2023-12-02', '2024-01-03', '2', '2', '197.10', 'si'),
  ('W-10020', 'Alba Marín Gutiérrez', 'alba.marin@example.com', '666 28 36 01', 'Segovia', 'RIA-02', '2025-02-21', '2025-04-02', '2', '4', '291.94', 'si'),
  ('W-10393', '  María  Medina Martín', 'Maria.medina5@example.org', '0034644081869', 'Toledo', 'VER-01', '2024-01-02', '2024-01-27', '3', '2', '292.22', 'si'),
  ('W-10042', 'Lucas Fernández Serrano', 'LUCAS.FERNANDEZ3@EXAMPLE.COM', '+34 645 414 659', 'Madrid', 'CAZ-01', '2024-03-13', '2024-04-21', '2', '2', '171.31', 'si'),
  ('W-10456', '  Lucas  García Núñez', 'Lucas.garcia9@example.net', '642-30-40-54', 'Madrid', 'GUA-03', '2023-02-02', '2023-03-06', '2', '6', '286.67', 'si'),
  ('W-10309', '  Andrea  Marín Ortiz', 'andrea.marin@example.net', '625-75-37-07', 'Guadalajara', 'VER-01', '2025-06-19', '2025-07-26', '3', '2', '312.93', 'no'),
  ('W-10181', '  Nerea  Molina Torres', 'Nerea.molina16@example.com', '+34 616 886 561', 'Guadalajara', 'GUA-03', '2023-10-18', '2023-10-28', '2', '6', '384.30', 'no'),
  ('W-10330', 'Noa Medina Martínez', 'NOA.MEDINA48@EXAMPLE.NET', '+34 636 751 272', 'Valladolid', 'GUA-02', '2025-03-05', '2025-03-19', '2', '2', '166.19', 'no'),
  ('W-10406', 'Alejandro Molina Ramos', 'ALEJANDRO.MOLINA@EXAMPLE.NET', '605 26 51 70', 'Alcalá de Henares', 'GUA-01', '2025-04-06', '2025-04-16', '2', '4', '248.45', 'si'),
  ('W-10361', 'Leo Ramos Serrano', 'LEO.RAMOS17@EXAMPLE.COM', '0034620559328', 'Madrid', 'CAZ-01', '2024-09-22', '2024-10-07', '1', '4', '113.42', 'no'),
  ('W-10294', 'Daniela Iglesias', 'DANIELA.IGLESIAS49@EXAMPLE.COM', '695-74-41-58', 'Guadalajara', 'GUA-03', '2025-12-01', '2025-12-21', '2', '6', '358.06', 'no'),
  ('W-10369', 'Noa Díaz Marín', 'noa.diaz@example.org', '685-10-02-94', 'Madrid', 'RIA-02', '2023-09-17', '2023-10-11', '2', '4', '249.81', 'si'),
  ('W-10074', 'Lucía Morales Vázquez', 'lucia.morales@example.org', '673-54-86-43', 'Getafe', 'PIC-02', '2024-10-30', '2024-12-08', '2', '2', '182.77', 'si'),
  ('W-10060', 'Lucas Ramírez Marín', 'Lucas.ramirez16@example.org', '632792645', 'Toledo', 'PIC-01', '2024-07-29', '2024-08-11', '2', '6', '326.81', 'no'),
  ('W-10230', 'Rubén Gutiérrez González', 'Ruben.gutierrez54@example.net', '672 05 68 32', 'Madrid', 'GRE-02', '2024-06-20', '2024-06-28', '3', '2', '252.72', 'no'),
  ('W-10041', 'Lucas Fernández Serrano', '  lucas.fernandez3@example.com ', '645414659', 'Madrid', 'PIC-01', '2024-06-18', '2024-07-18', '2', '4', '283.93', 'si');

-- reservas_telefono.csv: 123 filas
insert into source_telefono (id_llamada, nombre_cliente, movil, ciudad, casa_codigo, fecha_reserva, fecha_llegada, noches, personas, importe_eur) values
  ('T-5123', '+34 630 969 890', '', 'Ávila', 'VER-01', '09/09/2024', '12/10/2024', '1', '2', '84.82'),
  ('T-5066', 'MATEO RUIZ RAMOS', '+34 636 954 017', 'Alcalá de Henares', 'GUA-03', '17/11/2025', '25/11/2025', '1', '6', '183.35'),
  ('T-5059', 'PABLO MEDINA SANCHEZ', '670049745', 'Guadalajara', 'CAZ-01', '29/08/2024', '06/10/2024', '1', '2', '102.04'),
  ('T-5053', 'Mario Moreno Sánchez', '645 31 45 30', 'Segovia', 'RIA-01', '04/08/2023', '05/09/2023', '2', '2', '217.06'),
  ('T-5110', 'Valeria Navarro Ortega', '0034638502725', 'Segovia', 'VER-02', '08/01/2024', '29/01/2024', '3', '2', '252.84'),
  ('T-5082', 'ALEJANDRO NUNEZ GOMEZ', '0034663518960', 'Segovia', 'RIA-01', '06/09/2024', '01/10/2024', '1', '2', '114.15'),
  ('T-5034', 'INES GOMEZ SUAREZ', '+34 656 034 960', 'Alcalá de Henares', 'PIC-01', '02/09/2026', '08/10/2026', '1', '6', '162.61'),
  ('T-5114', 'Sergio Moreno Gómez', '619 87 44 69', 'Madrid', 'CAZ-01', '28/10/2026', '25/11/2026', '1', '6', '143.78'),
  ('T-5121', '+34 635 284 364', '', 'Segovia', 'GRE-02', '13/12/2024', '15/01/2025', '3', '2', '300.72'),
  ('T-5109', 'RUBEN MOLINA VAZQUEZ', '0034622204536', 'Alcalá de Henares', 'PIC-02', '19/09/2024', '03/10/2024', '2', '2', '194.94'),
  ('T-5036', 'Rubén Ramos López', '0034617857104', 'Madrid', 'VER-01', '17/06/2025', '02/07/2025', '2', '6', '286.08'),
  ('T-5001', 'LEO RAMOS SERRANO', '620-55-93-28', 'Madrid', 'CAZ-01', '10/10/2024', '04/11/2024', '2', '2', '215.12'),
  ('T-5089', 'Manuel Moreno Pérez', '664-87-40-20', 'Madrid', 'CAZ-01', '16/06/2024', '22/06/2024', '2', '4', '268.36'),
  ('T-5052', 'Mario Moreno Sánchez', '645 31 45 30', 'SEGOVIA', 'RIA-02', '03/06/2024', '08/06/2024', '2', '4', '314.43'),
  ('T-5102', 'NEREA RAMOS MARIN', '607-04-87-41', 'Guadalajara', 'GUA-03', '29/03/2026', '04/04/2026', '2', '2', '209.22'),
  ('T-5075', 'MARTINA GOMEZ MUNOZ', '624 26 93 01', 'Getafe', 'GRE-01', '04/06/2026', '23/06/2026', '3', '6', '586.90'),
  ('T-5002', 'Martina Martínez Álvarez', '+34 657 612 652', 'Toledo', 'GRE-01', '19/11/2026', '05/12/2026', '2', '4', '247.95'),
  ('T-5083', 'ELENA JIMENEZ GOMEZ', '603 27 08 73', 'Alcalá de Henares', 'RIA-01', '04/02/2024', '12/03/2024', '2', '2', '206.63'),
  ('T-5006', 'VALERIA ROMERO MUNOZ', '635 77 21 08', 'Madrid', 'GUA-01', '25/04/2025', '09/05/2025', '3', '4', '432.73'),
  ('T-5057', 'CLAUDIA ORTEGA RAMOS', '0034602671868', 'Getafe', 'RIA-02', '08/04/2025', '12/05/2025', '2', '2', '199.90'),
  ('T-5073', 'ELENA RAMOS SUAREZ', '0034665118580', 'Guadalajara', 'CAZ-01', '11/08/2023', '09/09/2023', '2', '2', '185.29'),
  ('T-5016', 'LEO TORRES RAMOS', '600110875', 'Madrid', 'VER-01', '08/07/2024', '06/08/2024', '1', '2', '92.60'),
  ('T-5063', 'VALERIA ALVAREZ MORENO', '661309636', 'Getafe', 'CAZ-01', '28/04/2023', '04/05/2023', '2', '4', '260.70'),
  ('T-5065', 'ALEJANDRO FERNANDEZ BLANCO', '644-81-49-98', 'Madrid', 'PIC-01', '05/12/2023', '10/01/2024', '2', '4', '261.50'),
  ('T-5018', 'HUGO MARIN RUBIO', '690-45-29-31', 'Getafe', 'GRE-02', '11/11/2024', '14/12/2024', '2', '2', '222.50'),
  ('T-5100', 'Sara Díaz Morales', '605 88 29 69', 'Madrid', 'PIC-02', '06/01/2025', '19/01/2025', '2', '2', '168.33'),
  ('T-5011', 'NEREA RODRIGUEZ NUNEZ', '+34 639 439 491', 'Segovia', 'VER-02', '20/04/2024', '25/04/2024', '3', '4', '367.00'),
  ('T-5078', 'Alba Vázquez Moreno', '0034695977338', 'Guadalajara', 'CAZ-01', '04/11/2025', '09/11/2025', '2', '2', '173.81'),
  ('T-5035', 'Inés Gómez Suárez', '+34 656 034 960', 'Alcalá de Henares', 'PIC-01', '22/03/2026', '06/04/2026', '2', '2', '167.37'),
  ('T-5046', 'Paula Díaz Vázquez', '649-36-86-36', 'Madrid', 'GRE-01', '17/08/2025', '19/09/2025', '1', '4', '133.51'),
  ('T-5019', 'HUGO MARIN RUBIO', '690-45-29-31', 'Getafe', 'GRE-01', '04/03/2025', '19/03/2025', '2', '4', '281.51'),
  ('T-5098', 'SERGIO MORENO HERNANDEZ', '650-61-32-07', 'Toledo', 'CAZ-01', '03/09/2026', '09/09/2026', '3', '2', '323.66'),
  ('T-5050', 'María Gutiérrez Fernández', '674-44-86-07', 'Alcalá de Henares', 'PIC-01', '14/08/2025', '16/09/2025', '2', '2', '225.02'),
  ('T-5003', 'DANIELA PEREZ ROMERO', '662-03-25-88', 'GUADALAJARA', 'GUA-03', '02/03/2024', '12/03/2024', '2', '4', '235.51'),
  ('T-5103', 'Nerea Ramos Marín', '+34 607 048 741', 'Guadalajara', 'VER-02', '08/08/2025', '14/09/2025', '3', '4', '445.86'),
  ('T-5021', 'Nerea Sanz Ramos', '+34 656 799 517', 'Ávila', 'GUA-03', '23/04/2023', '29/04/2023', '2', '4', '259.86'),
  ('T-5024', 'IRENE ALONSO VAZQUEZ', '+34 693 529 750', 'Getafe', 'PIC-02', '01/03/2026', '22/03/2026', '2', '2', '203.96'),
  ('T-5038', 'Nerea Suárez Delgado', '652-28-53-95', 'Alcalá de Henares', 'PIC-02', '26/05/2023', '02/06/2023', '1', '4', '143.05'),
  ('T-5026', 'SOFIA MORALES TORRES', '622-80-85-69', 'Madrid', 'PIC-02', '12/01/2024', '30/01/2024', '3', '2', '302.49'),
  ('T-5106', 'JORGE TORRES GUTIERREZ', '631 52 26 83', 'Madrid', 'RIA-02', '06/04/2025', '16/04/2025', '3', '2', '334.50'),
  ('T-5023', 'ALBA PEREZ GONZALEZ', '+34 672 575 509', 'Valladolid', 'PIC-01', '29/08/2023', '02/10/2023', '3', '6', '573.32'),
  ('T-5093', 'Lucas Blanco Alonso', '606817955', 'Salamanca', 'GUA-01', '26/05/2024', '05/07/2024', '1', '2', '109.32'),
  ('T-5095', 'Martina López Martín', '0034643544166', 'VALLADOLID', 'GUA-01', '12/01/2026', '29/01/2026', '2', '2', '210.53'),
  ('T-5008', 'SERGIO MARIN GIL', '695309552', 'Madrid', 'VER-02', '20/08/2023', '16/09/2023', '2', '2', '205.92'),
  ('T-5117', 'Daniela Blanco Ortega', '667-75-55-40', 'Getafe', 'CAZ-01', '30/08/2023', '15/09/2023', '3', '6', '566.26'),
  ('T-5040', 'Emma Martínez Ramírez', '614 46 13 43', 'Madrid', 'GRE-01', '15/03/2025', '13/04/2025', '3', '4', '384.27'),
  ('T-5013', 'ELENA TORRES GONZALEZ', '691-96-52-00', 'Madrid', 'GRE-02', '31/10/2025', '10/12/2025', '3', '2', '327.44'),
  ('T-5039', 'LEO NUNEZ DIAZ', '609-51-17-90', 'Madrid', 'CAZ-01', '13/07/2026', '25/07/2026', '2', '2', '171.15'),
  ('T-5056', 'CLAUDIA ORTEGA RAMOS', '+34 602 671 868', 'Getafe', 'CAZ-01', '12/08/2024', '11/09/2024', '1', '4', '115.67'),
  ('T-5022', 'Nerea Sanz Ramos', '0034656799517', 'Ávila', 'VER-02', '01/05/2024', '06/05/2024', '1', '4', '130.28'),
  ('T-5042', 'CLAUDIA MEDINA RAMIREZ', '+34 605 548 958', 'Madrid', 'PIC-02', '23/07/2024', '30/07/2024', '3', '2', '262.27'),
  ('T-5062', 'VALERIA ALVAREZ MORENO', '661 30 96 36', 'Getafe', 'PIC-01', '16/03/2024', '01/04/2024', '1', '2', '98.31'),
  ('T-5054', 'SARA MARTINEZ SANCHEZ', '+34 640 554 589', 'Valladolid', 'PIC-02', '04/07/2024', '28/07/2024', '2', '2', '190.16'),
  ('T-5064', 'Sergio Pérez Blanco', '+34 696 178 175', 'Madrid', 'GUA-01', '26/07/2025', '27/08/2025', '2', '4', '252.83'),
  ('T-5080', 'MARIA RAMIREZ GOMEZ', '654375149', 'Segovia', 'PIC-02', '04/06/2025', '23/06/2025', '2', '2', '169.60'),
  ('T-5015', 'María Hernández Gutiérrez', '676 41 52 49', 'Madrid', 'RIA-01', '07/04/2024', '12/05/2024', '2', '6', '378.93'),
  ('T-5090', 'EMMA MEDINA NAVARRO', '693826103', 'Madrid', 'RIA-02', '20/06/2023', '29/07/2023', '2', '4', '308.35'),
  ('T-5027', 'Sofía Morales Torres', '0034622808569', 'Madrid', 'PIC-02', '02/12/2025', '09/12/2025', '1', '4', '138.31'),
  ('T-5115', 'Javier Álvarez Ortiz', '0034664895307', 'Toledo', 'PIC-01', '26/03/2025', '07/04/2025', '2', '2', '199.16'),
  ('T-5067', 'CARLA MARIN NAVARRO', '614 25 10 59', 'Salamanca', 'RIA-01', '19/06/2024', '06/07/2024', '3', '2', '309.92'),
  ('T-5086', 'CARLA ORTEGA MEDINA', '0034617346252', 'Salamanca', 'GUA-02', '25/10/2026', '07/11/2026', '2', '2', '174.32'),
  ('T-5017', 'MARIA MEDINA PEREZ', '+34 637 910 172', 'Alcalá de Henares', 'PIC-01', '30/07/2024', '09/08/2024', '1', '4', '126.90'),
  ('T-5072', 'Diego Delgado Gil', '619-00-16-72', 'Valladolid', 'PIC-02', '18/06/2025', '25/06/2025', '2', '4', '232.66'),
  ('T-5033', 'RUBEN MEDINA GIL', '0034638648237', 'Alcalá de Henares', 'RIA-01', '12/02/2026', '08/03/2026', '1', '4', '121.87'),
  ('T-5028', 'MATEO ALONSO SERRANO', '+34 668 572 130', 'Madrid', 'RIA-01', '13/12/2025', '19/12/2025', '1', '2', '113.04'),
  ('T-5097', 'OSCAR LOPEZ RUIZ', '611 72 35 16', 'Alcalá de Henares', 'PIC-02', '21/07/2025', '09/08/2025', '1', '4', '139.71'),
  ('T-5116', 'Rubén Molina Delgado', '+34 620 219 511', 'Valladolid', 'GRE-01', '02/09/2026', '10/09/2026', '2', '2', '190.58'),
  ('T-5043', 'Claudia Medina Ramírez', '605548958', 'Madrid', 'PIC-01', '16/05/2023', '05/06/2023', '3', '2', '339.73'),
  ('T-5088', 'PABLO VAZQUEZ NUNEZ', '0034674076040', 'Segovia', 'PIC-01', '18/10/2023', '09/11/2023', '2', '2', '228.24'),
  ('T-5120', '+34 601 865 485', '', 'Getafe', 'PIC-02', '10/10/2023', '28/10/2023', '1', '4', '136.35'),
  ('T-5041', 'Emma Martínez Ramírez', '614461343', 'Madrid', 'GRE-02', '11/03/2025', '27/03/2025', '2', '2', '187.94'),
  ('T-5007', 'VALERIA ROMERO MUNOZ', '+34 635 772 108', 'Madrid', 'RIA-01', '14/06/2024', '08/07/2024', '2', '2', '214.44'),
  ('T-5045', 'PAULA DIAZ VAZQUEZ', '0034649368636', 'Madrid', 'GRE-02', '26/12/2025', '01/01/2026', '2', '2', '195.14'),
  ('T-5009', 'DAVID GOMEZ ORTIZ', '654-01-56-72', 'Ávila', 'VER-02', '25/03/2025', '01/05/2025', '1', '2', '95.70'),
  ('T-5079', 'Álvaro Ramírez Molina', '0034650486521', 'Guadalajara', 'VER-01', '03/09/2026', '25/09/2026', '2', '2', '198.19'),
  ('T-5122', '+34 667 223 353', '', 'Madrid', 'RIA-01', '24/04/2023', '02/05/2023', '3', '4', '393.38'),
  ('T-5044', 'IVAN RAMOS SANCHEZ', '+34 625 896 649', 'Toledo', 'CAZ-01', '13/06/2025', '07/07/2025', '2', '4', '237.27'),
  ('T-5076', 'Mario Navarro Ruiz', '+34 677 177 211', 'Segovia', 'GRE-02', '28/12/2023', '23/01/2024', '2', '4', '272.06'),
  ('T-5071', 'Diego Delgado Gil', '0034619001672', 'Valladolid', 'PIC-01', '27/04/2026', '03/06/2026', '3', '4', '343.12'),
  ('T-5031', 'ALEJANDRO MOLINA RAMOS', '605-26-51-70', 'Alcalá de Henares', 'GUA-03', '13/07/2025', '15/08/2025', '1', '2', '89.40'),
  ('T-5112', 'Paula Torres Martínez', '614-20-00-82', 'Segovia', 'CAZ-01', '28/09/2025', '24/10/2025', '1', '2', '107.63'),
  ('T-5118', '+34 687 119 727', '', 'Ávila', 'RIA-02', '05/09/2024', '12/10/2024', '2', '4', '302.22'),
  ('T-5004', 'DANIELA PEREZ ROMERO', '662 03 25 88', 'Guadalajara', 'VER-01', '02/02/2025', '12/02/2025', '3', '4', '448.37'),
  ('T-5068', 'CARLA MARIN NAVARRO', '614251059', 'Salamanca', 'RIA-01', '21/05/2024', '10/06/2024', '2', '6', '387.32'),
  ('T-5029', 'MATEO ALONSO SERRANO', '668-57-21-30', 'Madrid', 'GUA-03', '30/09/2026', '05/11/2026', '2', '2', '222.27'),
  ('T-5051', 'MARIA GUTIERREZ FERNANDEZ', '+34 674 448 607', 'Alcalá de Henares', 'CAZ-01', '04/11/2025', '02/12/2025', '2', '4', '279.14'),
  ('T-5081', 'ALEJANDRO NUNEZ GOMEZ', '663518960', 'Segovia', 'GUA-01', '04/08/2024', '04/09/2024', '2', '2', '170.63'),
  ('T-5048', 'Mario Ortiz Martínez', '606419711', 'Madrid', 'GUA-03', '06/09/2023', '07/10/2023', '3', '4', '455.73'),
  ('T-5101', 'Sara Díaz Morales', '605882969', 'Madrid', 'PIC-02', '05/05/2026', '06/06/2026', '3', '4', '429.39'),
  ('T-5108', 'RUBEN MOLINA VAZQUEZ', '622-20-45-36', 'Alcalá de Henares', 'GUA-03', '01/06/2024', '30/06/2024', '1', '6', '195.67'),
  ('T-5070', 'DANIEL MARTIN SUAREZ', '607 38 66 34', 'Getafe', 'GUA-03', '05/04/2024', '14/04/2024', '2', '4', '300.89'),
  ('T-5094', 'SERGIO PEREZ GARRIDO', '604 57 55 60', 'MADRID', 'VER-02', '07/03/2025', '07/04/2025', '3', '2', '342.77'),
  ('T-5069', 'OSCAR MOLINA BLANCO', '632 98 83 47', 'Getafe', 'GUA-02', '19/04/2025', '04/05/2025', '2', '4', '263.12'),
  ('T-5077', 'Elena Rodríguez Martínez', '+34 630 407 336', 'Salamanca', 'PIC-01', '20/11/2024', '04/12/2024', '2', '6', '290.02'),
  ('T-5014', 'MARIA HERNANDEZ GUTIERREZ', '0034676415249', 'Madrid', 'RIA-01', '15/01/2024', '08/02/2024', '3', '2', '286.29'),
  ('T-5074', 'MATEO RODRIGUEZ NUNEZ', '0034644448020', 'Madrid', 'GRE-01', '03/01/2024', '05/02/2024', '1', '4', '148.22'),
  ('T-5084', 'ELENA JIMENEZ GOMEZ', '603 27 08 73', 'Alcalá de Henares', 'RIA-02', '15/10/2025', '04/11/2025', '2', '4', '226.49'),
  ('T-5012', 'PAULA ALVAREZ MORALES', '0034649920404', 'Segovia', 'VER-01', '07/04/2025', '29/04/2025', '2', '4', '299.88'),
  ('T-5049', 'NEREA RUBIO RODRIGUEZ', '+34 675 142 930', 'Madrid', 'VER-02', '31/10/2023', '15/11/2023', '2', '2', '198.70'),
  ('T-5055', 'NEREA RAMIREZ CASTRO', '+34 690 112 515', 'Valladolid', 'VER-01', '22/03/2026', '25/04/2026', '2', '6', '331.87'),
  ('T-5107', 'JORGE TORRES GUTIERREZ', '+34 631 522 683', 'Madrid', 'PIC-02', '26/02/2025', '02/04/2025', '3', '4', '385.90'),
  ('T-5020', 'María Medina Martín', '0034644081869', 'Toledo', 'VER-01', '20/12/2023', '15/01/2024', '3', '2', '268.28'),
  ('T-5096', 'Óscar López Ruiz', '611-72-35-16', 'Alcalá de Henares', 'GRE-01', '20/01/2025', '05/02/2025', '2', '2', '211.91'),
  ('T-5025', 'Nerea Romero Rodríguez', '+34 614 381 596', 'ALCALÁ DE HENARES', 'PIC-02', '03/05/2025', '07/06/2025', '2', '2', '175.72'),
  ('T-5119', '+34 695 846 164', '', 'TOLEDO', 'RIA-01', '30/10/2023', '26/11/2023', '3', '2', '292.22'),
  ('T-5037', 'Rubén Ramos López', '+34 617 857 104', 'Madrid', 'RIA-01', '22/04/2026', '05/05/2026', '2', '2', '192.00'),
  ('T-5010', 'Daniela Pérez Gil', '+34 644 558 419', 'Segovia', 'GRE-02', '30/07/2024', '02/09/2024', '1', '4', '112.33'),
  ('T-5111', 'Óscar Martínez Pérez', '692759527', 'Getafe', 'GUA-03', '29/04/2024', '17/05/2024', '2', '2', '167.76'),
  ('T-5047', 'MARTINA SERRANO GUTIERREZ', '0034673596485', 'Madrid', 'GRE-01', '28/08/2024', '03/09/2024', '3', '2', '277.99'),
  ('T-5099', 'DIEGO DIAZ LOPEZ', '0034646237467', 'Alcalá de Henares', 'GUA-01', '04/06/2025', '04/07/2025', '3', '2', '290.95'),
  ('T-5104', 'SERGIO GARRIDO SUAREZ', '602-62-72-74', 'Ávila', 'GUA-01', '09/05/2025', '02/06/2025', '3', '2', '335.63'),
  ('T-5113', 'Daniel Marín Ortiz', '614 76 25 31', 'Valladolid', 'GRE-02', '03/09/2026', '15/09/2026', '3', '4', '439.59'),
  ('T-5092', 'Andrea Navarro Hernández', '0034602167309', 'Toledo', 'GRE-02', '01/08/2023', '05/09/2023', '2', '6', '290.14'),
  ('T-5060', 'Sofía Castro Martínez', '+34 618 722 265', 'Segovia', 'RIA-01', '14/06/2024', '21/06/2024', '2', '2', '191.56'),
  ('T-5087', 'ADRIAN FERNANDEZ LOPEZ', '690-31-08-32', 'Getafe', 'RIA-01', '24/11/2023', '02/01/2024', '1', '4', '134.81'),
  ('T-5005', 'Noa Díaz Marín', '685100294', 'Madrid', 'RIA-02', '29/10/2024', '19/11/2024', '2', '2', '229.76'),
  ('T-5061', 'PAULA MUNOZ RUBIO', '+34 636 556 943', 'Ávila', 'PIC-02', '04/07/2026', '24/07/2026', '1', '2', '88.17'),
  ('T-5091', 'Lucía Molina Garrido', '674 62 09 68', 'Madrid', 'VER-02', '31/12/2025', '06/01/2026', '2', '4', '279.57'),
  ('T-5058', 'PABLO MEDINA SANCHEZ', '670-04-97-45', 'Guadalajara', 'CAZ-01', '09/05/2025', '21/05/2025', '3', '6', '484.80'),
  ('T-5030', 'ALEJANDRO MOLINA RAMOS', '605 26 51 70', 'ALCALÁ DE HENARES', 'GUA-02', '03/06/2024', '13/07/2024', '1', '2', '114.99'),
  ('T-5085', 'CARLA ORTEGA MEDINA', '+34 617 346 252', 'Salamanca', 'GUA-03', '12/06/2024', '06/07/2024', '1', '2', '90.86'),
  ('T-5105', 'MARIO DOMINGUEZ DOMINGUEZ', '609 64 59 90', 'ALCALÁ DE HENARES', 'GRE-01', '24/01/2024', '24/02/2024', '2', '2', '180.43'),
  ('T-5032', 'RUBEN MEDINA GIL', '+34 638 648 237', 'Alcalá de Henares', 'VER-01', '28/01/2026', '09/02/2026', '2', '2', '219.65');

-- newsletter.csv: 170 filas
insert into source_newsletter (suscripcion_id, email, zona_interes, fecha_alta, estado, fecha_baja) values
  ('N-0025', 'nerea.diaz48@example.com', 'Sierra de Ayllón', '2025-11-11', 'alta', ''),
  ('N-0150', 'Julia.perez32@example.com', 'Sierra de Guadarrama', '2024-10-15', 'alta', ''),
  ('N-0034', 'Daniela.moreno49@example.org', 'Sierra de Ayllón', '2023-05-13', 'alta', ''),
  ('N-0165', 'nerea.dominguez55@example.com', 'Sierra de Cazorla', '2025-10-20', 'alta', ''),
  ('N-0033', 'JULIA.DELGADO@EXAMPLE.ORG', 'Sierra de Cazorla', '2025-04-21', 'alta', ''),
  ('N-0083', 'JAVIER.MEDINA23@EXAMPLE.NET', 'Picos de Europa', '2026-09-17', 'alta', ''),
  ('N-0057', 'PAULA.DIAZ96@EXAMPLE.NET', 'Sierra de Gredos', '2025-02-13', 'alta', ''),
  ('N-0117', 'alvaro.sanchez@example.com', 'Sierra de Ayllón', '2024-12-16', 'alta', ''),
  ('N-0054', '  david.martinez@example.com ', 'La Vera', '2025-06-24', 'alta', ''),
  ('N-0068', 'Claudia.gutierrez75@example.com', 'Picos de Europa', '2023-10-02', 'alta', ''),
  ('N-0066', '  david.nunez13@example.org ', 'Sierra de Ayllón', '2026-10-23', 'alta', ''),
  ('N-0089', 'javier.nunez@example.com', 'Sierra de Ayllón', '2023-10-16', 'alta', ''),
  ('N-0087', 'hugo.gutierrez@example.com', '', '2025-08-06', 'alta', ''),
  ('N-0048', 'SERGIO.RUIZ95@EXAMPLE.NET', 'Sierra de Guadarrama', '2024-05-14', 'alta', ''),
  ('N-0024', 'NEREA.DELGADO@EXAMPLE.COM', 'Picos de Europa', '2024-10-15', 'alta', ''),
  ('N-0110', 'Nerea.morales77@example.com', 'Sierra de Guadarrama', '2025-06-21', 'alta', ''),
  ('N-0047', 'julia.munoz@example.org', 'Sierra de Guadarrama', '2024-08-26', 'alta', ''),
  ('N-0145', 'sara.martin78@example.org', 'La Vera', '2026-03-27', 'alta', ''),
  ('N-0164', 'julia.sanz68@example.com', 'Sierra de Guadarrama', '2024-07-24', 'alta', ''),
  ('N-0038', 'marta.alvarez@example.com', 'Sierra de Ayllón', '2024-05-04', 'alta', ''),
  ('N-0152', '  mario.serrano67@example.com ', '', '2026-03-19', 'alta', ''),
  ('N-0014', '  manuel.jimenez6@example.org ', '', '2026-11-23', 'alta', ''),
  ('N-0120', 'paula.sanz47@example.net', 'Sierra de Gredos', '2026-07-04', 'alta', ''),
  ('N-0021', '  alba.vazquez51@example.net ', 'Picos de Europa', '2023-09-15', 'alta', ''),
  ('N-0096', 'adrian.delgado47@example.com', 'Sierra de Gredos', '2023-04-29', 'baja', '2023-10-15'),
  ('N-0138', 'paula.gil@example.org', '', '2026-06-20', 'alta', ''),
  ('N-0050', 'Sofia.romero25@example.org', 'Sierra de Gredos', '2025-12-15', 'alta', ''),
  ('N-0094', 'javier.medina24@example.com', '', '2024-07-18', 'alta', ''),
  ('N-0058', 'MARTINA.SERRANO19@EXAMPLE.NET', 'Sierra de Gredos', '2026-05-09', 'alta', ''),
  ('N-0084', '  andrea.fernandez@example.com ', 'La Vera', '2026-01-24', 'alta', ''),
  ('N-0160', 'nerea.perez9@example.net', 'Sierra de Ayllón', '2026-10-15', 'alta', ''),
  ('N-0113', 'DANIEL.VAZQUEZ67@EXAMPLE.NET', 'Sierra de Guadarrama', '2025-07-16', 'alta', ''),
  ('N-0078', 'mario.alonso@example.com', '', '2025-07-28', 'alta', ''),
  ('N-0170', '  elena.ruiz4@example.com ', 'Sierra de Cazorla', '2025-09-18', 'alta', ''),
  ('N-0037', 'NEREA.SANCHEZ55@EXAMPLE.NET', 'Picos de Europa', '2025-01-12', 'alta', ''),
  ('N-0143', 'Leo.molina@example.org', 'Sierra de Guadarrama', '2026-07-13', 'alta', ''),
  ('N-0140', 'SOFIA.RUIZ51@EXAMPLE.NET', '', '2023-05-19', 'alta', ''),
  ('N-0168', 'HUGO.LOPEZ@EXAMPLE.ORG', 'Sierra de Cazorla', '2023-07-05', 'alta', ''),
  ('N-0153', 'alejandro.lopez55@example.org', 'La Vera', '2024-08-03', 'alta', ''),
  ('N-0123', '  alvaro.navarro33@example.com ', 'Sierra de Cazorla', '2024-05-10', 'alta', ''),
  ('N-0099', 'maria.moreno@example.com', 'Sierra de Ayllón', '2025-02-11', 'alta', ''),
  ('N-0030', 'JAVIER.RAMOS64@EXAMPLE.COM', 'Sierra de Cazorla', '2023-09-11', 'alta', ''),
  ('N-0128', '  sofia.garcia65@example.org ', '', '2024-06-21', 'alta', ''),
  ('N-0003', 'MARTA.ALVAREZ47@EXAMPLE.ORG', 'Sierra de Guadarrama', '2026-07-17', 'alta', ''),
  ('N-0107', '  alvaro.fernandez90@example.com ', 'Sierra de Guadarrama', '2024-01-06', 'alta', ''),
  ('N-0116', 'JULIA.IGLESIAS@EXAMPLE.COM', 'La Vera', '2025-03-02', 'alta', ''),
  ('N-0158', '  elena.jimenez76@example.com ', 'Picos de Europa', '2025-05-02', 'alta', ''),
  ('N-0002', 'Sara.moreno54@example.org', 'Picos de Europa', '2026-04-16', 'alta', ''),
  ('N-0019', 'alejandro.romero@example.net', 'Picos de Europa', '2026-09-20', 'baja', '2026-12-13'),
  ('N-0029', 'andrea.marin@example.net', 'La Vera', '2025-06-06', 'alta', ''),
  ('N-0052', 'SOFIA.GONZALEZ69@EXAMPLE.NET', 'La Vera', '2024-08-15', 'alta', ''),
  ('N-0026', 'ANDREA.ALVAREZ@EXAMPLE.NET', 'Sierra de Gredos', '2026-02-23', 'alta', ''),
  ('N-0023', 'Mario.moreno@example.net', 'Picos de Europa', '2023-03-13', 'alta', ''),
  ('N-0059', 'mario.ortiz@example.org', 'Sierra de Guadarrama', '2023-11-17', 'alta', ''),
  ('N-0161', 'ivan.munoz41@example.net', '', '2026-04-12', 'alta', ''),
  ('N-0076', 'lucia.jimenez39@example.net', 'Sierra de Gredos', '2026-02-13', 'alta', ''),
  ('N-0126', 'carla.morales25@example.com', 'Sierra de Cazorla', '2024-11-15', 'alta', ''),
  ('N-0012', '  ines.medina@example.org ', '', '2025-10-16', 'alta', ''),
  ('N-0045', 'Ruben.dominguez@example.com', 'Sierra de Gredos', '2026-06-05', 'alta', ''),
  ('N-0071', 'claudia.serrano98@example.org', '', '2024-11-04', 'alta', ''),
  ('N-0163', 'SOFIA.DOMINGUEZ@EXAMPLE.COM', '', '2023-12-31', 'baja', '2024-02-07'),
  ('N-0062', 'MARIO.MORENO20@EXAMPLE.ORG', '', '2024-02-14', 'baja', '2024-03-30'),
  ('N-0137', 'INES.MARIN@EXAMPLE.ORG', 'La Vera', '2023-09-24', 'alta', ''),
  ('N-0151', 'DANIEL.GUTIERREZ37@EXAMPLE.ORG', 'Sierra de Ayllón', '2026-10-14', 'alta', ''),
  ('N-0077', '  david.sanchez79@example.com ', 'Picos de Europa', '2024-07-17', 'alta', ''),
  ('N-0155', 'carla.torres@example.net', '', '2024-12-09', 'alta', ''),
  ('N-0022', 'OSCAR.FERNANDEZ40@EXAMPLE.COM', 'Sierra de Ayllón', '2026-10-12', 'baja', '2026-12-13'),
  ('N-0148', 'david.gonzalez83@example.net', 'La Vera', '2026-09-07', 'alta', ''),
  ('N-0074', '  alejandro.martinez53@example.org ', '', '2025-12-31', 'alta', ''),
  ('N-0134', 'Paula.perez45@example.com', 'La Vera', '2025-12-01', 'alta', ''),
  ('N-0111', 'ELENA.DOMINGUEZ91@EXAMPLE.ORG', 'Picos de Europa', '2024-08-25', 'alta', ''),
  ('N-0013', '  marta.delgado@example.com ', '', '2025-02-14', 'alta', ''),
  ('N-0169', 'lucas.blanco3@example.com', 'La Vera', '2024-07-14', 'alta', ''),
  ('N-0032', 'Daniela.navarro3@example.net', '', '2026-10-20', 'alta', ''),
  ('N-0065', 'Claudia.ortega@example.net', '', '2025-03-15', 'baja', '2025-09-16'),
  ('N-0007', 'MARIA.GUTIERREZ82@EXAMPLE.ORG', 'Picos de Europa', '2024-04-08', 'alta', ''),
  ('N-0046', 'ADRIAN.SERRANO@EXAMPLE.NET', 'Sierra de Cazorla', '2023-03-14', 'alta', ''),
  ('N-0055', '  diego.ortiz@example.com ', 'Sierra de Guadarrama', '2025-06-21', 'alta', ''),
  ('N-0135', 'Diego.gonzalez5@example.net', 'Sierra de Ayllón', '2023-05-13', 'baja', '2023-11-06'),
  ('N-0125', 'SERGIO.SANZ57@EXAMPLE.COM', 'La Vera', '2023-12-15', 'alta', ''),
  ('N-0124', 'IVAN.SERRANO57@EXAMPLE.ORG', 'Sierra de Guadarrama', '2023-10-26', 'alta', ''),
  ('N-0035', '  manuel.sanz91@example.net ', 'La Vera', '2026-11-16', 'alta', ''),
  ('N-0141', 'PABLO.SERRANO@EXAMPLE.NET', 'Sierra de Gredos', '2023-10-10', 'alta', ''),
  ('N-0049', 'Ivan.garrido97@example.com', 'Sierra de Gredos', '2024-10-26', 'alta', ''),
  ('N-0093', 'OSCAR.GOMEZ@EXAMPLE.ORG', '', '2026-10-08', 'alta', ''),
  ('N-0011', 'JORGE.GIL53@EXAMPLE.COM', 'Sierra de Guadarrama', '2025-08-10', 'alta', ''),
  ('N-0082', 'Manuel.ramos29@example.net', 'Sierra de Guadarrama', '2025-05-17', 'alta', ''),
  ('N-0127', 'Marta.hernandez@example.net', 'Sierra de Guadarrama', '2025-09-03', 'alta', ''),
  ('N-0112', 'valeria.gomez86@example.net', 'Sierra de Cazorla', '2023-05-08', 'alta', ''),
  ('N-0008', 'nerea.hernandez49@example.net', 'La Vera', '2025-05-08', 'alta', ''),
  ('N-0092', 'Claudia.sanz@example.org', 'Sierra de Ayllón', '2025-08-05', 'alta', ''),
  ('N-0115', 'Mateo.ramos@example.net', 'Sierra de Guadarrama', '2026-07-29', 'alta', ''),
  ('N-0020', 'DANIELA.IGLESIAS49@EXAMPLE.COM', 'Sierra de Guadarrama', '2024-12-09', 'alta', ''),
  ('N-0095', 'PABLO.SERRANO78@EXAMPLE.NET', '', '2026-04-25', 'baja', '2026-08-08'),
  ('N-0031', 'MARIA.ROMERO@EXAMPLE.COM', 'Sierra de Ayllón', '2025-02-17', 'alta', ''),
  ('N-0157', '  leo.gutierrez90@example.com ', 'Sierra de Ayllón', '2026-06-06', 'alta', ''),
  ('N-0060', 'Nerea.rubio@example.org', 'La Vera', '2024-01-17', 'alta', ''),
  ('N-0101', 'LUCAS.BLANCO@EXAMPLE.NET', '', '2024-05-18', 'alta', ''),
  ('N-0017', 'mario.blanco@example.com', '', '2026-08-19', 'alta', ''),
  ('N-0167', 'martin.romero@example.org', 'Sierra de Gredos', '2023-06-11', 'alta', ''),
  ('N-0067', 'pablo.rodriguez@example.org', 'Sierra de Ayllón', '2025-01-23', 'alta', ''),
  ('N-0070', 'mario.vazquez@example.org', 'Sierra de Guadarrama', '2024-09-08', 'alta', ''),
  ('N-0109', '  leo.fernandez@example.net ', 'Sierra de Guadarrama', '2023-09-24', 'alta', ''),
  ('N-0102', 'EMMA.ROMERO25@EXAMPLE.COM', 'Sierra de Ayllón', '2024-08-26', 'alta', ''),
  ('N-0146', 'JORGE.DOMINGUEZ@EXAMPLE.NET', 'Picos de Europa', '2024-08-11', 'alta', ''),
  ('N-0122', '  martina.hernandez@example.org ', 'Sierra de Ayllón', '2024-04-25', 'alta', ''),
  ('N-0036', 'ines.gomez32@example.org', 'Sierra de Ayllón', '2024-11-22', 'alta', ''),
  ('N-0149', 'Ivan.nunez@example.org', 'La Vera', '2025-11-28', 'baja', '2026-03-12'),
  ('N-0106', 'Sofia.martinez@example.org', 'Sierra de Gredos', '2026-05-10', 'alta', ''),
  ('N-0159', 'IRENE.IGLESIAS@EXAMPLE.COM', 'Sierra de Gredos', '2023-11-30', 'alta', ''),
  ('N-0080', 'Noa.gil@example.com', 'Sierra de Cazorla', '2026-11-22', 'alta', ''),
  ('N-0053', 'Paula.garcia56@example.org', 'Sierra de Cazorla', '2026-09-05', 'alta', ''),
  ('N-0104', '  claudia.rodriguez@example.com ', '', '2025-04-13', 'alta', ''),
  ('N-0103', '  nerea.serrano30@example.com ', '', '2023-09-07', 'alta', ''),
  ('N-0018', '  nerea.vazquez2@example.com ', 'La Vera', '2024-01-19', 'alta', ''),
  ('N-0063', 'SARA.MARTINEZ@EXAMPLE.ORG', 'Picos de Europa', '2025-10-21', 'alta', ''),
  ('N-0119', 'lucia.blanco27@example.com', 'Picos de Europa', '2024-01-23', 'alta', ''),
  ('N-0166', 'Maria.dominguez85@example.com', 'Sierra de Guadarrama', '2024-01-14', 'alta', ''),
  ('N-0061', 'MARIA.GUTIERREZ11@EXAMPLE.ORG', 'Sierra de Cazorla', '2024-09-10', 'alta', ''),
  ('N-0139', 'lucia.ortega@example.org', 'La Vera', '2023-11-11', 'alta', ''),
  ('N-0114', 'lucia.lopez57@example.org', '', '2026-03-07', 'alta', ''),
  ('N-0144', 'Daniela.rodriguez68@example.net', 'Sierra de Cazorla', '2023-12-01', 'alta', ''),
  ('N-0091', '  ivan.lopez80@example.com ', 'Sierra de Ayllón', '2023-10-29', 'alta', ''),
  ('N-0090', 'Pablo.moreno9@example.net', 'Sierra de Gredos', '2024-06-07', 'alta', ''),
  ('N-0118', 'julia.ruiz7@example.org', 'La Vera', '2023-07-16', 'alta', ''),
  ('N-0004', 'Alba.navarro4@example.org', 'La Vera', '2024-07-26', 'alta', ''),
  ('N-0015', '  martin.gutierrez@example.net ', 'Sierra de Guadarrama', '2025-01-25', 'alta', ''),
  ('N-0086', 'noa.medina67@example.com', 'La Vera', '2025-10-03', 'alta', ''),
  ('N-0121', 'nerea.suarez94@example.com', 'Sierra de Gredos', '2025-04-24', 'alta', ''),
  ('N-0100', 'sofia.munoz@example.com', 'La Vera', '2024-06-29', 'alta', ''),
  ('N-0132', 'RUBEN.ALVAREZ@EXAMPLE.ORG', 'Sierra de Cazorla', '2025-05-13', 'alta', ''),
  ('N-0005', 'DAVID.VAZQUEZ83@EXAMPLE.NET', '', '2023-09-06', 'alta', ''),
  ('N-0043', 'javier.rubio89@example.org', 'Sierra de Gredos', '2024-04-24', 'alta', ''),
  ('N-0133', 'ADRIAN.GOMEZ33@EXAMPLE.ORG', 'Sierra de Cazorla', '2024-08-30', 'alta', ''),
  ('N-0131', 'daniel.romero@example.com', 'Sierra de Guadarrama', '2025-02-22', 'alta', ''),
  ('N-0006', 'Alvaro.nunez25@example.net', 'Sierra de Gredos', '2024-10-21', 'alta', ''),
  ('N-0009', 'Emma.romero71@example.com', 'Sierra de Guadarrama', '2024-01-04', 'alta', ''),
  ('N-0147', '  daniel.nunez@example.net ', 'Sierra de Ayllón', '2026-05-02', 'alta', ''),
  ('N-0105', 'INES.LOPEZ53@EXAMPLE.NET', 'Sierra de Guadarrama', '2023-11-06', 'alta', ''),
  ('N-0136', 'claudia.gonzalez85@example.com', 'La Vera', '2026-01-23', 'alta', ''),
  ('N-0088', 'martin.castro@example.org', 'Sierra de Gredos', '2026-06-17', 'alta', ''),
  ('N-0051', 'Daniela.serrano37@example.net', 'Sierra de Cazorla', '2025-08-14', 'alta', ''),
  ('N-0156', 'david.rodriguez46@example.org', 'Sierra de Ayllón', '2026-06-26', 'alta', ''),
  ('N-0129', 'Mateo.martin70@example.com', '', '2025-01-10', 'alta', ''),
  ('N-0040', 'NOA.MEDINA48@EXAMPLE.NET', 'Sierra de Ayllón', '2024-01-09', 'alta', ''),
  ('N-0154', '  alvaro.medina@example.net ', 'La Vera', '2024-04-18', 'baja', '2024-05-09'),
  ('N-0039', 'marta.rubio65@example.org', 'Sierra de Guadarrama', '2025-02-06', 'baja', '2025-05-04'),
  ('N-0073', 'Marta.lopez7@example.net', 'Sierra de Gredos', '2026-11-30', 'alta', ''),
  ('N-0072', '  jorge.gonzalez4@example.com ', 'Sierra de Cazorla', '2025-08-17', 'alta', ''),
  ('N-0044', 'Carla.gomez@example.org', 'Sierra de Gredos', '2024-09-14', 'alta', ''),
  ('N-0075', 'julia.suarez16@example.com', 'Sierra de Guadarrama', '2023-06-18', 'baja', '2024-04-09'),
  ('N-0081', 'sergio.alvarez62@example.net', 'Sierra de Cazorla', '2024-04-16', 'alta', ''),
  ('N-0130', 'NEREA.GOMEZ@EXAMPLE.ORG', 'La Vera', '2025-05-20', 'alta', ''),
  ('N-0028', 'ALEJANDRO.ORTEGA96@EXAMPLE.ORG', 'La Vera', '2024-06-20', 'alta', ''),
  ('N-0027', '  ruben.castro@example.org ', 'Sierra de Ayllón', '2026-01-13', 'alta', ''),
  ('N-0041', 'PABLO.NAVARRO@EXAMPLE.ORG', 'Sierra de Cazorla', '2023-10-01', 'alta', ''),
  ('N-0010', 'ivan.rodriguez67@example.net', 'Sierra de Ayllón', '2025-07-27', 'baja', '2026-04-19'),
  ('N-0142', '  alba.navarro93@example.com ', 'Sierra de Ayllón', '2026-01-05', 'alta', ''),
  ('N-0064', 'NEREA.RAMIREZ62@EXAMPLE.NET', 'Sierra de Guadarrama', '2025-05-02', 'baja', '2025-08-30'),
  ('N-0162', '  sofia.navarro@example.org ', 'La Vera', '2026-02-20', 'alta', ''),
  ('N-0098', 'SOFIA.GUTIERREZ4@EXAMPLE.NET', 'Sierra de Gredos', '2023-05-18', 'alta', ''),
  ('N-0001', '  lucas.alonso37@example.com ', 'La Vera', '2024-03-15', 'alta', ''),
  ('N-0069', 'INES.ROMERO29@EXAMPLE.ORG', 'Sierra de Ayllón', '2025-02-10', 'alta', ''),
  ('N-0042', 'Manuel.sanz49@example.com', '', '2025-12-23', 'alta', ''),
  ('N-0108', '  lucas.delgado@example.org ', 'Sierra de Ayllón', '2023-06-03', 'alta', ''),
  ('N-0016', 'Noa.gomez16@example.net', 'Picos de Europa', '2023-04-15', 'alta', ''),
  ('N-0085', 'IRENE.RAMOS54@EXAMPLE.COM', '', '2024-07-13', 'alta', ''),
  ('N-0056', 'Ivan.ramos92@example.com', 'Sierra de Cazorla', '2026-10-29', 'baja', '2026-12-13'),
  ('N-0079', 'daniela.gutierrez@example.org', 'Sierra de Guadarrama', '2026-06-29', 'alta', ''),
  ('N-0097', '  alvaro.lopez@example.org ', 'Sierra de Guadarrama', '2023-04-25', 'alta', '');
-- =====================================================================
-- Finde Rural · Normalizacion, resolucion de identidad, perfil, segmentos y calidad
-- Ejecutar despues de 01_schema.sql y 02_seed.sql. Se puede ejecutar varias veces.
-- Al final: select run_identity_resolution();
-- =====================================================================

-- =====================================================================
-- A. NORMALIZACION: funciones puras. Si un valor no se puede leer -> null.
--    Nunca "adivinan" ni corrigen: un null es un hallazgo, no un error a tapar.
-- =====================================================================

-- Email: quitar espacios y pasar a minusculas. Debe tener forma usuario@dominio.tld.
-- Decision: NO quitamos puntos ni +etiquetas de Gmail (podria unir a dos personas distintas).
create or replace function norm_email(raw text) returns text
language sql immutable as $$
  select case
    when raw is null then null
    when lower(btrim(raw)) ~ '^[a-z0-9._%+-]+@[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}$' then lower(btrim(raw))
    else null
  end
$$;

-- Movil espanol: solo digitos, quitar prefijo 34 / 0034, debe quedar 9 digitos empezando por 6 o 7.
create or replace function norm_phone(raw text) returns text
language sql immutable as $$
  with d as (select regexp_replace(coalesce(raw, ''), '[^0-9]', '', 'g') as digits)
  select case
    when digits ~ '^[67][0-9]{8}$'       then digits
    when digits ~ '^34[67][0-9]{8}$'     then substr(digits, 3)
    when digits ~ '^0034[67][0-9]{8}$'   then substr(digits, 5)
    else null
  end from d
$$;

-- Quitar tildes (solo para comparar).
create or replace function strip_accents(raw text) returns text
language sql immutable as $$
  select translate(raw, 'áéíóúàèìòùäëïöüâêîôûñçÁÉÍÓÚÀÈÌÒÙÄËÏÖÜÂÊÎÔÛÑÇ',
                        'aeiouaeiouaeiouaeiouncAEIOUAEIOUAEIOUAEIOUNC')
$$;

-- Nombre para comparar: minusculas, sin tildes, sin espacios dobles.
-- Si contiene digitos (alguien escribio el telefono en el nombre) -> null.
create or replace function norm_name(raw text) returns text
language sql immutable as $$
  select case
    when raw is null or btrim(raw) = '' then null
    when raw ~ '[0-9]' then null
    else lower(strip_accents(regexp_replace(btrim(raw), '\s+', ' ', 'g')))
  end
$$;

-- Clave de nombre para la pasada 4: nombre + primer apellido.
create or replace function name_key(raw text) returns text
language sql immutable as $$
  select case when norm_name(raw) is null then null
    else split_part(norm_name(raw), ' ', 1) || ' ' || split_part(norm_name(raw), ' ', 2) end
$$;

-- Nombre para mostrar: el original, solo sin espacios sobrantes.
create or replace function display_name(raw text) returns text
language sql immutable as $$
  select case when norm_name(raw) is null then null
    else regexp_replace(btrim(raw), '\s+', ' ', 'g') end
$$;

create or replace function norm_city(raw text) returns text
language sql immutable as $$
  select nullif(lower(strip_accents(btrim(raw))), '')
$$;

-- Fechas: acepta yyyy-mm-dd o dd/mm/yyyy. Cualquier otra cosa -> null.
create or replace function parse_date(raw text) returns date
language plpgsql immutable as $$
begin
  if raw ~ '^\d{4}-\d{2}-\d{2}$' then return to_date(raw, 'YYYY-MM-DD'); end if;
  if raw ~ '^\d{2}/\d{2}/\d{4}$' then return to_date(raw, 'DD/MM/YYYY'); end if;
  return null;
exception when others then
  return null;
end $$;

-- =====================================================================
-- B. VISTA NORMALIZADA de las tres fuentes (no escribe nada en las fuentes)
-- =====================================================================
create or replace view stg_source_rows as
select 'web'::text as source_name, raw_id as source_row_id, reserva_id as source_record,
       norm_email(email) as email_norm, norm_phone(telefono) as phone_norm,
       display_name(nombre) as nombre, norm_name(nombre) as nombre_norm, name_key(nombre) as name_key,
       nullif(btrim(ciudad), '') as ciudad, norm_city(ciudad) as city_norm,
       parse_date(fecha_reserva) as event_date,
       casa_codigo, nullif(noches, '')::int as noches, nullif(personas, '')::int as personas,
       nullif(importe_eur, '')::numeric as importe_eur,
       case when lower(btrim(acepta_comunicaciones)) = 'si' then 'grant' end as consent_event,
       parse_date(fecha_reserva) as consent_event_date,
       email as email_raw, telefono as phone_raw
from source_web
union all
select 'telefono', raw_id, id_llamada,
       null, norm_phone(movil),
       display_name(nombre_cliente), norm_name(nombre_cliente), name_key(nombre_cliente),
       nullif(btrim(ciudad), ''), norm_city(ciudad),
       parse_date(fecha_reserva),
       casa_codigo, nullif(noches, '')::int, nullif(personas, '')::int,
       nullif(importe_eur, '')::numeric,
       null, null,   -- por telefono no se recoge consentimiento escrito
       null, movil
from source_telefono
union all
select 'newsletter', raw_id, suscripcion_id,
       norm_email(email), null,
       null, null, null,
       null, null,
       parse_date(fecha_alta),
       null, null, null, null,
       case when estado = 'baja' then 'revoke' else 'grant' end,
       case when estado = 'baja' then parse_date(fecha_baja) else parse_date(fecha_alta) end,
       email, null
from source_newsletter;

-- Que contacto final (superviviente) corresponde a cada contacto, siguiendo merged_into.
create or replace function final_contact(cid bigint) returns bigint
language sql stable as $$
  with recursive chain as (
    select contact_id, merged_into, 0 as depth from contact where contact_id = cid
    union all
    select c.contact_id, c.merged_into, chain.depth + 1
    from contact c join chain on c.contact_id = chain.merged_into
    where chain.depth < 20
  )
  select contact_id from chain where merged_into is null limit 1
$$;

-- Filas de origen ya resueltas, con su contacto final.
create or replace view resolved_rows as
select s.*, l.contact_id as linked_contact_id, final_contact(l.contact_id) as contact_id,
       l.match_pass, l.match_method, l.match_score
from stg_source_rows s
join contact_source_link l on l.source_name = s.source_name and l.source_row_id = s.source_row_id;

-- =====================================================================
-- C. REGISTRO DORADO: recalcula los campos de cada contacto a partir de sus filas.
--    Regla de supervivencia: el valor valido mas reciente gana.
-- =====================================================================
create or replace function refresh_contacts() returns void
language plpgsql as $$
begin
  -- telefono, nombre y ciudad: el valor no nulo mas reciente
  update contact c set
    phone_norm  = coalesce((select r.phone_norm from resolved_rows r where r.contact_id = c.contact_id
                            and r.phone_norm is not null order by r.event_date desc nulls last, r.source_row_id desc limit 1), c.phone_norm),
    nombre      = coalesce((select r.nombre from resolved_rows r where r.contact_id = c.contact_id
                            and r.nombre is not null order by r.event_date desc nulls last, r.source_row_id desc limit 1), c.nombre),
    nombre_norm = coalesce((select r.nombre_norm from resolved_rows r where r.contact_id = c.contact_id
                            and r.nombre_norm is not null order by r.event_date desc nulls last, r.source_row_id desc limit 1), c.nombre_norm),
    ciudad      = coalesce((select r.ciudad from resolved_rows r where r.contact_id = c.contact_id
                            and r.ciudad is not null order by r.event_date desc nulls last, r.source_row_id desc limit 1), c.ciudad)
  where c.merged_into is null;

  -- consentimiento: manda el ultimo evento (alta o baja). Sin email no hay consentimiento de email.
  update contact c set
    consent_email  = (ev.consent_event = 'grant' and c.email_norm is not null),
    consent_source = ev.source_name,
    consent_date   = ev.consent_event_date
  from (
    select distinct on (contact_id) contact_id, consent_event, consent_event_date, source_name
    from resolved_rows where consent_event is not null and consent_event_date is not null
    order by contact_id, consent_event_date desc, (consent_event = 'revoke') desc
  ) ev
  where ev.contact_id = c.contact_id and c.merged_into is null;
end $$;

-- =====================================================================
-- D. RESOLUCION DE IDENTIDAD en 5 pasadas. Idempotente: solo mira filas sin enlace.
-- =====================================================================
create or replace function run_identity_resolution() returns jsonb
language plpgsql as $$
declare
  p1_rows int := 0; p1_new int := 0;
  p2_rows int := 0;
  p3_merged int := 0;
  p4_queued int := 0;
  p5_rows int := 0; p5_new int := 0;
  result jsonb;
begin
  -- ---------- PASADA 1: email normalizado exacto -> confianza alta, se une automaticamente ----------
  with ins as (
    insert into contact (email_norm)
    select distinct s.email_norm from stg_source_rows s
    where s.email_norm is not null
      and not exists (select 1 from contact_source_link l where l.source_name = s.source_name and l.source_row_id = s.source_row_id)
    on conflict (email_norm) do nothing
    returning 1
  ) select count(*) into p1_new from ins;

  with ins as (
    insert into contact_source_link (contact_id, source_name, source_row_id, source_record, match_pass, match_method, match_score)
    select c.contact_id, s.source_name, s.source_row_id, s.source_record, 1, 'email_exact', 1.0
    from stg_source_rows s join contact c on c.email_norm = s.email_norm
    where s.email_norm is not null
    on conflict (source_name, source_row_id) do nothing
    returning 1
  ) select count(*) into p1_rows from ins;

  perform refresh_contacts();

  -- ---------- PASADA 2: sin email, movil normalizado exacto -> confianza alta ----------
  with phones as (  -- todos los moviles conocidos de cada contacto final
    select phone_norm, min(contact_id) as contact_id
    from resolved_rows where phone_norm is not null group by phone_norm
  ), ins as (
    insert into contact_source_link (contact_id, source_name, source_row_id, source_record, match_pass, match_method, match_score)
    select p.contact_id, s.source_name, s.source_row_id, s.source_record, 2, 'phone_exact', 0.95
    from stg_source_rows s join phones p on p.phone_norm = s.phone_norm
    where s.email_norm is null and s.phone_norm is not null
      and not exists (select 1 from contact_source_link l where l.source_name = s.source_name and l.source_row_id = s.source_row_id)
    on conflict (source_name, source_row_id) do nothing
    returning 1
  ) select count(*) into p2_rows from ins;

  -- ---------- PASADA 3: mismo movil, emails distintos -> confianza media: se fusiona y se marca ----------
  -- El superviviente es el contacto mas antiguo. El otro NO se borra: queda apuntando al superviviente.
  with pairs as (
    select distinct a.contact_id as winner, b.contact_id as loser
    from resolved_rows a join resolved_rows b on a.phone_norm = b.phone_norm
    join contact ca on ca.contact_id = a.contact_id
    join contact cb on cb.contact_id = b.contact_id
    where a.phone_norm is not null and a.contact_id < b.contact_id
      and ca.merged_into is null and cb.merged_into is null
      and ca.email_norm is not null and cb.email_norm is not null and ca.email_norm <> cb.email_norm
  ), firsts as (
    select distinct on (loser) loser, winner from pairs order by loser, winner
  ), upd as (
    update contact c set merged_into = f.winner, merged_at = now(), merge_method = 'pasada3_mismo_movil_distinto_email'
    from firsts f where c.contact_id = f.loser and c.merged_into is null
    returning 1
  ) select count(*) into p3_merged from upd;

  -- ---------- PASADA 4: mismo nombre + misma ciudad, nada en comun -> confianza baja: NO se fusiona ----------
  create temp table if not exists tmp_p4 (source_name text, source_row_id bigint, candidate_id bigint) on commit drop;
  truncate tmp_p4;
  insert into tmp_p4
  select distinct on (s.source_name, s.source_row_id) s.source_name, s.source_row_id, r.contact_id
  from stg_source_rows s
  join resolved_rows r on r.name_key = s.name_key and r.city_norm = s.city_norm
  where s.name_key is not null and s.city_norm is not null
    and not exists (select 1 from contact_source_link l where l.source_name = s.source_name and l.source_row_id = s.source_row_id)
  order by s.source_name, s.source_row_id, r.contact_id;
  select count(*) into p4_queued from tmp_p4;

  -- ---------- PASADA 5: nada coincide -> contacto nuevo (uno por movil, o uno por fila si no hay movil) ----------
  create temp table if not exists tmp_p5 (source_name text, source_row_id bigint, source_record text, grp text, contact_id bigint) on commit drop;
  truncate tmp_p5;
  insert into tmp_p5 (source_name, source_row_id, source_record, grp)
  select s.source_name, s.source_row_id, s.source_record,
         coalesce('tel:' || s.phone_norm, 'row:' || s.source_name || ':' || s.source_row_id)
  from stg_source_rows s
  where not exists (select 1 from contact_source_link l where l.source_name = s.source_name and l.source_row_id = s.source_row_id);

  declare g record; new_id bigint;
  begin
    for g in select distinct grp from tmp_p5 order by grp loop
      insert into contact default values returning contact_id into new_id;
      update tmp_p5 set contact_id = new_id where grp = g.grp;
      p5_new := p5_new + 1;
    end loop;
  end;

  with ins as (
    insert into contact_source_link (contact_id, source_name, source_row_id, source_record, match_pass, match_method, match_score)
    select t.contact_id, t.source_name, t.source_row_id, t.source_record,
           case when p.source_row_id is not null then 4 else 5 end,
           case when p.source_row_id is not null then 'new_contact_in_review' else 'new_contact' end,
           0
    from tmp_p5 t left join tmp_p4 p on p.source_name = t.source_name and p.source_row_id = t.source_row_id
    on conflict (source_name, source_row_id) do nothing
    returning 1
  ) select count(*) into p5_rows from ins;
  p5_rows := p5_rows - p4_queued;

  insert into review_queue (contact_id, candidate_id, reason, match_score)
  select t.contact_id, p.candidate_id, 'Mismo nombre y misma ciudad; ni email ni movil en comun', 0.5
  from tmp_p4 p join tmp_p5 t on t.source_name = p.source_name and t.source_row_id = p.source_row_id
  on conflict do nothing;

  perform refresh_contacts();
  perform rebuild_interactions();
  perform refresh_lifecycle();

  result := jsonb_build_object(
    'pasada1_email_filas', p1_rows, 'pasada1_contactos_nuevos', p1_new,
    'pasada2_movil_filas', p2_rows,
    'pasada3_fusiones_marcadas', p3_merged,
    'pasada4_en_revision', p4_queued,
    'pasada5_sin_coincidencia_filas', p5_rows, 'pasada5_contactos_nuevos', p5_new - p4_queued,
    'total_filas_fuente', (select count(*) from stg_source_rows),
    'total_filas_enlazadas', (select count(*) from contact_source_link),
    'contactos_activos', (select count(*) from contact where merged_into is null)
  );
  insert into resolution_run (counts) values (result);
  return result;
end $$;

-- =====================================================================
-- E. INTERACCIONES: una por reserva (los duplicados exactos no cuentan dos veces)
-- =====================================================================
create or replace function rebuild_interactions() returns void
language plpgsql as $$
begin
  insert into interaction (contact_id, occurred_at, type, amount_eur, channel, source_name, source_record, casa_codigo, zona, noches, personas)
  select distinct on (r.source_name, r.source_record)
         r.contact_id, r.event_date::timestamptz, 'reserva', r.importe_eur, r.source_name, r.source_name, r.source_record,
         r.casa_codigo, k.zona, r.noches, r.personas
  from resolved_rows r left join casa k on k.casa_codigo = r.casa_codigo
  where r.source_name in ('web', 'telefono') and r.event_date is not null
  order by r.source_name, r.source_record, r.source_row_id
  on conflict do nothing;

  insert into interaction (contact_id, occurred_at, type, channel, source_name, source_record, zona)
  select r.contact_id, parse_date(n.fecha_alta)::timestamptz, 'alta_newsletter', 'email', 'newsletter', r.source_record, nullif(n.zona_interes, '')
  from resolved_rows r join source_newsletter n on n.raw_id = r.source_row_id
  where r.source_name = 'newsletter' and parse_date(n.fecha_alta) is not null
  on conflict do nothing;

  insert into interaction (contact_id, occurred_at, type, channel, source_name, source_record)
  select r.contact_id, parse_date(n.fecha_baja)::timestamptz, 'baja_newsletter', 'email', 'newsletter', r.source_record
  from resolved_rows r join source_newsletter n on n.raw_id = r.source_row_id
  where r.source_name = 'newsletter' and n.estado = 'baja' and parse_date(n.fecha_baja) is not null
  on conflict do nothing;

  -- si hubo fusiones, las interacciones pasan al superviviente
  update interaction i set contact_id = final_contact(i.contact_id)
  where exists (select 1 from contact c where c.contact_id = i.contact_id and c.merged_into is not null);
end $$;

-- =====================================================================
-- F. PERFIL con atributos DERIVADOS (calculados, nunca escritos a mano)
-- =====================================================================
create or replace view contact_profile as
with res as (
  select contact_id,
         count(*) as num_reservas,
         coalesce(sum(amount_eur), 0) as gasto_total,
         min(occurred_at)::date as primera_reserva,
         max(occurred_at)::date as ultima_reserva
  from interaction where type = 'reserva' group by contact_id
), zona as (
  select distinct on (contact_id) contact_id, zona
  from interaction where zona is not null
  group by contact_id, zona
  order by contact_id, count(*) desc, max(occurred_at) desc
), origen as (
  select distinct on (r.contact_id) r.contact_id, r.source_name
  from resolved_rows r order by r.contact_id, r.event_date nulls last, r.source_row_id
), fuentes as (
  select contact_id, count(distinct source_name) as num_fuentes from resolved_rows group by contact_id
), ultima as (
  select contact_id, max(occurred_at)::date as ultima_interaccion from interaction group by contact_id
)
select c.contact_id, c.nombre, c.email_norm, c.phone_norm, c.ciudad, c.lifecycle_stage,
       c.consent_email, c.consent_source, c.consent_date, c.created_at,
       coalesce(res.num_reservas, 0) as num_reservas,
       coalesce(res.gasto_total, 0) as gasto_total,
       res.primera_reserva, res.ultima_reserva,
       (current_date - res.ultima_reserva) as dias_desde_ultima_reserva,
       zona.zona as zona_favorita,
       origen.source_name as fuente_origen,
       coalesce(fuentes.num_fuentes, 0) as num_fuentes,
       ultima.ultima_interaccion
from contact c
left join res on res.contact_id = c.contact_id
left join zona on zona.contact_id = c.contact_id
left join origen on origen.contact_id = c.contact_id
left join fuentes on fuentes.contact_id = c.contact_id
left join ultima on ultima.contact_id = c.contact_id
where c.merged_into is null;

-- Ciclo de vida (derivado):
--   prospecto  = nunca ha reservado
--   cliente    = 1 reserva en los ultimos 18 meses
--   repetidor  = 2 o mas reservas, la ultima en los ultimos 18 meses
--   dormido    = su ultima reserva fue hace mas de 18 meses
create or replace function refresh_lifecycle() returns void
language sql as $$
  update contact c set lifecycle_stage = case
      when coalesce(p.num_reservas, 0) = 0 then 'prospecto'
      when p.ultima_reserva < current_date - interval '18 months' then 'dormido'
      when p.num_reservas = 1 then 'cliente'
      else 'repetidor' end
  from contact_profile p where p.contact_id = c.contact_id;
$$;

-- =====================================================================
-- G. SEGMENTOS: una regla (json) que devuelve una lista viva.
--    El filtro de consentimiento esta AQUI, abajo del todo, y no se puede desactivar.
-- =====================================================================
create or replace function segment_members(criteria jsonb)
returns setof contact_profile
language sql stable as $$
  select p.* from contact_profile p
  where
    -- 1) SIEMPRE: solo personas con consentimiento de email y email valido
    p.consent_email = true and p.email_norm is not null
    -- 2) criterios opcionales
    and (criteria->'lifecycle' is null or jsonb_array_length(criteria->'lifecycle') = 0
         or p.lifecycle_stage in (select jsonb_array_elements_text(criteria->'lifecycle')))
    and (nullif(criteria->>'zona_favorita', '') is null or p.zona_favorita = criteria->>'zona_favorita')
    and (nullif(criteria->>'fuente_origen', '') is null or p.fuente_origen = criteria->>'fuente_origen')
    and (nullif(criteria->>'min_reservas', '') is null or p.num_reservas >= (criteria->>'min_reservas')::int)
    and (nullif(criteria->>'max_reservas', '') is null or p.num_reservas <= (criteria->>'max_reservas')::int)
    and (nullif(criteria->>'min_gasto', '') is null or p.gasto_total >= (criteria->>'min_gasto')::numeric)
    and (nullif(criteria->>'sin_reserva_hace_meses', '') is null
         or (p.ultima_reserva is not null and p.ultima_reserva < current_date - make_interval(months => (criteria->>'sin_reserva_hace_meses')::int)))
    and (nullif(criteria->>'reserva_en_ultimos_meses', '') is null
         or p.ultima_reserva >= current_date - make_interval(months => (criteria->>'reserva_en_ultimos_meses')::int))
    and (coalesce((criteria->>'top_decil_valor')::boolean, false) = false
         or p.gasto_total >= (select percentile_cont(0.9) within group (order by gasto_total)
                              from contact_profile where num_reservas > 0))
  order by p.gasto_total desc, p.contact_id
$$;

create or replace function segment_count(criteria jsonb) returns bigint
language sql stable as $$ select count(*) from segment_members(criteria) $$;

-- =====================================================================
-- H. PANEL DE CALIDAD: seis numeros, cada uno con su denominador
-- =====================================================================
create or replace view data_quality as
select
  (select count(*) from contact where merged_into is null) as total_contactos,
  (select count(*) from contact where merged_into is null and email_norm is not null) as con_email_valido,
  (select count(*) from contact where merged_into is null and consent_email) as con_consentimiento,
  (select count(*) from stg_source_rows) as total_filas_fuente,
  (select count(*) from stg_source_rows) - (select count(*) from contact) as filas_unidas_a_otra,
  (select count(*) from contact where merged_into is not null) as contactos_fusionados_pasada3,
  (select count(*) from source_web) - (select count(distinct reserva_id) from source_web) as filas_duplicadas_exactas,
  (select count(*) from review_queue where status = 'pendiente') as en_revision,
  (select count(*) from contact_source_link where match_pass = 5) as filas_sin_resolver,
  (select count(*) from contact_profile where ultima_interaccion is null or ultima_interaccion < current_date - interval '24 months') as sin_interaccion_24m,
  (select count(*) from contact where merged_into is null and email_norm is null and phone_norm is null) as sin_ningun_canal;

grant execute on all functions in schema public to service_role;
grant select on all tables in schema public to service_role;

select run_identity_resolution();
