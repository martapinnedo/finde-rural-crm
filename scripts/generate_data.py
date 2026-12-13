"""
Genera los datos SINTETICOS de Finde Rural (todo inventado).

- data/reservas_web.csv        reservas hechas en la web (con email)
- data/reservas_telefono.csv   reservas por WhatsApp/telefono (SIN email)
- data/newsletter.csv          altas a la newsletter (solo email)
- data/DEFECTOS.md             lista exacta de defectos inyectados (verdad de referencia)

Emails con dominios reservados para ejemplos (example.com/.org/.net),
nombres y telefonos inventados. Semilla fija: siempre genera lo mismo.

Uso:  python3 scripts/generate_data.py
"""
import csv
import random
import unicodedata
from datetime import date, timedelta
from pathlib import Path

random.seed(2026)
OUT = Path(__file__).resolve().parent.parent / "data"
OUT.mkdir(exist_ok=True)
TODAY = date(2026, 12, 13)

NOMBRES = ["María", "Lucía", "Sofía", "Martina", "Paula", "Julia", "Daniela", "Valeria", "Alba", "Emma",
           "Carla", "Sara", "Noa", "Irene", "Elena", "Andrea", "Claudia", "Nerea", "Inés", "Marta",
           "Hugo", "Martín", "Lucas", "Mateo", "Leo", "Daniel", "Alejandro", "Pablo", "Manuel", "Álvaro",
           "Adrián", "David", "Mario", "Diego", "Javier", "Iván", "Sergio", "Jorge", "Rubén", "Óscar"]
APELLIDOS = ["García", "Rodríguez", "González", "Fernández", "López", "Martínez", "Sánchez", "Pérez",
             "Gómez", "Martín", "Jiménez", "Ruiz", "Hernández", "Díaz", "Moreno", "Muñoz", "Álvarez",
             "Romero", "Alonso", "Gutiérrez", "Navarro", "Torres", "Domínguez", "Vázquez", "Ramos",
             "Gil", "Ramírez", "Serrano", "Blanco", "Molina", "Morales", "Suárez", "Ortega", "Delgado",
             "Castro", "Ortiz", "Rubio", "Marín", "Sanz", "Núñez", "Iglesias", "Medina", "Garrido"]
CIUDADES = ["Madrid", "Madrid", "Madrid", "Madrid", "Getafe", "Alcalá de Henares", "Toledo", "Valladolid",
            "Segovia", "Salamanca", "Ávila", "Guadalajara"]
DOMINIOS = ["example.com", "example.org", "example.net"]

CASAS = [  # codigo, zona
    ("GRE-01", "Sierra de Gredos"), ("GRE-02", "Sierra de Gredos"),
    ("GUA-01", "Sierra de Guadarrama"), ("GUA-02", "Sierra de Guadarrama"), ("GUA-03", "Sierra de Guadarrama"),
    ("VER-01", "La Vera"), ("VER-02", "La Vera"),
    ("RIA-01", "Sierra de Ayllón"), ("RIA-02", "Sierra de Ayllón"),
    ("CAZ-01", "Sierra de Cazorla"),
    ("PIC-01", "Picos de Europa"), ("PIC-02", "Picos de Europa"),
]
ZONAS = sorted({z for _, z in CASAS})

used_phones = set()
used_emails = set()


def strip_accents(s):
    return "".join(c for c in unicodedata.normalize("NFD", s) if unicodedata.category(c) != "Mn")


def new_phone():
    while True:
        p = "6" + "".join(random.choice("0123456789") for _ in range(8))
        if p not in used_phones:
            used_phones.add(p)
            return p


def new_email(nombre, apellido):
    base = strip_accents(f"{nombre}.{apellido}").lower()
    while True:
        e = f"{base}{random.choice(['', str(random.randint(1, 99))])}@{random.choice(DOMINIOS)}"
        if e not in used_emails:
            used_emails.add(e)
            return e


