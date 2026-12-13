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
