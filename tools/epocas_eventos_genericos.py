#!/usr/bin/env python3
"""Eventos genéricos de hoy en las épocas (docs/EPOCAS.md, «Eventos genéricos de hoy»; §FD).

tools/epocas_eventos_genericos.json clasifica, a mano, cada evento de data/eventos.json con «desde» (primer año en que el hecho tiene
sentido; null = atemporal) y una razón. tools/importar_epocas.py copia los años a data/epocas/indice.json › escenario.eventos_genericos y
Epoca.a_escenario quita de la partida de un gobierno los eventos cuyo «desde» es posterior al año en que empieza (campo «quitar_eventos»
del escenario, que viaja en el guardado). Este módulo revisa la clasificación: que cubra exactamente los eventos del juego, que los años
estén en el rango del motor de épocas y que una cadena se quite entera o se quede entera.

Fechas fijas («fecha_fija»: {dia: "MM-DD", vez: k, por_anio: {"AAAA": "MM-DD"}}, revisión del 22-dic-2026): eventos anclados a una fecha
civil (Fiestas Patrias, Cuenta Pública, Ley de Presupuestos, aniversarios, Navidad…). El juego los programa por día del mandato contado
desde el 11 de marzo; en un gobierno de época con otro inicio, Epoca.a_escenario los mueve (campo «mover_eventos» del escenario) a la
k-ésima vez que llega esa fecha desde el inicio del mandato, o los quita si cae después del mandato. `por_anio` cambia la fecha desde ese
año (la Cuenta Pública: 1 de junio con la Constitución de 1833, 21 de mayo de 1925 a 2016 y 1 de junio desde 2017, Ley 21.011). Este
módulo comprueba que la k y la fecha calzan con el día del juego (±1 por los bisiestos). «mandato_anios»: el evento solo queda en los
gobiernos que duran esa cantidad de años (la mitad del mandato de 4 años). «desde_el_fin» (true; repaso conjunto 2, R1 · E6): el evento
queda a la misma distancia del fin real del mandato que en el juego (la elección presidencial: «En cuatro semanas se elige a quien te
sucede», 139 días antes del fin en el juego), no en su día fijo. «en_curso» (true; repaso conjunto 2, R1): un evento al azar de gobierno
que un gobierno en funciones el 1 de enero de su «desde» recibe desde ese día (el terremoto de hoy desde 1965, con Frei Montalva).

Cadenas (grupos que se quitan o se quedan juntos): una opción con «cadena» (seguimiento N semanas después), un «plazo» (la crisis que
sigue si no se resuelve), un «requiere» con la decisión de otro evento y las escenas de varias rondas (mismo «escena.nombre»).

Uso:
  python3 tools/epocas_eventos_genericos.py              revisa la clasificación y su copia en data/epocas/indice.json (lo que corre el CI)
  python3 tools/epocas_eventos_genericos.py --volcar     id | tipo | etapa | título | descripción | opciones, para clasificar leyendo
  python3 tools/epocas_eventos_genericos.py --resumen    cuántos eventos quedan en un gobierno de cada año de referencia
"""
import json
import re
import sys
from datetime import date, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CLASIFICACION = ROOT / "tools" / "epocas_eventos_genericos.json"
EVENTOS = ROOT / "data" / "eventos.json"
LEYES = ROOT / "data" / "leyes.json"
INDICE = ROOT / "data" / "epocas" / "indice.json"
ANIO_MIN = 1541  # primer gobierno del motor de épocas (Pedro de Valdivia)
ANIO_MAX = 2026  # calendario del juego (data/leyes.json › calendario.fecha_inicio_mandato)
REFERENCIAS = (1541, 1833, 1891, 1938, 1970, 1990, 2010, 2022, 2026)
CLAVES = {"desde", "razon", "fecha_fija", "mandato_anios", "con_congreso", "desde_el_fin", "en_curso"}
MAX_VEZ = 5  # la k de una fecha fija: el mandato del juego tiene 4 años (y un poco)
TOLERANCIA_DIAS = 1  # el juego cuenta los años de 365 días: en un bisiesto su día queda uno antes de la fecha


