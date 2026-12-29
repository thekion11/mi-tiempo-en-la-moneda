#!/usr/bin/env python3
"""Mazo por época (docs/EPOCAS.md, «Mazo por época»; §FD).

tools/epocas_cartas.json da, para cada carta del juego (data/cartas.json, cartas_reales.json y cartas_curadas.json), «desde» (primer año en
que la carta tiene sentido; null = atemporal), una razón de una línea y el método: una regla documentada con su fuente («regla:<id>»)
o la lectura del texto («manual»). tools/importar_epocas.py copia los años a data/epocas/indice.json › escenario.cartas.desde y
Epoca.a_escenario quita de la partida de un gobierno las cartas cuyo «desde» es posterior al año en que empieza (campo «quitar_cartas»
del escenario, que viaja en el guardado), con un piso para que el mazo nunca quede corto (EscenarioCartas.reservar).

Reglas (sección «reglas» del JSON, cada una con su fuente):
- «boletin»: proyecto de ley o reforma real (cartas_reales.json con boletín): el año de su ingreso al Congreso (meta.fecha_ingreso).
- «cartera»: proyecto público de la cartera de inversión vigente (corte de la fuente 2026): sin fecha de inicio en la fuente, se toma el
  período presidencial en curso de la fuente (2022) como primer año, que es lo conservador: no aparece antes.
- «evento»: una carta que se desbloquea con un evento (disponibilidad.evento) no puede tener sentido antes que ese evento: su año es el
  mayor entre el suyo y el del evento (tools/epocas_eventos_genericos.json; un evento con fecha real, el año de esa fecha).
- «cotas»: palabras que nombran una institución, una ley o una tecnología con fecha de creación conocida (Metro 1975, Fonasa 1979, AFP
  1981, Internet 1995…). No clasifican por sí solas: son una cota mínima que se revisa contra cada carta clasificada a mano.
Las cartas diseñadas (cartas.json y cartas_curadas.json) se clasifican a mano («manual»), leyendo el texto (--volcar). Criterio
conservador: lo que no tiene una fecha segura queda para la era moderna (1990, «anio_desconocido»).

Uso:
  python3 tools/epocas_cartas.py              revisa la clasificación (cobertura, rangos, reglas, cotas, cadenas) y su copia en indice.json (CI)
  python3 tools/epocas_cartas.py --generar    vuelve a escribir la sección «cartas» desde las reglas y la sección «manual»
  python3 tools/epocas_cartas.py --volcar     id | categoría | título | textos | cota sugerida, para clasificar leyendo (solo diseñadas;
                                              --todas incluye las reales)
  python3 tools/epocas_cartas.py --resumen    cuántas cartas quedan en un gobierno de cada año de referencia, por método y por categoría
"""
import json
import re
import sys
from pathlib import Path

import epocas_eventos_genericos as eg

ROOT = Path(__file__).resolve().parents[1]
CLASIFICACION = ROOT / "tools" / "epocas_cartas.json"
ARCHIVOS_CARTAS = ("cartas.json", "cartas_reales.json", "cartas_curadas.json")  # el mismo orden que Datos.cargar_todo
INDICE = ROOT / "data" / "epocas" / "indice.json"
LEYES = ROOT / "data" / "leyes.json"
ANIO_MIN = eg.ANIO_MIN
ANIO_MAX = eg.ANIO_MAX
REFERENCIAS = (1541, 1833, 1891, 1938, 1970, 1990, 2010, 2022, 2026)
CLAVES = {"desde", "razon", "metodo"}
TIPOS_REALES = {"proyecto_publico", "proyecto_de_ley", "reforma_constitucional", "propuesta_constitucional"}  # = IndicesCartas.TIPOS_REALES


def leer(ruta: Path):
    return json.loads(ruta.read_text(encoding="utf-8"))


def cartas_juego() -> list:
    out = []
    for n in ARCHIVOS_CARTAS:
        out += leer(ROOT / "data" / n)
    return out


def textos(c: dict) -> str:
    """Todo el texto legible de una carta (lo que se mira para clasificarla y para las cotas)."""
    partes = [c.get("titulo", ""), c.get("sabor", "")]
    meta = c.get("meta") or {}
    partes += [meta.get("titulo_completo", ""), meta.get("mandante", "")]
    for k in ("diferido", "riesgo"):
        if isinstance(c.get(k), dict):
            partes.append(c[k].get("texto", ""))
    if isinstance(c.get("obra"), dict):
        partes.append(c["obra"].get("nombre", ""))
    if isinstance(c.get("corrector"), dict):
        partes.append(str(c["corrector"].get("unidad", "")))
    return " ".join(p for p in partes if isinstance(p, str) and p)


