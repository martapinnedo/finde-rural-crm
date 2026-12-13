# Defectos inyectados a proposito (verdad de referencia)

Generado por `scripts/generate_data.py` con semilla fija 2026. Todos los datos son inventados.

## Filas por fuente

- reservas_web.csv: 471 filas
- reservas_telefono.csv: 123 filas
- newsletter.csv: 170 filas
- Total: 764 filas

## Personas reales detras de los datos

- Personas distintas en total: 398
- Personas que aparecen en mas de una fuente: 103
- Personas que aparecen solo en la newsletter (prospectos): 105

## Defectos

- Personas con dos emails distintos y el mismo movil (web): 12
- Reservas por telefono desde otro movil (mismo nombre y ciudad que un cliente web): 8
- Reservas web con email vacio (mismo movil que otra reserva suya): 20
- Emails invalidos (sin dominio, ej. nombre@example): 5
- Reservas por telefono con el movil escrito en el campo nombre (movil vacio): 6
- Altas de newsletter que luego se dieron de baja: 15
- Filas duplicadas exactas en reservas_web (mismo reserva_id): 10
- Emails con mayusculas mezcladas o espacios delante/detras: aprox. 55% de los emails
- Moviles en 5 formatos: 612345678, +34 612 345 678, 612-34-56-78, 0034612345678, 612 34 56 78
- Nombres: 'María López' en la web y 'MARIA LOPEZ' sin tildes en el telefono; dobles espacios
- Fechas: yyyy-mm-dd en la web y la newsletter, dd/mm/yyyy en el telefono

## Lo que deberia salir si la resolucion de identidad es correcta

- Contactos unicos esperados: 398 personas reales + 8 contactos que quedan separados a proposito y en cola de revision (pasada 4 no fusiona) = 406
- Fusiones de la pasada 3 (mismo movil, distinto email): 12
- Parejas en cola de revision (pasada 4): 8