def leer(ruta: Path):
    return json.loads(ruta.read_text(encoding="utf-8"))


def eventos_juego() -> list:
    return leer(EVENTOS)


def enlaces(ev: dict) -> list:
    """Ids de otros eventos con los que `ev` forma cadena (seguimiento, plazo o decisión requerida)."""
    out = [op["cadena"]["evento"] for op in ev.get("opciones", []) if isinstance(op.get("cadena"), dict)]
    if isinstance(ev.get("plazo"), dict) and "evento" in ev["plazo"]:
        out.append(ev["plazo"]["evento"])
    req = ev.get("requiere")
    if isinstance(req, dict) and isinstance(req.get("decision"), dict):
        out.append(req["decision"]["evento"])
    return out


def grupos(eventos: list) -> list:
    """Componentes de las cadenas (unión de enlaces y escenas de varias rondas), cada una como lista de ids en el orden del catálogo."""
    padre = {e["id"]: e["id"] for e in eventos}

    def raiz(x):
        while padre[x] != x:
            padre[x] = padre[padre[x]]
            x = padre[x]
        return x

    def unir(a, b):
        if a in padre and b in padre:
            padre[raiz(a)] = raiz(b)
    escenas: dict = {}
    for e in eventos:
        for otro in enlaces(e):
            unir(e["id"], otro)
        if isinstance(e.get("escena"), dict):
            escenas.setdefault(e["escena"].get("nombre"), []).append(e["id"])
    for ids in escenas.values():
        for x in ids[1:]:
            unir(ids[0], x)
    comp: dict = {}
    for e in eventos:
        comp.setdefault(raiz(e["id"]), []).append(e["id"])
    return [c for c in comp.values() if len(c) > 1]


def revisar(clasif: dict, eventos: list) -> list:
    """Errores de la clasificación frente al catálogo (vacía si está bien)."""
    err = []
    tabla = clasif.get("eventos")
    if not isinstance(tabla, dict):
        return ["la clasificación no trae «eventos»"]
    ids = [e["id"] for e in eventos]
    progs = {e["id"] for e in eventos if e.get("tipo") == "programado" and e.get("etapa") == "gobierno" and isinstance(e.get("dia_objetivo"), int)}
    azar = {e["id"] for e in eventos if e.get("tipo") == "aleatorio_semilla" and e.get("etapa") == "gobierno"}
    en_cadena = {i for g in grupos(eventos) for i in g}
    err += [f"falta clasificar «{i}»" for i in ids if i not in tabla]
    err += [f"«{i}» no es un evento de data/eventos.json" for i in tabla if i not in ids]
    for i, c in tabla.items():
        d = c.get("desde") if isinstance(c, dict) else "?"
        if d is not None and (not isinstance(d, int) or isinstance(d, bool) or not ANIO_MIN <= d <= ANIO_MAX):
            err.append(f"«{i}»: «desde» debe ser un año de {ANIO_MIN} a {ANIO_MAX} o null (hay {d!r})")
        if not isinstance(c, dict) or not isinstance(c.get("razon"), str) or not c["razon"].strip() or not {"desde", "razon"} <= set(c) <= CLAVES:
            err.append(f"«{i}»: lleva «desde», una «razon» de una línea y, si hace falta, «fecha_fija» y «mandato_anios»")
        elif "\n" in c["razon"]:
            err.append(f"«{i}»: la razón va en una línea")
        elif "mandato_anios" in c and (not isinstance(c["mandato_anios"], int) or isinstance(c["mandato_anios"], bool) or not 1 <= c["mandato_anios"] <= 10):
            err.append(f"«{i}»: «mandato_anios» es un entero de 1 a 10")
        elif "con_congreso" in c and c["con_congreso"] is not True:
            err.append(f"«{i}»: «con_congreso» solo puede ser true")
        elif "desde_el_fin" in c and (c["desde_el_fin"] is not True or "fecha_fija" in c or i not in progs):
            err.append(f"«{i}»: «desde_el_fin» solo puede ser true, en un evento programado del gobierno y sin «fecha_fija»")
        elif "en_curso" in c and (c["en_curso"] is not True or i not in azar or i in en_cadena or c.get("desde") is None):
            err.append(f"«{i}»: «en_curso» solo puede ser true, en un evento al azar del gobierno que no es de una cadena y con «desde»")
    if err:
        return err
    err += revisar_fechas(tabla, eventos)
    for g in grupos(eventos):
        valores = {json.dumps([tabla[i]["desde"], tabla[i].get("mandato_anios")]) for i in g}
        if len(valores) > 1:
            pares = ", ".join("%s=%s" % (i, tabla[i]["desde"]) for i in g)
            err.append(f"cadena con años distintos (se quitaría a medias): {pares}")
    return err


