#!/usr/bin/env python3
"""Habitantes, destinos y red de Metro por zona del plano de Gran Santiago, para analizar las líneas que traza el jugador.

Entrada : data/geo/urbano_real.json, data/geo/edificios_santiago.bin y data/geo/metro_futuro.json (OpenStreetMap, ya en el repositorio) y
          un GeoJSON con las comunas de la Región Metropolitana (límites de la BCN; propiedad «Comuna»), que no se guarda en el repositorio.
Salida  : data/geo/demanda_santiago.json: una malla de 65 × 53 celdas de unos 400 m con la comuna, los habitantes y los destinos de cada una,
          y la red real (estaciones y trazado simplificado).
Método  : la población de cada comuna es la del Censo 2024 (INE). Se reparte dentro de la comuna según los metros de calle residencial de
          cada celda, y solo entra la parte de la comuna que cae en el plano (DENTRO, estimación del juego). «Destinos» son miles de m² construidos en
          edificios de 6 pisos o más, más una parte del resto: una aproximación de oficinas, comercio y servicios (supuesto del juego).
Uso     : python3 tools/geo/demanda_santiago.py <comunas_rm.geojson>
"""
import json
import math
import struct
import sys
from pathlib import Path

GEO = Path(__file__).resolve().parents[2] / "data" / "geo"
COLUMNAS, FILAS = 65, 53
ANCHO_M, ALTO_M = 26003.0, 21128.0
PISOS_ALTO, PESO_BAJO = 6, 0.15
TOL_TRAZADO = 0.0015  # ~35 m: simplificación de los trazados reales
# Censo 2024 (INE), población censada por comuna
CENSO = {
    "Santiago": 438856, "Cerrillos": 85041, "Cerro Navia": 127250, "Conchalí": 121587, "El Bosque": 155257, "Estación Central": 181049,
    "Huechuraba": 101808, "Independencia": 116943, "La Cisterna": 103157, "La Florida": 374836, "La Granja": 112022, "La Pintana": 175421,
    "La Reina": 89870, "Las Condes": 296134, "Lo Espejo": 87295, "Lo Prado": 91290, "Macul": 123800, "Maipú": 503635, "Ñuñoa": 241467,
    "Pedro Aguirre Cerda": 96062, "Peñalolén": 236478, "Providencia": 143974, "Pudahuel": 227820, "Quilicura": 205624, "Quinta Normal": 129351,
    "Recoleta": 154615, "Renca": 143622, "San Joaquín": 95602, "San Miguel": 150829, "San Ramón": 76002, "Vitacura": 86420,
    "Puente Alto": 568086, "San Bernardo": 306371,
}
# Parte de la población de la comuna que vive dentro del plano (estimación del juego; el resto de las comunas entra completo)
DENTRO = {"Peñalolén": 0.9, "Las Condes": 0.9, "Vitacura": 0.75, "Conchalí": 0.75, "El Bosque": 0.75, "La Florida": 0.95, "La Pintana": 0.3,
          "Maipú": 0.9, "Pudahuel": 0.75, "Puente Alto": 0.12, "Huechuraba": 0.2, "San Bernardo": 0.15, "Quilicura": 0.05}


def en_anillo(x, y, anillo):
    dentro, j = False, len(anillo) - 1
    for i in range(len(anillo)):
        xi, yi = anillo[i][:2]
        xj, yj = anillo[j][:2]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            dentro = not dentro
        j = i
    return dentro


