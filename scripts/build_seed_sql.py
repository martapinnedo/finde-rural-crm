"""
Convierte los CSV de /data en supabase/02_seed.sql (INSERTs de las filas tal cual).
Asi la carga queda en el repositorio y cualquiera puede ver como llegaron los datos.

Uso:  python3 scripts/build_seed_sql.py
"""
import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"

CASAS = [
    ("GRE-01", "El Pajar de Gredos", "Sierra de Gredos"),
    ("GRE-02", "Casa del Tormes", "Sierra de Gredos"),
    ("GUA-01", "La Cabaña del Puerto", "Sierra de Guadarrama"),
    ("GUA-02", "Casona de Rascafría", "Sierra de Guadarrama"),
    ("GUA-03", "El Mirador de Peñalara", "Sierra de Guadarrama"),
    ("VER-01", "La Garganta", "La Vera"),
    ("VER-02", "Casa de los Cerezos", "La Vera"),
    ("RIA-01", "La Pizarra Negra", "Sierra de Ayllón"),
    ("RIA-02", "El Hayedo", "Sierra de Ayllón"),
    ("CAZ-01", "Cortijo del Guadalquivir", "Sierra de Cazorla"),
    ("PIC-01", "Casa de la Braña", "Picos de Europa"),
    ("PIC-02", "El Hórreo", "Picos de Europa"),
]


def q(v):
    return "'" + v.replace("'", "''") + "'"


def inserts(table, csv_name):
    with open(DATA / csv_name, encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    cols = list(rows[0].keys())
    out = [f"-- {csv_name}: {len(rows)} filas", f"insert into {table} ({', '.join(cols)}) values"]
    vals = ["  (" + ", ".join(q(r[c]) for c in cols) + ")" for r in rows]
    out.append(",\n".join(vals) + ";")
    return "\n".join(out), len(rows)


parts = [
    "-- =====================================================================",
    "-- Finde Rural · Carga de datos (generado por scripts/build_seed_sql.py)",
    "-- Las filas se cargan EXACTAMENTE como estan en los CSV de /data.",
    "-- =====================================================================",
    "",
    "truncate source_web, source_telefono, source_newsletter restart identity;",
    "",
    "insert into casa (casa_codigo, nombre, zona) values",
    ",\n".join(f"  ({q(c)}, {q(n)}, {q(z)})" for c, n, z in CASAS)
    + "\non conflict (casa_codigo) do update set nombre = excluded.nombre, zona = excluded.zona;",
    "",
]
for table, name in (("source_web", "reservas_web.csv"),
                    ("source_telefono", "reservas_telefono.csv"),
                    ("source_newsletter", "newsletter.csv")):
    sql, n = inserts(table, name)
    parts += [sql, ""]
    print(f"{table}: {n} filas")

(ROOT / "supabase" / "02_seed.sql").write_text("\n".join(parts), encoding="utf-8")