def mes_dia(v) -> bool:
    """¿Es un «MM-DD» que existe todos los años? (el 29 de febrero no: no llega cada año)."""
    if not isinstance(v, str) or not re.fullmatch(r"[0-9]{2}-[0-9]{2}", v) or v == "02-29":
        return False
    try:
        date.fromisoformat("2001-" + v)
    except ValueError:
        return False
    return True


def dia_del_anio(ff: dict, anio: int) -> str:
    """«MM-DD» de la fecha fija en `anio`: el de la clave de `por_anio` más reciente que no pase de `anio`, o «dia»."""
    md = ff["dia"]
    for k in sorted(ff.get("por_anio", {}), key=int):
        if int(k) <= anio:
            md = ff["por_anio"][k]
    return md


def fecha_fija(ff: dict, inicio: date) -> date:
    """La `vez`-ésima vez que llega la fecha desde `inicio` (incluido), como Epoca/EpocaEventos.fechas_fijas."""
    n = 0
    anio = inicio.year
    while True:
        f = date.fromisoformat(f"{anio:04d}-{dia_del_anio(ff, anio)}")
        if f >= inicio:
            n += 1
            if n == ff["vez"]:
                return f
        anio += 1


def revisar_fechas(tabla: dict, eventos: list) -> list:
    """Forma de «fecha_fija» y que calce con el día del juego: un evento programado del gobierno cuya `vez`-ésima fecha desde el inicio del
    mandato del juego (data/leyes.json) es su «dia_objetivo» (±TOLERANCIA_DIAS)."""
    err = []
    inicio = date.fromisoformat(leer(LEYES)["calendario"]["fecha_inicio_mandato"])
    por_id = {e["id"]: e for e in eventos}
    for i, c in tabla.items():
        ff = c.get("fecha_fija")
        if ff is None:
            continue
        pa = ff.get("por_anio", {}) if isinstance(ff, dict) else None
        if not isinstance(ff, dict) or set(ff) - {"dia", "vez", "por_anio"} or not mes_dia(ff.get("dia")) or not isinstance(ff.get("vez"), int) \
                or isinstance(ff.get("vez"), bool) or not 1 <= ff["vez"] <= MAX_VEZ or not isinstance(pa, dict) \
                or any(not re.fullmatch(r"[0-9]{4}", k) or not ANIO_MIN <= int(k) <= ANIO_MAX or not mes_dia(v) for k, v in pa.items()):
            err.append(f"«{i}»: «fecha_fija» va como {{dia: MM-DD, vez: 1 a {MAX_VEZ}, por_anio: {{AAAA: MM-DD}}}}")
            continue
        ev = por_id[i]
        if ev.get("tipo") != "programado" or ev.get("etapa", "gobierno") != "gobierno":
            err.append(f"«{i}»: solo un evento programado del gobierno tiene fecha fija")
            continue
        juego = inicio + timedelta(days=int(ev["dia_objetivo"]) - 1)
        f = fecha_fija(ff, inicio)
        if abs((f - juego).days) > TOLERANCIA_DIAS:
            err.append(f"«{i}»: su fecha fija cae el {f} y en el juego es el {juego} (día {ev['dia_objetivo']}): revisa «dia» y «vez»")
    return err


