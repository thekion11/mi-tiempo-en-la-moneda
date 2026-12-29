#!/usr/bin/env python3
"""Cartas propias de un escenario (sim/escenario_cartas_propias.gd › EscenarioCartasPropias; docs/ESCENARIOS.md › «Cartas propias» y
docs/EPOCAS.md › «Cartas y eventos de la época»): campo «cartas», una lista de cartas en un subconjunto estricto del formato de las cartas
del juego. Mismas reglas que GDScript: seguridad con los datos del juego (ids con «esc_c_» que no chocan, categoría y costo del juego, ley
de leyes.tipos_ley, efectos con un indicador de las cartas del juego y no más fuertes que la carta más fuerte del catálogo del mismo costo,
indicador y alcance, `alcance` y `campana` solo en la aprobación, la campaña acotada por costo y alcance, semanas del diferido y
probabilidad del riesgo dentro de las del catálogo) y política de reglas.json
(max_cartas, largos, max_efectos_carta, patron_id_carta). Las cartas propias de uso libre cuentan para el piso del mazo: `pozos` las da a
validar_escenarios_cartas.quitar, que llama a `errores` (así tools/validar_escenarios.py no crece). `juego` es catalogo_juego().
"""
import json
import math
import re

from validar_escenarios_cascara import dias_mandato

CAMPO = "cartas"
PREFIJO = "esc_c_"
CLAVES = {"id", "categoria", "costo_pa", "titulo", "sabor", "efectos", "requisitos", "diferido", "riesgo", "dato_real", "fuente", "vigencia"}
CLAVES_EFECTO = {"ind", "delta", "alcance", "campana"}
ALCANCES = ("nacional", "regional")
_COTAS: dict = {}


def _num(v) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v)


def _entero(v) -> bool:
    return _num(v) and float(v) == int(v)


def clave(costo: int, ind: str, alcance: str) -> str:
    """= EscenarioCartasPropias.clave: costo, indicador («» para la campaña) y alcance («» si el efecto no lo trae)."""
    return f"{costo}|{ind}|{alcance}"


def cotas(juego: dict) -> dict:
    """= EscenarioCartasPropias.cotas: ids, categorías, mayor |delta| por costo, indicador y alcance (efectos, riesgo y diferido), mayor
    valor en campaña por costo y alcance (sin alcance, el mayor |delta| de la aprobación sin alcance de ese costo), semanas del diferido
    más largo y probabilidad del riesgo más alta del catálogo del juego."""
    cartas = juego["cartas"]
    if _COTAS.get("n") == len(cartas) and _COTAS.get("lista") is cartas:
        return _COTAS["c"]
    c = {"ids": set(), "categorias": set(), "delta": {}, "campana": {}, "semanas": 0, "prob": 0.0}
    costos = set()
    for carta in cartas:
        c["ids"].add(carta["id"])
        c["categorias"].add(carta["categoria"])
        costo = int(carta["costo_pa"])
        costos.add(costo)
        listas = [carta["efectos"]] + [carta[s]["efectos"] for s in ("riesgo", "diferido") if isinstance(carta.get(s), dict)]
        if isinstance(carta.get("diferido"), dict):
            c["semanas"] = max(c["semanas"], int(carta["diferido"]["semanas"]))
        if isinstance(carta.get("riesgo"), dict):
            c["prob"] = max(c["prob"], float(carta["riesgo"]["prob"]))
        for efs in listas:
            for ef in efs:
                alc = ef.get("alcance", "")
                k = clave(costo, ef["ind"], alc)
                c["delta"][k] = max(c["delta"].get(k, 0.0), abs(float(ef["delta"])))
                if "campana" in ef:
                    kc = clave(costo, "", alc)
                    c["campana"][kc] = max(c["campana"].get(kc, 0.0), abs(float(ef["campana"])))
    for costo in costos:
        c["campana"].setdefault(clave(costo, "", ""), c["delta"].get(clave(costo, "aprobacion", ""), 0.0))
    _COTAS.update(n=len(cartas), lista=cartas, c=c)
    return c