def fmt_phone(p, style=None):
    style = style if style is not None else random.choice(range(5))
    if style == 0:
        return p
    if style == 1:
        return f"+34 {p[:3]} {p[3:6]} {p[6:]}"
    if style == 2:
        return f"{p[:3]}-{p[3:5]}-{p[5:7]}-{p[7:]}"
    if style == 3:
        return f"0034{p}"
    return f"{p[:3]} {p[3:5]} {p[5:7]} {p[7:]}"


def messy_email(e):
    r = random.random()
    if r < 0.25:
        return e.upper()
    if r < 0.45:
        return e[0].upper() + e[1:]
    if r < 0.6:
        return "  " + e + " "
    return e


def rand_date(start, end):
    return start + timedelta(days=random.randint(0, (end - start).days))


class Persona:
    def __init__(self, idx):
        self.idx = idx
        self.nombre = random.choice(NOMBRES)
        self.apellido = random.choice(APELLIDOS)
        self.apellido2 = random.choice(APELLIDOS)
        self.ciudad = random.choice(CIUDADES)
        self.phone = new_phone()
        self.email = new_email(self.nombre, self.apellido)
        self.zona = random.choice(ZONAS)
        # ventana de actividad: unos activos, otros dormidos
        kind = random.random()
        if kind < 0.25:
            self.start, self.end = date(2023, 1, 10), date(2024, 10, 30)   # dormidos
        elif kind < 0.45:
            self.start, self.end = date(2023, 6, 1), date(2025, 12, 31)
        else:
            self.start, self.end = date(2024, 1, 1), date(2026, 12, 10)

    @property
    def full_name(self):
        return f"{self.nombre} {self.apellido} {self.apellido2}"


def casa_for(p):
    if random.random() < 0.7:
        return random.choice([c for c, z in CASAS if z == p.zona])
    return random.choice(CASAS)[0]


def booking_values(p):
    d = rand_date(p.start, p.end)
    noches = random.choice([1, 2, 2, 2, 3])
    personas = random.choice([2, 2, 2, 4, 4, 6])
    importe = round(noches * (60 + 18 * personas) * random.uniform(0.85, 1.2), 2)
    llegada = d + timedelta(days=random.randint(5, 40))
    return d, llegada, noches, personas, importe


persons = [Persona(i) for i in range(400)]
it = iter(persons)
def take(n):
    return [next(it) for _ in range(n)]

web_only = take(140)
web_news = take(55)
web_tel = take(30)
web_tel_news = take(10)
two_emails = take(12)
news_only = take(105)
tel_only = take(40)
name_city_candidates = web_only[:8]  # tambien llaman desde OTRO movil

web_rows, tel_rows, news_rows = [], [], []
defects = {}
truth_people = set()

wid = 10001
def add_web(p, email=None, phone_style=None, empty_email=False):
    global wid
    d, llegada, noches, personas, importe = booking_values(p)
    e = "" if empty_email else messy_email(email or p.email)
    name = p.full_name if random.random() < 0.8 else f"{p.nombre} {p.apellido}"
    if random.random() < 0.15:
        name = "  " + name.replace(" ", "  ", 1)
    row = {
        "reserva_id": f"W-{wid}", "nombre": name, "email": e,
        "telefono": fmt_phone(p.phone, phone_style), "ciudad": p.ciudad,
        "casa_codigo": casa_for(p), "fecha_reserva": d.isoformat(),
        "fecha_llegada": llegada.isoformat(), "noches": noches, "personas": personas,
        "importe_eur": f"{importe:.2f}",
        "acepta_comunicaciones": "si" if p.idx % 9 < 5 else "no",
        "_p": p.idx,
    }
    wid += 1
    web_rows.append(row)
    truth_people.add(p.idx)
    return row

