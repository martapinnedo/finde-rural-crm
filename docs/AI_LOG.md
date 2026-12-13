# AI log

**Herramienta usada:** Claude (Anthropic), como asistente de programación y de redacción.
**Para qué:** generar los datos sintéticos, escribir el SQL y las pantallas, y redactar la primera versión de la documentación.
**Lo que decidí yo:** el negocio, qué es un cliente (quien reserva, no los acompañantes), las tres fuentes y las reglas de la pasada 4 y del consentimiento.

## 1. Lo que pedí y salió bien a la primera
- El generador de datos con defectos a propósito y la lista exacta de defectos (`data/DEFECTOS.md`).
- Las funciones de normalización en SQL, que devuelven nulo en vez de adivinar.
- Las pantallas de contactos y de calidad.

## 2. Lo que hizo mal con total seguridad y cómo lo detecté
_(Rellénalo con tus palabras. Ejemplos reales de esta construcción que puedes usar:)_
- **La journey no tenía a nadie.** La plantilla "primera escapada, sin segunda" se hizo con una ventana de 3 meses y daba **0 personas**. La IA la presentó como lista para usar. Al mirar el recuento en pantalla vi que estaba vacía: casi todos los que reservan una sola vez lo hacen por teléfono y no tienen consentimiento. Lo cambiamos a 12 meses (7 personas) y lo convertí en un hallazgo.
- **La versión nueva de Next.js** venía con una opción (`cacheComponents`) que rompía todas las páginas con un error 500. El código generado seguía el estilo de versiones anteriores. Se vio al abrir la app en local, y se desactivó la opción.
- **"Funciona en local" no era "funciona publicado".** La web publicada en Vercel daba "This page couldn't load" en Calidad de datos, aunque los datos estaban en Supabase (406 contactos). La IA había dado por hecho que las tablas se pueden leer por la API, pero en los proyectos nuevos de Supabase no tienen permisos por defecto. Lo detecté abriendo la web publicada y lo arreglamos con `grant` a `service_role` (ahora está en `01_schema.sql`).
- **Los recuentos había que comprobarlos**: no di por bueno el "406 contactos" hasta compararlo con la verdad de referencia (398 personas reales + 8 en revisión que no se fusionan a propósito).

## 3. Lo que escribí o arreglé yo
_(Rellénalo: por ejemplo, el párrafo del negocio, los textos de los segmentos, qué campos salen en la exportación y por qué.)_

## 4. Algo que ahora entiendo y antes no
_(Rellénalo. Ejemplo: por qué el email no puede ser el identificador, o por qué fusionar por nombre destruye datos.)_