def _efectos(efs: list, quien: str, reglas: dict, cc: dict, costo: int, err: list) -> None:
    if len(efs) > reglas["max_efectos_carta"]:
        err.append(f"carta «{quien}»: más de {reglas['max_efectos_carta']} efectos en una lista")
    for ef in efs:
        ok = isinstance(ef, dict) and isinstance(ef.get("ind"), str) and _num(ef.get("delta")) and set(ef) <= CLAVES_EFECTO \
            and ("alcance" not in ef or isinstance(ef["alcance"], str))
        alc = ef.get("alcance", "") if ok else ""
        if ok:
            k = clave(costo, ef["ind"], alc)
            ok = k in cc["delta"] and abs(float(ef["delta"])) <= cc["delta"][k]
        if ok and ("alcance" in ef or "campana" in ef):
            cp = ef.get("campana", 0.0)
            ok = ef["ind"] == "aprobacion" and ("alcance" not in ef or alc in ALCANCES) and _num(cp) and abs(float(cp)) <= cc["campana"].get(clave(costo, "", alc), 0.0)
        if not ok:
            err.append(f"carta «{quien}»: cada efecto va como {{ind, delta}} con un indicador de las cartas del juego y un delta no mayor que el de la "
                       "carta más fuerte (alcance y campana solo en la aprobación)")
            return


def _carta(c, quien: str, reglas: dict, leyes: dict, cc: dict, vistos: set, texto, err: list) -> None:
    if not isinstance(c, dict):
        err.append(f"carta «{quien}»: debe ser un objeto")
        return
    err += [f"carta «{quien}»: campo desconocido «{k}»" for k in c if k not in CLAVES]
    cid = c.get("id") if isinstance(c.get("id"), str) else ""
    if len(cid) <= len(PREFIJO) or not cid.startswith(PREFIJO) or cid in vistos or cid in cc["ids"] or not re.fullmatch(reglas["patron_id_carta"].strip("^$"), cid):
        err.append(f"carta «{quien}»: el id debe empezar con «{PREFIJO}», en minúsculas, sin repetirse ni chocar con una carta del juego")
    else:
        quien = cid
    vistos.add(cid)
    if not isinstance(c.get("categoria"), str) or c["categoria"] not in cc["categorias"]:
        err.append(f"carta «{quien}»: categoría desconocida")
    mano = leyes["mano"]
    if not _entero(c.get("costo_pa")) or not mano["costo_min"] <= int(c["costo_pa"]) <= mano["costo_max"]:
        err.append(f"carta «{quien}»: «costo_pa» va de {mano['costo_min']} a {mano['costo_max']}")
    for campo, tope, oblig in (("titulo", "max_titulo_carta", True), ("sabor", "max_texto_carta", False), ("dato_real", "max_texto_carta", False),
                               ("fuente", "max_fuente_evento", False)):
        m = texto(c.get(campo), reglas[tope], reglas, oblig)
        if m:
            err.append(f"carta «{quien}»: «{campo}» {m}")
    costo = int(c["costo_pa"]) if _entero(c.get("costo_pa")) else -1  # costo inválido: ninguna cota (ya hay un error)
    if not isinstance(c.get("efectos"), list) or not c["efectos"]:
        err.append(f"carta «{quien}»: «efectos» debe ser una lista con al menos un efecto")
    else:
        _efectos(c["efectos"], quien, reglas, cc, costo, err)
    if "requisitos" in c:
        q = c["requisitos"]
        tipos = {t["id"] for t in leyes["tipos_ley"]}
        if not isinstance(q, dict) or set(q) != {"ley", "quorum"} or q["quorum"] != q["ley"] or (q["ley"] is not None and (not isinstance(q["ley"], str) or q["ley"] not in tipos)):
            err.append(f"carta «{quien}»: «requisitos» va como {{ley, quorum}} con el mismo tipo de ley del juego (o null)")
    if "diferido" in c:
        d = c["diferido"]
        if not isinstance(d, dict) or not set(d) <= {"semanas", "texto", "efectos"} or not _entero(d.get("semanas")) or not 1 <= int(d["semanas"]) <= cc["semanas"] \
                or not isinstance(d.get("efectos"), list) or not d["efectos"]:
            err.append(f"carta «{quien}»: «diferido» va como {{semanas, texto, efectos}}, de 1 a {cc['semanas']} semanas")
        else:
            m = texto(d.get("texto"), reglas["max_texto_carta"], reglas, False)
            if m:
                err.append(f"carta «{quien}»: «diferido.texto» {m}")
            _efectos(d["efectos"], quien, reglas, cc, costo, err)
    v = c.get("vigencia")
    if "vigencia" in c and not (isinstance(v, list) and len(v) == 2 and all(_entero(x) for x in v) and 1 <= int(v[0]) <= int(v[1])):
        err.append(f"carta «{quien}»: «vigencia» va como [primer día, último día] del mandato, enteros desde 1 y en orden")
    if "riesgo" in c:
        r = c["riesgo"]
        if not isinstance(r, dict) or set(r) != {"prob", "efectos"} or not _num(r["prob"]) or not 0 < float(r["prob"]) <= cc["prob"] \
                or not isinstance(r["efectos"], list) or not r["efectos"]:
            err.append(f"carta «{quien}»: «riesgo» va como {{prob, efectos}}, con una probabilidad mayor que 0 y hasta {cc['prob']}")
        else:
            _efectos(r["efectos"], quien, reglas, cc, costo, err)


