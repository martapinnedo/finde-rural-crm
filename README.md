# Finde Rural · CRM

**Web en vivo:** https://finde-rural-crm.vercel.app · Todos los datos son **inventados**.

## El negocio y el problema

Finde Rural es una pequeña agencia que organiza escapadas de fin de semana a casas rurales y a la sierra.
Sus clientes repiten varias veces al año, pero llegan por tres caminos que no se hablan entre sí: **reservas en
la web**, **reservas por WhatsApp o teléfono** y la **newsletter** de "avísame de nuevas casas". Hoy la misma
persona puede aparecer tres veces con datos distintos, así que la agencia no sabe cuántos clientes tiene de
verdad, quiénes son los fieles ni a quién puede escribir legalmente. Sin una única fuente de verdad no puede
avisar a quien siempre va a la sierra cuando sale una casa nueva allí, ni recuperar a quien hizo una escapada
y no volvió.

**Lo que resuelve el CRM:** 764 filas de tres sistemas resultan ser **406 personas**. Solo **259** (63,8 %)
nos han dado permiso para escribirles.

## El modelo en un dibujo

```
 source_web ─┐                                   ┌─ interaction (reservas, altas, bajas)
 source_telefono ─┼─► contact_source_link ─► CONTACT ─┤
 source_newsletter ┘   (qué fila es quién, y por qué)   └─ review_queue (dudas, no se fusionan)
                                                    segment (reglas en JSON) ──► lista viva
```
Detalle completo: [docs/MODELO.md](docs/MODELO.md)

## La regla de identidad en cinco líneas

1. **Email normalizado igual** → misma persona (confianza alta). 616 filas.
2. **Sin email, móvil normalizado igual** → misma persona (alta). 82 filas.
3. **Mismo móvil, emails distintos** → se fusiona y se marca (media). 12 fusiones; el ID antiguo apunta al superviviente.
4. **Mismo nombre y ciudad, nada más en común** → **no se fusiona**, va a revisión manual (baja). 8 filas.
5. **Nada coincide** → contacto nuevo, y se cuenta. 58 filas.

El ID de cada persona lo genera el CRM. El email o el móvil sirven para encontrar a alguien, nunca como su clave.

## Los seis números de calidad

| Número | Valor | Sobre |
|---|---|---|
| Contactos con email válido | 352 (86,7 %) | 406 contactos |
| Contactos con consentimiento | 259 (63,8 %) | 406 contactos |
| Duplicados encontrados y unidos | 358 (46,9 %) | 764 filas de origen |
| Filas de origen sin resolver | 66 (8,6 %) | 764 filas (58 sin coincidencia + 8 en revisión) |
| Sin interacción en 24 meses | 175 (43,1 %) | 406 contactos |
| Sin ningún canal (ni email ni móvil) | 6 (1,5 %) | 406 contactos |

**Qué debería hacer el negocio:** 175 personas (43 %) llevan dos años sin dar señales. Antes de pagar por
seguir guardándolas, merece una campaña de reactivación a las que tienen consentimiento y, a las demás, dejarlas.

## Activación

Dos segmentos y un journey: [docs/ACTIVACION.md](docs/ACTIVACION.md).

## Lo siguiente que construiría

- Pantalla para resolver la cola de revisión (aceptar o rechazar la fusión) y para deshacer una fusión.
- Doble confirmación (double opt-in) del consentimiento y re-permiso a los consentimientos antiguos.
- Capturar el email en las reservas por teléfono (identity capture), que hoy son la fuente sin email.

## Cómo está hecho

Next.js + Tailwind en Vercel, base de datos Postgres en Supabase. Todo el SQL está en `supabase/`, los datos en
`data/` (con la lista exacta de defectos inyectados en `data/DEFECTOS.md`) y los scripts que los generan en
`scripts/`. Uso de IA declarado en [docs/AI_LOG.md](docs/AI_LOG.md).

### Reproducirlo
1. En Supabase → SQL Editor, ejecutar `supabase/00_setup_completo.sql` (o 01, 02 y 03 por orden y luego `select run_identity_resolution();`).
2. Variables de entorno: `NEXT_PUBLIC_SUPABASE_URL` y `SUPABASE_SERVICE_ROLE_KEY` (solo se usa en el servidor).
3. `npm install && npm run dev`.