def anio_dato(c: dict, reglas: list) -> int:
    """Año más nuevo que cita el «dato real» de una carta (sus años escritos y sus cotas); 0 si no cita ninguno."""
    t = str(c.get("dato_real", ""))
    anios = [int(a) for a in re.findall(r"(?<![\d.])(1[5-9]\d\d|20[0-2]\d)(?![\d.]\d|\d)", t)]
    return max(anios + [r["desde"] for r in reglas if re.search(r["patron"], t, flags=re.IGNORECASE)] + [0])


def es_real(c: dict) -> bool:
    return (c.get("meta") or {}).get("tipo") in TIPOS_REALES


def cotas(c: dict, reglas: list) -> list:
    """[(año, id de la regla)] de las palabras de «cotas» que aparecen en el texto de la carta."""
    t = textos(c)
    out = []
    for r in reglas:
        if re.search(r["patron"], t, flags=re.IGNORECASE):
            out.append((r["desde"], r["id"]))
    return out


def _fuente_id(c: dict) -> str:
    """Id de la fuente de una carta («fuentes.json#mop_pnim_2020_2050» -> «mop_pnim_2020_2050»)."""
    return str(c.get("fuente", "")).split("#")[-1]


def anio_evento(ev_id: str, eventos: dict, clasif_ev: dict):
    """Año desde el que existe el evento: el de su clasificación genérica o el de su fecha real; None si es atemporal o no existe."""
    if ev_id in clasif_ev:
        return clasif_ev[ev_id].get("desde")
    ev = eventos.get(ev_id) or {}
    fr = (ev.get("meta") or {}).get("fecha_real")
    return int(str(fr)[:4]) if fr else None


def eventos_juego() -> dict:
    evs = leer(ROOT / "data" / "eventos.json") + leer(ROOT / "data" / "juego_eventos_reales.json") + leer(ROOT / "data" / "eventos_crisis.json")
    return {e["id"]: e for e in evs}


def clasificar(clasif: dict, cartas: list, eventos: dict, clasif_ev: dict) -> tuple:
    """Clasificación completa {id: {desde, razon, metodo}} desde las reglas de tipo, la sección «manual» y la regla del evento.
    Devuelve (tabla, errores)."""
    err = []
    manual = clasif.get("manual", {})
    fuentes = {f["id"]: f for f in leer(ROOT / "data" / "fuentes.json") if isinstance(f, dict) and "id" in f}
    tabla = {}
    for c in cartas:
        i = c["id"]
        meta = c.get("meta") or {}
        if i in manual:
            m = manual[i]
            d, razon, metodo = m.get("desde"), m.get("razon", ""), "manual"
        elif meta.get("tipo") in ("proyecto_de_ley", "reforma_constitucional") and re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}", str(meta.get("fecha_ingreso", ""))):
            d = int(meta["fecha_ingreso"][:4])
            razon = "Proyecto real ingresado al Congreso el %s (boletín %s)." % (meta["fecha_ingreso"], meta.get("boletin", "?"))
            metodo = "regla:boletin"
        elif meta.get("tipo") == "proyecto_publico":
            d = clasif["reglas_tipo"]["cartera"]["desde"]
            razon = "Proyecto de la cartera pública vigente (%s): sin fecha de inicio en la fuente." % meta.get("mandante", "?")
            metodo = "regla:cartera"
        elif meta.get("tipo") == "plan_nacional" and isinstance(fuentes.get(_fuente_id(c), {}).get("anio"), int):
            f = fuentes[_fuente_id(c)]
            d = f["anio"]
            razon = "Carta de un plan nacional: %s (%d)." % (f.get("titulo", "?")[:90], d)
            metodo = "regla:plan_nacional"
        else:
            err.append(f"«{i}»: no la cubre ninguna regla de tipo y no está en «manual»")
            continue
        if metodo != "manual":  # las cotas suben el año de una regla; a una clasificación manual se le exigen (revisar)
            for anio, rid in cotas(c, clasif["cotas"]):
                if d is None or anio > d:
                    d = anio
                    razon += " Nombra «%s» (desde %d)." % (rid, anio)
                    metodo = metodo.split("+")[0] + "+cota"
        ev = (c.get("disponibilidad") or {}).get("evento")
        if ev:
            de = anio_evento(ev, eventos, clasif_ev)
            if de is not None and (d is None or de > d):
                d = de
                razon += " Se desbloquea con el evento «%s» (desde %d)." % (ev, de)
                metodo += "+evento"
        tabla[i] = {"desde": d, "razon": razon, "metodo": metodo}
    return tabla, err