tid = 5001
def add_tel(p, phone=None, name_override=None, phone_override=None):
    global tid
    d, llegada, noches, personas, importe = booking_values(p)
    name = strip_accents(p.full_name).upper() if random.random() < 0.6 else p.full_name
    row = {
        "id_llamada": f"T-{tid}", "nombre_cliente": name_override if name_override is not None else name,
        "movil": phone_override if phone_override is not None else fmt_phone(phone or p.phone),
        "ciudad": p.ciudad if random.random() < 0.9 else p.ciudad.upper(),
        "casa_codigo": casa_for(p), "fecha_reserva": d.strftime("%d/%m/%Y"),
        "fecha_llegada": llegada.strftime("%d/%m/%Y"), "noches": noches, "personas": personas,
        "importe_eur": f"{importe:.2f}", "_p": p.idx,
    }
    tid += 1
    tel_rows.append(row)
    truth_people.add(p.idx)
    return row

nid = 1
def add_news(p, baja=False):
    global nid
    alta = rand_date(date(2023, 3, 1), date(2026, 12, 5))
    row = {
        "suscripcion_id": f"N-{nid:04d}", "email": messy_email(p.email),
        "zona_interes": p.zona if random.random() < 0.8 else "", "fecha_alta": alta.isoformat(),
        "estado": "baja" if baja else "alta",
        "fecha_baja": (alta + timedelta(days=random.randint(20, 300))).isoformat() if baja else "",
        "_p": p.idx,
    }
    if baja and row["fecha_baja"] > TODAY.isoformat():
        row["fecha_baja"] = TODAY.isoformat()
    nid += 1
    news_rows.append(row)
    truth_people.add(p.idx)
    return row

def nbook():
    return random.choice([1, 1, 1, 2, 2, 3, 4])

for p in web_only + web_news + web_tel + web_tel_news:
    for _ in range(nbook()):
        add_web(p)
for p in web_news + web_tel_news:
    add_news(p)
for p in web_tel + web_tel_news:
    for _ in range(random.choice([1, 1, 2])):
        add_tel(p)

# 12 personas con DOS emails distintos y el MISMO movil
for p in two_emails:
    add_web(p)
    second = new_email(p.nombre, p.apellido + "x")
    add_web(p, email=second)
defects["Personas con dos emails distintos y el mismo movil (web)"] = len(two_emails)

for p in news_only:
    add_news(p)
for p in tel_only:
    for _ in range(random.choice([1, 1, 2])):
        add_tel(p)

# Personas de la web que ademas llaman desde OTRO movil (mismo nombre y ciudad)
for p in name_city_candidates:
    r = add_tel(p, phone=new_phone())
    r["nombre_cliente"] = p.full_name
    r["ciudad"] = p.ciudad
defects["Reservas por telefono desde otro movil (mismo nombre y ciudad que un cliente web)"] = len(name_city_candidates)

# Reservas web con email VACIO (la persona tiene otra reserva web con email y mismo movil)
cands = [r for r in web_rows if sum(1 for x in web_rows if x["_p"] == r["_p"]) >= 2
         and r["_p"] not in {p.idx for p in two_emails}]
random.shuffle(cands)
empty_email_rows = []
seen = set()
for r in cands:
    if r["_p"] in seen:
        continue
    seen.add(r["_p"])
    r["email"] = ""
    empty_email_rows.append(r)
    if len(empty_email_rows) == 20:
        break
defects["Reservas web con email vacio (mismo movil que otra reserva suya)"] = len(empty_email_rows)

# Emails mal escritos (sin dominio valido) -> la normalizacion debe devolver null
bad = [r for r in web_rows if r["email"] and r not in empty_email_rows]
random.shuffle(bad)
bad_email_rows = []
for r in bad:
    if sum(1 for x in web_rows if x["_p"] == r["_p"]) >= 2 and r["_p"] not in seen:
        seen.add(r["_p"])
        r["email"] = r["email"].strip().split("@")[0] + "@example"
        bad_email_rows.append(r)
    if len(bad_email_rows) == 5:
        break
defects["Emails invalidos (sin dominio, ej. nombre@example)"] = len(bad_email_rows)