def fechas_por_id(clasif: dict) -> dict:
    """{id: fecha_fija} de los eventos anclados a una fecha civil: lo que se copia a indice.json."""
    return {i: c["fecha_fija"] for i, c in clasif["eventos"].items() if "fecha_fija" in c}


def mandato_por_id(clasif: dict) -> dict:
    """{id: años} de los eventos que solo van en mandatos de ese largo: lo que se copia a indice.json."""
    return {i: c["mandato_anios"] for i, c in clasif["eventos"].items() if "mandato_anios" in c}


def fin_por_id(clasif: dict) -> list:
    """Ids de los eventos que se cuentan desde el fin del mandato (repaso conjunto 2, R1 · E6: «En cuatro semanas se elige a quien te
    sucede»): en un gobierno de época quedan a la misma distancia del fin real que en el juego. Lo que se copia a indice.json ›
    escenario.eventos_genericos.desde_el_fin (Epoca.a_escenario los mueve con EpocaEventos.desde_el_fin)."""
    return [i for i, c in clasif["eventos"].items() if c.get("desde_el_fin") is True]


def curso_por_id(clasif: dict) -> list:
    """Ids de los eventos al azar que un gobierno en funciones el 1 de enero de su «desde» recibe desde ese día (repaso conjunto 2, R1:
    el terremoto de hoy, desde 1965, también con Frei Montalva, que asumió en 1964). Lo que se copia a indice.json ›
    escenario.eventos_genericos.en_curso (Epoca.a_escenario: EpocaEventos.en_curso)."""
    return [i for i, c in clasif["eventos"].items() if c.get("en_curso") is True]


def congreso_por_id(clasif: dict) -> list:
    """Ids de los eventos que suponen un Congreso en funciones (presupuesto, elección presidencial), en orden: Epoca.a_escenario los quita
    en las épocas sin Congreso (R1-dictadura). Lo que se copia a indice.json › escenario.eventos_genericos.con_congreso."""
    return [i for i, c in clasif["eventos"].items() if c.get("con_congreso") is True]


def copia_indice(clasif: dict) -> dict:
    """Lo que tools/importar_epocas.py copia a indice.json › escenario.eventos_genericos (y lo que su --verificar compara)."""
    return {"desde": desde_por_id(clasif), "fecha_fija": fechas_por_id(clasif), "mandato_anios": mandato_por_id(clasif),
            "con_congreso": congreso_por_id(clasif), "desde_el_fin": fin_por_id(clasif), "en_curso": curso_por_id(clasif)}


def desde_por_id(clasif: dict) -> dict:
    """{id: año} de los eventos con «desde» (los atemporales no van): lo que se copia a indice.json."""
    return {i: c["desde"] for i, c in clasif["eventos"].items() if c["desde"] is not None}


def quitados(desde: dict, anio: int) -> list:
    """Ids que se quitan en un gobierno que empieza en `anio` (misma regla que Epoca.a_escenario)."""
    return [i for i, d in desde.items() if d > anio]


