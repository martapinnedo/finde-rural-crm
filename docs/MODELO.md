# Modelo de datos · Finde Rural

## Qué es un cliente

**Una persona que reserva, o que ha mostrado interés (newsletter) y aún no ha reservado.** Clientes y
prospectos viven en la misma tabla `contact`, diferenciados por `lifecycle_stage`. Decisión consciente: los
acompañantes de una reserva no son contactos (no tenemos sus datos ni su permiso).

## Tablas

| Tabla | Una fila es | Clave | Campos importantes |
|---|---|---|---|
| `source_web` | una reserva web, tal como llegó | `raw_id` | reserva_id, nombre, email, telefono, ciudad, casa, fecha (yyyy-mm-dd), importe, acepta_comunicaciones |
| `source_telefono` | una reserva por WhatsApp/teléfono | `raw_id` | id_llamada, nombre_cliente, movil, ciudad, casa, fecha (dd/mm/yyyy), importe. **Sin email** |
| `source_newsletter` | un alta en la newsletter | `raw_id` | suscripcion_id, email, zona_interes, fecha_alta, estado (alta/baja). **Sin nombre ni móvil** |
| `contact` | una persona | `contact_id` (lo genera el CRM) | email_norm, phone_norm, nombre, ciudad, lifecycle_stage, consent_email, consent_date, **merged_into** |
| `contact_source_link` | una fila de origen resuelta en una persona | `link_id` | contact_id, source_name, source_row_id, match_pass, match_method, match_score |
| `interaction` | algo que hizo la persona | `interaction_id` | contact_id, occurred_at, type, amount_eur, channel, zona |
| `review_queue` | una duda de la pasada 4 | `review_id` | contact_id, candidate_id, reason, status |
| `segment` | una audiencia guardada como regla | `segment_id` | name, criteria (JSON) |
| `casa` | una casa rural (capa del negocio) | `casa_codigo` | nombre, zona |

## Relaciones y cardinalidad

- Un contacto tiene **muchas** interacciones; una interacción pertenece a **exactamente un** contacto.
- Un contacto tiene **muchos** enlaces a filas de origen; una fila de origen se resuelve en **como mucho un** contacto (`unique (source_name, source_row_id)`).
- Las tablas de origen **nunca** apuntan a un contacto directamente: solo a través de `contact_source_link`, porque unir es una decisión y las decisiones se registran.
- Un contacto fusionado apunta a su superviviente con `merged_into` (0..1); un superviviente puede tener varios fusionados.
- Una interacción de tipo reserva apunta a **una** casa; una casa tiene muchas reservas.

## Por qué el identificador no es el email

La gente cambia de email; una pareja comparte uno; una persona usa dos (12 casos en nuestros datos); y la
fuente de teléfono no trae ninguno. El email es un **atributo para encontrar** a alguien, no su nombre.

## Normalización (antes de comparar; las filas originales no se tocan)

- **Email:** quitar espacios, minúsculas, debe tener forma `usuario@dominio.tld` o queda nulo. No quitamos puntos ni `+etiquetas`.
- **Móvil:** solo dígitos, quitar `34`/`0034`, deben quedar 9 dígitos que empiecen por 6 o 7, o queda nulo.
- **Nombre:** sin tildes, minúsculas, sin espacios dobles; si lleva números (un móvil escrito en el nombre) queda nulo.
- **Fechas:** acepta `yyyy-mm-dd` y `dd/mm/yyyy`; cualquier otra cosa queda nula.

## Regla de identidad: cinco pasadas, en orden, con sus recuentos

| Pasada | Regla | Confianza | Acción | Resultado |
|---|---|---|---|---|
| 1 | Email normalizado exacto | Alta (1,0) | Une automáticamente | 616 filas → 364 contactos |
| 2 | Sin email, móvil normalizado exacto | Alta (0,95) | Une automáticamente | 82 filas |
| 3 | Mismo móvil, emails distintos | Media | Fusiona y marca; el perdedor queda con `merged_into` | 12 fusiones |
| 4 | Mismo nombre + ciudad, ni email ni móvil en común | Baja | **No fusiona**: contacto propio + cola de revisión | 8 filas |
| 5 | Nada coincide | — | Contacto nuevo (uno por móvil, o uno por fila si no hay) | 58 filas → 46 contactos |

**De 764 filas de origen: 616 resueltas por email, 82 por móvil, 12 fusiones marcadas, 8 en revisión y 58 sin
coincidencia → 406 personas distintas.** Coincide con la verdad de referencia de `data/DEFECTOS.md` (398
personas reales + 8 que dejamos separadas a propósito = 406).

La resolución es **idempotente**: ejecutarla otra vez no crea nada (cada pasada solo mira filas sin enlace).

## Atributos derivados (calculados, nunca escritos a mano)

En la vista `contact_profile`: número de reservas (frecuencia), gasto total (valor), primera y última reserva
(recencia), días desde la última, **zona favorita** (la más repetida) y fuente por la que llegó.
El ciclo de vida también se calcula: prospecto (0 reservas), cliente (1), repetidor (2 o más) y dormido
(última reserva hace más de 18 meses).

## Consentimiento

Manda el **último evento**: un "sí" en la web o un alta en la newsletter lo dan; una baja lo quita. Por
teléfono no se recoge consentimiento escrito, así que no cuenta. Sin email válido no hay consentimiento de
email. El filtro está dentro de la función SQL `segment_members`: ningún segmento ni exportación puede
saltárselo.