# Personas nuevas por telefono que escribieron el movil en el campo nombre
phone_in_name = []
for _ in range(6):
    p = Persona(1000 + len(phone_in_name))
    r = add_tel(p, name_override=fmt_phone(p.phone, 1), phone_override="")
    phone_in_name.append(r)
defects["Reservas por telefono con el movil escrito en el campo nombre (movil vacio)"] = len(phone_in_name)

# Bajas de newsletter
news_with_baja = random.sample([r for r in news_rows], 15)
for r in news_with_baja:
    r["estado"] = "baja"
    alta = date.fromisoformat(r["fecha_alta"])
    fb = min(alta + timedelta(days=random.randint(20, 300)), TODAY)
    r["fecha_baja"] = fb.isoformat()
defects["Altas de newsletter que luego se dieron de baja"] = len(news_with_baja)

# Filas duplicadas exactas en la web
dups = random.sample(web_rows, 10)
for r in dups:
    web_rows.append(dict(r))
defects["Filas duplicadas exactas en reservas_web (mismo reserva_id)"] = len(dups)

random.shuffle(web_rows)
random.shuffle(tel_rows)
random.shuffle(news_rows)

def write(name, rows):
    cols = [c for c in rows[0].keys() if not c.startswith("_")]
    with open(OUT / name, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=cols)
        w.writeheader()
        for r in rows:
            w.writerow({c: r[c] for c in cols})

write("reservas_web.csv", web_rows)
write("reservas_telefono.csv", tel_rows)
write("newsletter.csv", news_rows)

# ---------- verdad de referencia ----------
people_by_src = {}
for src, rows in (("web", web_rows), ("tel", tel_rows), ("news", news_rows)):
    for r in rows:
        people_by_src.setdefault(r["_p"], set()).add(src)
multi = sum(1 for s in people_by_src.values() if len(s) > 1)

lines = [
    "# Defectos inyectados a proposito (verdad de referencia)",
    "",
    "Generado por `scripts/generate_data.py` con semilla fija 2026. Todos los datos son inventados.",
    "",
    "## Filas por fuente",
    "",
    f"- reservas_web.csv: {len(web_rows)} filas",
    f"- reservas_telefono.csv: {len(tel_rows)} filas",
    f"- newsletter.csv: {len(news_rows)} filas",
    f"- Total: {len(web_rows) + len(tel_rows) + len(news_rows)} filas",
    "",
    "## Personas reales detras de los datos",
    "",
    f"- Personas distintas en total: {len(people_by_src)}",
    f"- Personas que aparecen en mas de una fuente: {multi}",
    f"- Personas que aparecen solo en la newsletter (prospectos): {len(news_only)}",
    "",
    "## Defectos",
    "",
]
for k, v in defects.items():
    lines.append(f"- {k}: {v}")
lines += [
    "- Emails con mayusculas mezcladas o espacios delante/detras: aprox. 55% de los emails",
    "- Moviles en 5 formatos: 612345678, +34 612 345 678, 612-34-56-78, 0034612345678, 612 34 56 78",
    "- Nombres: 'María López' en la web y 'MARIA LOPEZ' sin tildes en el telefono; dobles espacios",
    "- Fechas: yyyy-mm-dd en la web y la newsletter, dd/mm/yyyy en el telefono",
    "",
    "## Lo que deberia salir si la resolucion de identidad es correcta",
    "",
    f"- Contactos unicos esperados: {len(people_by_src)} personas reales "
    f"+ {len(name_city_candidates)} contactos que quedan separados a proposito y en cola de revision "
    f"(pasada 4 no fusiona) = {len(people_by_src) + len(name_city_candidates)}",
    f"- Fusiones de la pasada 3 (mismo movil, distinto email): {len(two_emails)}",
    f"- Parejas en cola de revision (pasada 4): {len(name_city_candidates)}",
]
(OUT / "DEFECTOS.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
print("\n".join(lines))