def errores(e: dict, reglas: dict, leyes: dict, juego: dict, texto, err: list) -> bool:
    """Errores de «cartas»; True si no hay (y sus pozos pueden contar para el piso)."""
    if CAMPO not in e:
        return True
    n0 = len(err)
    lista = e[CAMPO]
    if not isinstance(lista, list):
        err.append("«cartas» debe ser una lista de cartas")
        return False
    if len(lista) > reglas["max_cartas"]:
        err.append(f"el escenario trae {len(lista)} cartas propias y el máximo es {reglas['max_cartas']}")
    cc = cotas(juego)
    vistos: set = set()
    for i, c in enumerate(lista):
        _carta(c, str(i + 1), reglas, leyes, cc, vistos, texto, err)
    return len(err) == n0


def _cubre(vg: list, a: int, leyes: dict, dur: int) -> bool:
    """= EscenarioCartasPropias._cubre: ¿la vigencia toca todas las semanas del año `a` del mandato? (división entera de GDScript)."""
    dpt = max(1, int(leyes["hemiciclo"]["dias_por_turno"]))
    anios = max(1, int(leyes["gabinete"]["anios_mandato"]))
    y = max(1, dur // anios)
    return all(not (min(max(1 + (t - 1) * dpt // y, 1), anios) == a and (t * dpt < int(vg[0]) or (t - 1) * dpt + 1 > int(vg[1])))
               for t in range(1, dur // dpt + 1))


def pozos(e: dict, leyes: dict, pozos_de) -> list:
    """= EscenarioCartasPropias.pozos: los pozos del piso de cada carta propia (con `requisitos` por omisión, como el formato completo); con
    «vigencia», solo los años del mandato (con el calendario del escenario) que cubre enteros, y nunca la oposición."""
    dur = dias_mandato(e, leyes)
    out = []
    for c in e.get(CAMPO, []):
        p = pozos_de(dict({"requisitos": {"ley": None, "quorum": None}}, **c), leyes)
        if isinstance(c.get("vigencia"), list):
            p = [a for a in p if a > 0 and _cubre(c["vigencia"], a, leyes, dur)]
        if p:
            out.append(p)
    return out


def carta_ejemplo() -> dict:
    """Una carta propia bien formada, de uso libre y de una categoría de cualquier gabinete (cuenta para el piso)."""
    return {"id": "esc_c_cabildo", "categoria": "politica", "costo_pa": 1, "titulo": "Cabildo abierto", "sabor": "Los vecinos deliberan.",
            "efectos": [{"ind": "capital", "delta": 1}, {"ind": "aprobacion", "delta": 1, "alcance": "nacional", "campana": 1}],
            "dato_real": "El cabildo abierto reunía a los vecinos principales.", "fuente": "Memoria Chilena: El cabildo colonial"}


def autoprueba(validar, base: dict, args: tuple) -> list:
    """Casos malos y buenos de «cartas» (como tests/test_epocas_cartas_propias.gd): cada caso malo debe dar al menos un error."""
    leyes, juego = args[5], args[6]
    cc = cotas(juego)
    bien = carta_ejemplo()
    un_id = juego["cartas"][0]["id"]
    mas = max(cc["campana"].values()) + 1
    cota = lambda costo, ind, alc="": cc["delta"][clave(costo, ind, alc)]  # noqa: E731
    malos_carta = [{"id": "carta_sin_prefijo"}, {"id": "esc_c_"}, {"id": un_id}, {"id": "esc_c_Mayus"}, {"categoria": "magia"}, {"categoria": 3},
                   {"costo_pa": 0}, {"costo_pa": leyes["mano"]["costo_max"] + 1}, {"costo_pa": 1.5}, {"titulo": ""}, {"titulo": "x" * 61},
                   {"titulo": "<b>x</b>"}, {"sabor": 3}, {"fuente": "ver http://x"}, {"efectos": []}, {"efectos": "x"},
                   {"efectos": [{"ind": "suerte", "delta": 1}]}, {"efectos": [{"ind": "capital", "delta": cota(1, "capital") + 0.5}]},
                   {"efectos": [{"ind": "capital", "delta": float("nan")}]}, {"efectos": [{"ind": "capital", "delta": 1, "alcance": "nacional"}]},
                   {"efectos": [{"ind": "aprobacion", "delta": 1, "alcance": "comunal"}]}, {"efectos": [{"ind": "aprobacion", "delta": 1, "campana": mas}]},
                   {"efectos": [{"ind": "capital", "delta": 1, "region": "maule"}]}, {"efectos": [{"ind": "capital", "delta": 1}] * 7},
                   {"requisitos": {"ley": "ley_magica", "quorum": "ley_magica"}}, {"requisitos": {"ley": "ley_simple", "quorum": None}},
                   {"requisitos": {"ley": None}}, {"diferido": {"semanas": 0, "efectos": [{"ind": "capital", "delta": 1}]}},
                   {"diferido": {"semanas": cc["semanas"] + 1, "efectos": [{"ind": "capital", "delta": 1}]}}, {"diferido": {"semanas": 4, "efectos": []}},
                   {"riesgo": {"prob": 0, "efectos": [{"ind": "capital", "delta": -1}]}}, {"riesgo": {"prob": cc["prob"] + 0.1, "efectos": [{"ind": "capital", "delta": -1}]}},
                   {"riesgo": {"prob": 0.3}}, {"obra": {"x": 1}}, {"vigencia": [0, 5]}, {"vigencia": [9, 3]}, {"vigencia": [1]},
                   {"vigencia": "1-5"}, {"vigencia": [1.5, 4]}, {"disponibilidad": {"anio_desde": 1}}, {"abre_propuesta_comite": "prop_x"},
                   # revisión de PR #262: la cota es la del mismo costo y alcance (antes, la mayor del indicador en todo el catálogo)
                   {"efectos": [{"ind": "aprobacion", "delta": cota(3, "aprobacion", "regional"), "alcance": "nacional", "campana": 1}]},
                   {"efectos": [{"ind": "aprobacion", "delta": cota(1, "aprobacion", "nacional") + 0.5, "alcance": "nacional", "campana": 1}]},
                   {"efectos": [{"ind": "aprobacion", "delta": cota(1, "aprobacion", "regional") + 0.5, "alcance": "regional", "campana": 1}]},
                   {"costo_pa": 1, "diferido": {"semanas": 4, "efectos": [{"ind": "aprobacion", "delta": cota(1, "aprobacion", "nacional") + 0.5, "alcance": "nacional"}]}},
                   {"efectos": [{"ind": "aprobacion", "delta": 1, "alcance": "regional", "campana": cc["campana"][clave(1, "", "regional")] + 0.5}]},
                   {"efectos": [{"ind": "capital", "delta": cota(3, "capital")}]}]
    malos_raiz = [{"cartas": "x"}, {"cartas": [3]}, {"cartas": [bien, bien]}, {"cartas": [dict(bien, id=f"esc_c_{i}") for i in range(61)]}]
    buenos = [{"cartas": [bien]}, {"cartas": [dict(bien, vigencia=[8, 400])]}, {"cartas": [dict(bien, requisitos={"ley": "ley_simple", "quorum": "ley_simple"})]},
              {"cartas": [dict(bien, diferido={"semanas": 4, "texto": "Llega.", "efectos": [{"ind": "cohesion", "delta": 1}]},
                               riesgo={"prob": 0.3, "efectos": [{"ind": "capital", "delta": -1}]})]}]
    fallos = []
    for c in malos_carta:
        if not validar(dict(base, cartas=[dict(bien, **c)]), *args):
            fallos.append(f"autoprueba de cartas propias: {str(c)[:80]} no se rechaza")
    for c in malos_raiz:
        if not validar(dict(base, **c), *args):
            fallos.append(f"autoprueba de cartas propias: {str(c)[:80]} no se rechaza")
    for c in buenos:
        err = validar(dict(base, **c), *args)
        if err:
            fallos.append(f"autoprueba de cartas propias: {str(c)[:80]} se rechaza: {err[:2]}")
    return fallos


if __name__ == "__main__":
    print(json.dumps(carta_ejemplo(), ensure_ascii=False))