def simplificar(p, tol):
    if len(p) < 3:
        return p
    (ax, ay), (bx, by) = p[0], p[-1]
    largo = math.hypot(bx - ax, by - ay)
    peor, k = -1.0, 0
    for i in range(1, len(p) - 1):
        px, py = p[i]
        if largo < 1e-9:
            d = math.hypot(px - ax, py - ay)
        else:
            t = max(0.0, min(1.0, ((px - ax) * (bx - ax) + (py - ay) * (by - ay)) / largo ** 2))
            d = math.hypot(px - ax - t * (bx - ax), py - ay - t * (by - ay))
        if d > peor:
            peor, k = d, i
    if peor <= tol:
        return [p[0], p[-1]]
    return simplificar(p[:k + 1], tol)[:-1] + simplificar(p[k:], tol)


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    urbano = json.loads((GEO / "urbano_real.json").read_text(encoding="utf-8"))
    oeste, sur, este, norte = urbano["bbox"]
    poligonos = []
    for f in json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))["features"]:
        g = f["geometry"]
        for p in [g["coordinates"]] if g["type"] == "Polygon" else g["coordinates"]:
            xs, ys = [q[0] for q in p[0]], [q[1] for q in p[0]]
            poligonos.append((f["properties"]["Comuna"], p[0], min(xs), max(xs), min(ys), max(ys)))

    def comuna_en(x, y):
        lon, lat = oeste + x * (este - oeste), norte - y * (norte - sur)
        for nombre, anillo, x0, x1, y0, y1 in poligonos:
            if x0 <= lon <= x1 and y0 <= lat <= y1 and en_anillo(lon, lat, anillo):
                return nombre
        return ""

    n = COLUMNAS * FILAS
    comuna = [comuna_en((i % COLUMNAS + 0.5) / COLUMNAS, (i // COLUMNAS + 0.5) / FILAS) for i in range(n)]
    calle = [0.0] * n
    for c in urbano["calles"]:
        peso = {4: 1.0, 3: 1.0, 2: 0.5}.get(c["c"], 0.0)
        for a, b in zip(c["p"], c["p"][1:]):
            m = math.hypot((a[0] - b[0]) * ANCHO_M, (a[1] - b[1]) * ALTO_M)
            trozos = max(1, round(m / 100.0))
            for k in range(trozos):
                t = (k + 0.5) / trozos
                x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                if 0 <= x < 1 and 0 <= y < 1:
                    calle[int(y * FILAS) * COLUMNAS + int(x * COLUMNAS)] += peso * m / trozos
    total = {}
    for i in range(n):
        total[comuna[i]] = total.get(comuna[i], 0.0) + calle[i]
    hab = [round(CENSO.get(comuna[i], 0) * DENTRO.get(comuna[i], 1.0) * calle[i] / total[comuna[i]]) if total[comuna[i]] else 0 for i in range(n)]
    crudo = (GEO / "edificios_santiago.bin").read_bytes()
    dest = [0.0] * n
    for i in range(struct.unpack("<I", crudo[:4])[0]):
        x, y, w, d, _ang, pisos = struct.unpack("<HHBBBB", crudo[4 + 8 * i:12 + 8 * i])
        cx, cy = min(COLUMNAS - 1, int(x / 65535 * COLUMNAS)), min(FILAS - 1, int(y / 65535 * FILAS))
        dest[cy * COLUMNAS + cx] += w * d * max(1, pisos) / 1000.0 * (1.0 if pisos >= PISOS_ALTO else PESO_BAJO)
    nombres = sorted({c for c in comuna if c})
    lineas = {}
    for m in urbano["metro"]:
        lineas[m["id"]] = {"trazado": m["vias"], "abre": ""}
    estaciones = [{"n": e["n"], "p": [round(v, 4) for v in e["p"]], "l": list(e["l"])} for e in urbano["estaciones"]]
    por_nombre = {e["n"].lower().replace("-", " "): e for e in estaciones}
    for lid, f in json.loads((GEO / "metro_futuro.json").read_text(encoding="utf-8"))["lineas"].items():
        lineas[lid] = {"trazado": f["vias"], "abre": f["apertura_fecha"]}
        for e in f["estaciones"]:
            if not (0 <= e["p"][0] <= 1 and 0 <= e["p"][1] <= 1):
                continue
            ya = por_nombre.get(e["n"].lower().replace("-", " "))
            if ya is None:
                ya = {"n": e["n"], "p": [round(v, 4) for v in e["p"]], "l": []}
                estaciones.append(ya)
                por_nombre[e["n"].lower().replace("-", " ")] = ya
            if lid not in ya["l"]:
                ya["l"].append(lid)
    for v in lineas.values():
        v["trazado"] = [[[round(x, 4), round(y, 4)] for x, y in simplificar([tuple(q) for q in via], TOL_TRAZADO)] for via in v["trazado"]]
    salida = {
        "nota": "Generado por tools/geo/demanda_santiago.py. Celdas por filas, de norponiente a suroriente. «hab»: habitantes; «dest»: destinos "
                "(miles de m² en edificios altos y parte del resto). El reparto dentro de cada comuna es una estimación del juego.",
        "fuente": ["fuentes.json#censo_2024_comunas_rm", "fuentes.json#bcn_comunas_vectorial", "fuentes.json#osm_odbl"],
        "columnas": COLUMNAS, "filas": FILAS, "plano_m": [ANCHO_M, ALTO_M], "comunas": nombres,
        "comuna": [nombres.index(c) if c else -1 for c in comuna], "hab": hab, "dest": [round(v) for v in dest],
        "red": {"lineas": lineas, "estaciones": estaciones},
        "rio": [[[round(x, 4), round(y, 4)] for x, y in simplificar([tuple(q) for q in r], TOL_TRAZADO)] for r in urbano["rio"]],
    }
    (GEO / "demanda_santiago.json").write_text(json.dumps(salida, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print("OK: %d habitantes, %d mil m² de destinos, %d estaciones, %d celdas" % (sum(hab), sum(salida["dest"]), len(estaciones), n))


if __name__ == "__main__":
    main()