def autoprueba(clasif: dict, eventos: list) -> list:
    """Pruebas negativas: una cadena partida, un año fuera de rango, un evento sin clasificar y uno que sobra deben dar error."""
    fallos = []
    g = grupos(eventos)
    aleatorio = next(e["id"] for e in eventos if e["tipo"] != "programado")
    if not g:
        return ["autoprueba: no se encontraron cadenas en data/eventos.json"]
    casos = {
        "cadena partida": lambda t: t[g[0][0]].update(desde=(t[g[0][0]]["desde"] or ANIO_MIN) + 1),
        "año fuera de rango": lambda t: t[eventos[0]["id"]].update(desde=1200),
        "año que no es entero": lambda t: t[eventos[0]["id"]].update(desde="1990"),
        "sin razón": lambda t: t[eventos[0]["id"]].update(razon=""),
        "evento sin clasificar": lambda t: t.pop(eventos[0]["id"]),
        "evento que sobra": lambda t: t.update(evt_no_existe={"desde": None, "razon": "x"}),
        "clave desconocida": lambda t: t[eventos[0]["id"]].update(otra=1),
        "fecha fija que no calza": lambda t: t["evt_fiestas_patrias_a1"].update(fecha_fija={"dia": "09-18", "vez": 2}),
        "fecha fija con otra fecha": lambda t: t["evt_fiestas_patrias_a1"].update(fecha_fija={"dia": "10-18", "vez": 1}),
        "fecha fija el 29 de febrero": lambda t: t["evt_fiestas_patrias_a1"].update(fecha_fija={"dia": "02-29", "vez": 1}),
        "fecha fija con por_anio malo": lambda t: t["evt_fiestas_patrias_a1"].update(fecha_fija={"dia": "09-18", "vez": 1, "por_anio": {"19": "09-18"}}),
        "fecha fija en un evento aleatorio": lambda t: t[aleatorio].update(fecha_fija={"dia": "09-18", "vez": 1}),
        "mandato_anios no entero": lambda t: t[eventos[0]["id"]].update(mandato_anios="4"),
        "cadena con mandato_anios a medias": lambda t: t[g[0][0]].update(mandato_anios=4),
        "desde_el_fin en un evento aleatorio": lambda t: t[aleatorio].update(desde_el_fin=True),
        "desde_el_fin con fecha fija": lambda t: t["evt_fiestas_patrias_a1"].update(desde_el_fin=True),
        "en_curso en un evento programado": lambda t: t["evt_fiestas_patrias_a1"].update(en_curso=True),
        "en_curso en un evento de cadena": lambda t: t[g[0][0]].update(en_curso=True),
    }
    for nombre, romper in casos.items():
        c = json.loads(json.dumps(clasif))
        romper(c["eventos"])
        if not revisar(c, eventos):
            fallos.append(f"autoprueba: no se detecta «{nombre}»")
    return fallos


def verificar() -> int:
    clasif = leer(CLASIFICACION)
    eventos = eventos_juego()
    err = revisar(clasif, eventos) + autoprueba(clasif, eventos)
    ind = leer(INDICE) if INDICE.exists() else {}
    copia = ind.get("escenario", {}).get("eventos_genericos", {}).get("desde")
    gen = ind.get("escenario", {}).get("eventos_genericos", {})
    if not err and (copia != desde_por_id(clasif) or gen.get("fecha_fija") != fechas_por_id(clasif) or gen.get("mandato_anios") != mandato_por_id(clasif) or gen.get("con_congreso") != congreso_por_id(clasif)):
        err.append("data/epocas/indice.json › escenario.eventos_genericos no coincide con la clasificación: corre tools/importar_epocas.py")
    for x in err:
        print("ERROR:", x)
    if not err:
        d = desde_por_id(clasif)
        print(f"OK: {len(eventos)} eventos genéricos clasificados ({len(eventos) - len(d)} atemporales, {len(fechas_por_id(clasif))} con fecha fija), "
              f"{len(grupos(eventos))} cadenas enteras, copia en indice.json al día")
    return 1 if err else 0


def volcar() -> int:
    for e in eventos_juego():
        ops = " / ".join(o.get("texto", "") for o in e.get("opciones", []))
        print(f"{e['id']} | {e['tipo']} | {e['etapa']} | {e['titulo']} | {e['descripcion']} | {ops}")
    return 0


def resumen() -> int:
    clasif = leer(CLASIFICACION)
    d = desde_por_id(clasif)
    total = len(clasif["eventos"])
    print(f"{total} eventos; atemporales: {total - len(d)}")
    for a in REFERENCIAS:
        q = quitados(d, a)
        print(f"gobierno de {a}: se quitan {len(q)}, quedan {total - len(q)}")
    return 0


if __name__ == "__main__":
    if "--volcar" in sys.argv:
        sys.exit(volcar())
    if "--resumen" in sys.argv:
        sys.exit(resumen())
    sys.exit(verificar())