def revisar(clasif: dict, cartas: list, eventos: dict, clasif_ev: dict) -> list:
    """Errores de la clasificación frente al catálogo (vacía si está bien)."""
    err = []
    for k in ("reglas_tipo", "cotas", "manual", "cartas", "anio_desconocido"):
        if k not in clasif:
            err.append(f"la clasificación no trae «{k}»")
    if err:
        return err
    ids = [c["id"] for c in cartas]
    cc = clasif.get("con_congreso", {})
    if not isinstance(cc, dict):
        err.append("«con_congreso» es un diccionario {id de carta: razón de una línea}")
    else:
        for i, r in cc.items():
            if i not in ids:
                err.append(f"«con_congreso»: «{i}» no es una carta del juego")
            elif not isinstance(r, str) or not r.strip() or "\n" in r:
                err.append(f"«con_congreso»: «{i}» lleva una razón de una línea")
    if len(set(ids)) != len(ids):
        err.append("hay ids de carta repetidos en data/")
    por_id = {c["id"]: c for c in cartas}
    for i, m in clasif["manual"].items():
        if i not in por_id:
            err.append(f"«manual»: «{i}» no es una carta del juego")
        elif not isinstance(m, dict) or set(m) != {"desde", "razon"} or not isinstance(m.get("razon"), str) or not m["razon"].strip() or "\n" in m["razon"]:
            err.append(f"«manual»: «{i}» lleva solo «desde» y una «razon» de una línea")
    for r in clasif["cotas"]:
        if not isinstance(r, dict) or set(r) != {"id", "patron", "desde", "razon", "fuente"} or not _anio_ok(r.get("desde")) or r["desde"] is None:
            err.append(f"«cotas»: cada regla lleva id, patrón, desde (año), razón y fuente: {r!r:.80}")
            continue
        try:
            re.compile(r["patron"])
        except re.error:
            err.append(f"«cotas»: patrón no válido en «{r['id']}»")
    if err:
        return err
    tabla, e2 = clasificar(clasif, cartas, eventos, clasif_ev)
    err += e2
    for i, c in tabla.items():
        if not _anio_ok(c["desde"]):
            err.append(f"«{i}»: «desde» debe ser un año de {ANIO_MIN} a {ANIO_MAX} o null (hay {c['desde']!r})")
    if err:
        return err
    for c in cartas:  # cotas: una carta no puede tener sentido antes de la institución, ley o tecnología que nombra
        d = tabla[c["id"]]["desde"]
        for anio, rid in cotas(c, clasif["cotas"]):
            if d is None or d < anio:
                err.append(f"«{c['id']}»: nombra «{rid}» (desde {anio}) y está clasificada desde {d}")
        a = anio_dato(c, clasif["cotas"])  # el dato real más nuevo que la carta lleva «dato_desde»: la ficha no lo muestra en una época anterior
        if d is not None and a > d and int(c.get("dato_desde", 0)) < a:
            err.append(f"«{c['id']}»: su dato real cita {a} y la carta existe desde {d}: falta «dato_desde»: {a}")
    for c in cartas:  # cadena: la carta que se desbloquea con un evento no es anterior al evento
        ev = (c.get("disponibilidad") or {}).get("evento")
        de = anio_evento(ev, eventos, clasif_ev) if ev else None
        d = tabla[c["id"]]["desde"]
        if de is not None and (d is None or d < de):
            err.append(f"«{c['id']}»: se desbloquea con «{ev}» (desde {de}) y está clasificada desde {d}")
    guardada = clasif["cartas"]
    if not isinstance(guardada, dict) or guardada != tabla:
        malas = sorted(set(guardada) ^ set(tabla)) if isinstance(guardada, dict) else []
        malas += [i for i in tabla if isinstance(guardada, dict) and i in guardada and guardada[i] != tabla[i]]
        err.append(f"la sección «cartas» no coincide con las reglas y «manual» (corre --generar): {malas[:5]}")
    return err


def _anio_ok(d) -> bool:
    return d is None or (isinstance(d, int) and not isinstance(d, bool) and ANIO_MIN <= d <= ANIO_MAX)


def desde_por_id(clasif: dict) -> dict:
    """{id: año} de las cartas con «desde» (las atemporales no van): lo que se copia a indice.json, en el orden del catálogo."""
    return {i: c["desde"] for i, c in clasif["cartas"].items() if c["desde"] is not None}


def quitadas(desde: dict, anio: int) -> list:
    """Ids que se quitan en un gobierno que empieza en `anio` (antes del piso; misma regla que Epoca.cartas_fuera)."""
    return [i for i, d in desde.items() if d > anio]


def copia_indice() -> dict:
    """Lo que tools/importar_epocas.py copia a data/epocas/indice.json › escenario.cartas."""
    return {"nota": "Copia de tools/epocas_cartas.json (clasificación con su método y razón; ver ese archivo). «desde»: primer año en que "
                    "la carta tiene sentido; Epoca.a_escenario la quita de los gobiernos que empiezan antes (campo «quitar_cartas» del "
                    "escenario), junto con las que se desbloquean con un evento que se quita, y deja las necesarias para el piso del mazo "
                    "(EscenarioCartas.reservar). Las cartas que no están aquí son atemporales. «con_congreso»: las que suponen un Congreso en funciones; "
                    "se quitan de los gobiernos sin Congreso y el piso del mazo no las devuelve.",
            "desde": desde_por_id(leer(CLASIFICACION)), "con_congreso": con_congreso(leer(CLASIFICACION))}


def con_congreso(clasif: dict) -> list:
    """Ids de las cartas que suponen un Congreso en funciones (bancadas, comités, el Senado, debate en las cámaras), en el orden del
    catálogo: Epoca.a_escenario las quita de los gobiernos sin Congreso y el piso del mazo no las devuelve (repaso conjunto 2, R1 E4)."""
    cc = clasif.get("con_congreso", {})
    return [c["id"] for c in cartas_juego() if c["id"] in cc]


def errores_indice(copia: dict, clasif_ev: dict) -> list:
    """Errores de la clasificación y de su copia en indice.json (para tools/importar_epocas.py --verificar)."""
    clasif = leer(CLASIFICACION)
    err = [f"tools/epocas_cartas.json: {x}" for x in revisar(clasif, cartas_juego(), eventos_juego(), clasif_ev)]
    if copia != copia_indice():
        err.append("indice.json: escenario.cartas no coincide con tools/epocas_cartas.json (vuelve a importar)")
    return err


def autoprueba(clasif: dict, cartas: list, eventos: dict, clasif_ev: dict) -> list:
    """Pruebas negativas: cada error inyectado debe detectarse."""
    fallos = []
    disenada = next(c["id"] for c in cartas if c["id"] in clasif["manual"])
    real_ev = next(c["id"] for c in cartas if (c.get("disponibilidad") or {}).get("evento") and c["id"] not in clasif["manual"])
    con_cota = next((c["id"] for c in cartas if c["id"] in clasif["manual"] and cotas(c, clasif["cotas"])), None)
    casos = {
        "año fuera de rango": lambda k: k["manual"][disenada].update(desde=1200),
        "año que no es entero": lambda k: k["manual"][disenada].update(desde="1990"),
        "sin razón": lambda k: k["manual"][disenada].update(razon=""),
        "razón en dos líneas": lambda k: k["manual"][disenada].update(razon="a\nb"),
        "clave desconocida": lambda k: k["manual"][disenada].update(otra=1),
        "carta que sobra": lambda k: k["manual"].update(carta_que_no_existe={"desde": None, "razon": "x"}),
        "diseñada sin clasificar": lambda k: k["manual"].pop(disenada),
        "carta antes que su evento": lambda k: k["cartas"][real_ev].update(desde=ANIO_MIN),
        "sección cartas vieja": lambda k: k["cartas"][disenada].update(desde=ANIO_MAX),
        "cota con patrón malo": lambda k: k["cotas"].append({"id": "x", "patron": "(", "desde": 1990, "razon": "x", "fuente": "x"}),
        "cota sin fuente": lambda k: k["cotas"].append({"id": "x", "patron": "x", "desde": 1990, "razon": "x"}),
        "con_congreso con carta que no existe": lambda k: k.setdefault("con_congreso", {}).update(carta_que_no_existe="x"),
        "con_congreso sin razón": lambda k: k.setdefault("con_congreso", {}).update({disenada: ""}),
    }
    if con_cota:
        casos["carta antes que su cota"] = lambda k: k["manual"][con_cota].update(desde=ANIO_MIN)
    for nombre, romper in casos.items():
        k = json.loads(json.dumps(clasif))
        romper(k)
        if nombre not in ("sección cartas vieja", "carta antes que su evento"):  # las demás desfasan «cartas»: se regenera para probar solo su error
            try:
                t, e = clasificar(k, cartas, eventos, clasif_ev)
            except (re.error, TypeError, KeyError, AttributeError):
                t, e = {}, ["no se puede clasificar"]
            if not e and all(_anio_ok(x["desde"]) for x in t.values()):
                k["cartas"] = t
        if not revisar(k, cartas, eventos, clasif_ev):
            fallos.append(f"autoprueba: no se detecta «{nombre}»")
    return fallos


def verificar() -> int:
    clasif = leer(CLASIFICACION)
    cartas = cartas_juego()
    eventos = eventos_juego()
    clasif_ev = eg.leer(eg.CLASIFICACION)["eventos"]
    err = revisar(clasif, cartas, eventos, clasif_ev)
    if not err:
        err += autoprueba(clasif, cartas, eventos, clasif_ev)
        if not errores_indice(dict(copia_indice(), desde={}), clasif_ev):
            err.append("autoprueba: no se detecta una copia en indice.json que no coincide")
    ind = leer(INDICE) if INDICE.exists() else {}
    if not err and ind.get("escenario", {}).get("cartas") != copia_indice():
        err.append("data/epocas/indice.json › escenario.cartas no coincide con la clasificación: corre tools/importar_epocas.py")
    for x in err:
        print("ERROR:", x)
    if not err:
        d = desde_por_id(clasif)
        metodos: dict = {}
        for c in clasif["cartas"].values():
            m = c["metodo"].split("+")[0]
            metodos[m] = metodos.get(m, 0) + 1
        print(f"OK: {len(cartas)} cartas clasificadas ({len(cartas) - len(d)} atemporales; por método {dict(sorted(metodos.items()))}), "
              f"{len(clasif['cotas'])} cotas revisadas, cadenas con su evento, copia en indice.json al día")
    return 1 if err else 0


def generar() -> int:
    clasif = leer(CLASIFICACION)
    cartas = cartas_juego()
    tabla, err = clasificar(clasif, cartas, eventos_juego(), eg.leer(eg.CLASIFICACION)["eventos"])
    for x in err:
        print("ERROR:", x)
    if err:
        return 1
    clasif["cartas"] = tabla
    CLASIFICACION.write_text(json.dumps(clasif, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"Escrita la sección «cartas» ({len(tabla)} cartas)")
    return verificar()


def volcar(todas: bool) -> int:
    clasif = leer(CLASIFICACION) if CLASIFICACION.exists() else {"cotas": []}
    for c in cartas_juego():
        if es_real(c) and not todas:
            continue
        cs = cotas(c, clasif.get("cotas", []))
        sug = max((a for a, _ in cs), default=None)
        ley = (c.get("requisitos") or {}).get("ley")
        print(f"{c['id']} | {c['categoria']} | {ley or '-'} | {textos(c)} | cota: {sug} {[r for _, r in cs]}")
    return 0


def resumen() -> int:
    clasif = leer(CLASIFICACION)
    d = desde_por_id(clasif)
    cartas = cartas_juego()
    total = len(cartas)
    print(f"{total} cartas; atemporales: {total - len(d)}")
    for a in REFERENCIAS:
        q = set(quitadas(d, a))
        cats: dict = {}
        for c in cartas:
            if c["id"] not in q:
                cats[c["categoria"]] = cats.get(c["categoria"], 0) + 1
        print(f"gobierno de {a}: se quitan {len(q)}, quedan {total - len(q)} {dict(sorted(cats.items()))}")
    return 0


if __name__ == "__main__":
    if "--volcar" in sys.argv:
        sys.exit(volcar("--todas" in sys.argv))
    if "--generar" in sys.argv:
        sys.exit(generar())
    if "--resumen" in sys.argv:
        sys.exit(resumen())
    sys.exit(verificar())
