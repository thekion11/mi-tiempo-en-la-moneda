#!/usr/bin/env python3
"""Valida los escenarios de data/escenarios/ (editor de escenarios, docs/ESCENARIOS.md, §FD).

Mismas reglas que sim/escenario.gd (formato, campos conocidos, ids existentes, sigla y color, ideología entre -1 y 1, sumas de escaños,
cantidad de partidos, siglas y nombres únicos, ministros y partidos que existen, fuerza por región), para los escenarios que trae el juego y los que el autor
elija para la galería. La prueba de Godot tests/test_escenario.gd revisa lo mismo con el código del juego.
Uso: python3 tools/validar_escenarios.py [archivo.json ...]   (sin argumentos: todos los de data/escenarios/)
"""
import json
import math
from datetime import date
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from validar_escenarios_modos import autoprueba as autoprueba_modos, dias_etapa, errores as errores_modos  # noqa: E402  (jugador, rival e historia_siguiente)
import validar_escenarios_catalogo as catalogo, validar_escenarios_cartas as cartas_esc  # noqa: E402  (quitar_eventos y mover_eventos; quitar_cartas y conservar_cartas)
import validar_escenarios_congreso as congreso  # noqa: E402  (congreso y sin_congreso: Congreso de la época)
import validar_escenarios_economia as economia_esc, validar_escenarios_legitimidad as legitimidad_esc, validar_escenarios_cascara as cascara_esc  # noqa: E402  (economia, legitimidad y cáscara)

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
RAIZ = {"formato", "version", "id", "titulo", "autor", "descripcion", "ficcion", "partidos", "ministros", "fuerza_regional", "inicio", "bancada_propia", "gabinete_sugerido",
        "eventos", "quitar_eventos_reales", "quitar_eventos", "mover_eventos", "calendario", "jugador", "rival", "historia_siguiente", "quitar_cartas",
        "conservar_cartas", "congreso", "sin_congreso", "economia", "cartas", "legitimidad", "cascara", "finales"}  # jugador, rival e historia: _modos.py; quitar_cartas, conservar_cartas y cartas: _cartas.py
NO_ESCENARIOS = {"reglas.json", "logros.json"}  # archivos de data/escenarios/ que no son escenarios (Escenario.NO_ESCENARIOS)
INICIOS = {"campana", "gobierno"}
CAMPOS = {"nombre", "sigla", "alias_bloque", "color", "ideologia", "region_fuerte", "lider_nombre", "escanos_senado", "escanos_camara"}
TEXTOS = {"nombre", "alias_bloque", "lider_nombre"}
SIN_MILITANCIA = "independiente"
# Eventos propios del escenario (sim/escenario_eventos.gd › EscenarioEventos): mismas claves, prefijo, patrones y etapas.
PREFIJO_EVENTO = "esc_"
CLAVES_EVENTO = {"id", "tipo", "dia_objetivo", "hora_etiqueta", "titulo", "descripcion", "etapa", "familia", "fuente", "votacion",
                 "efectos_base", "opciones", "historia", "meta", "memoria"}
PATRON_HORA = r"[0-2][0-9]:[0-5][0-9]"
PATRON_FECHA = r"[0-9]{4}(-[0-9]{2}(-[0-9]{2})?)?(/[0-9]{4})?"
ANIO_MIN_CALENDARIO = 1001  # EscenarioCalendario.ANIO_MIN


def indicadores_juego() -> set:
    """Indicadores del juego: las claves de EstadoSimulacion.IND_DEFECTO (se leen del código, no se copian)."""
    src = (ROOT / "sim" / "estado_simulacion.gd").read_text(encoding="utf-8")
    cuerpo = re.search(r"IND_DEFECTO := \{(.*?)\n\}", src, re.S).group(1)
    return set(re.findall(r'"([a-z_]+)"\s*:', cuerpo))


def etapas_juego() -> set:
    """Etapas con turnos: MotorTurno.ETAPAS_JUEGO (sim/motor_turno.gd)."""
    src = (ROOT / "sim" / "motor_turno.gd").read_text(encoding="utf-8")
    return set(re.findall(r'"([a-z]+)"', re.search(r"ETAPAS_JUEGO := \[(.*?)\]", src).group(1)))


def catalogo_juego() -> dict:
    """Ids y familias de los eventos del juego y categorías de las cartas (lo que Datos.cargar_todo junta)."""
    eventos = json.loads((DATA / "eventos.json").read_text(encoding="utf-8")) + json.loads((DATA / "juego_eventos_reales.json").read_text(encoding="utf-8"))
    cartas = []
    for n in ("cartas.json", "cartas_reales.json", "cartas_curadas.json"):
        cartas += json.loads((DATA / n).read_text(encoding="utf-8"))
    familias = {e.get("familia", "") for e in eventos} | {c.get("categoria", "") for c in cartas}
    return {"ids": {e["id"] for e in eventos}, "familias": familias - {""}, "indicadores": indicadores_juego(), "etapas": etapas_juego(),
            "tipos": {e["id"]: (e.get("tipo"), e.get("etapa", "gobierno")) for e in eventos}, "cartas": cartas}


def _efectos(efs, quien: str, reglas: dict, leyes: dict, juego: dict, err: list) -> None:
    if not isinstance(efs, list):
        err.append(f"{quien}: los efectos van en una lista")
        return
    if len(efs) > reglas["max_efectos_evento"]:
        err.append(f"{quien}: más de {reglas['max_efectos_evento']} efectos en una lista")
    lim = leyes["limites_indicadores"]
    tope = min(lim["max"] - lim["min"], reglas["max_delta_evento"])
    for ef in efs:
        if not isinstance(ef, dict) or set(ef) != {"ind", "delta"} or not isinstance(ef.get("ind"), str) or ef["ind"] not in juego["indicadores"] \
                or not _num(ef.get("delta")) or not math.isfinite(ef["delta"]) or abs(ef["delta"]) > tope:
            err.append(f"{quien}: cada efecto va como {{ind, delta}} con un indicador del juego y un delta de -{tope:g} a {tope:g}")
            return


def _eventos(e: dict, reglas: dict, leyes: dict, juego: dict, err: list) -> None:
    """Campos de EscenarioEventos: «eventos» y «quitar_eventos_reales» (seguridad y política juntas, como Escenario.errores(esc, datos))."""
    if "quitar_eventos_reales" in e and not isinstance(e["quitar_eventos_reales"], bool):
        err.append("«quitar_eventos_reales» debe ser verdadero o falso")
    if "eventos" not in e:
        return
    lista = e["eventos"]
    if not isinstance(lista, list):
        err.append("«eventos» debe ser una lista")
        return
    if len(lista) > reglas["max_eventos"]:
        err.append(f"el escenario trae {len(lista)} eventos y el máximo es {reglas['max_eventos']}")
    vistos: set = set()
    for n, ev in enumerate(lista, 1):
        quien = f"evento {n}"
        if not isinstance(ev, dict):
            err.append(f"{quien}: debe ser un objeto")
            continue
        err += [f"{quien}: campo desconocido «{k}»" for k in ev if k not in CLAVES_EVENTO]
        eid = ev.get("id")
        if not isinstance(eid, str) or len(eid) <= len(PREFIJO_EVENTO) or not eid.startswith(PREFIJO_EVENTO) or eid in vistos or eid in juego["ids"] \
                or not re.fullmatch(reglas["patron_id_evento"].strip("^$"), eid):
            err.append(f"{quien}: id no válido o repetido «{eid}»")
        else:
            quien = f"evento «{eid}»"
        vistos.add(eid if isinstance(eid, str) else "")
        if ev.get("tipo") != "programado":
            err.append(f"{quien}: el tipo debe ser «programado»")
        if not isinstance(ev.get("etapa"), str) or ev["etapa"] not in juego["etapas"]:
            err.append(f"{quien}: etapa desconocida")
        dur = dias_etapa(leyes, ev.get("etapa"))
        if not _entero(ev.get("dia_objetivo")) or not 1 <= ev["dia_objetivo"] <= dur:
            err.append(f"{quien}: «dia_objetivo» va de 1 a {dur}")
        if "memoria" in ev and not isinstance(ev["memoria"], bool):
            err.append(f"{quien}: «memoria» debe ser verdadero o falso")
        elif ev.get("memoria") is True and ("opciones" in ev or (isinstance(ev.get("efectos_base"), list) and ev["efectos_base"])):
            err.append(f"{quien}: un aviso de memoria no lleva opciones ni efectos")
        if "opciones" in ev and isinstance(ev.get("efectos_base"), list) and ev["efectos_base"]:
            err.append(f"{quien}: lleva «efectos_base» u «opciones», no los dos")
        if "hora_etiqueta" in ev and not (isinstance(ev["hora_etiqueta"], str) and re.fullmatch(PATRON_HORA, ev["hora_etiqueta"])):
            err.append(f"{quien}: la hora va como HH:MM")
        if ev.get("votacion") is not None:
            err.append(f"{quien}: un evento de escenario no lleva votación")
        m = ev.get("meta")
        if "meta" in ev and not (isinstance(m, dict) and list(m) == ["fecha_real"] and isinstance(m["fecha_real"], str) and re.fullmatch(PATRON_FECHA, m["fecha_real"])):
            err.append(f"{quien}: «meta» solo lleva «fecha_real»")
        for campo, tope, oblig in (("titulo", "max_titulo_evento", True), ("descripcion", "max_texto_evento", True), ("historia", "max_texto_evento", False), ("fuente", "max_fuente_evento", False)):
            t = _texto(ev.get(campo), reglas[tope], reglas, oblig)
            if t:
                err.append(f"{quien}: «{campo}» {t}")
        if "familia" in ev and (not isinstance(ev["familia"], str) or ev["familia"] not in juego["familias"]):
            err.append(f"{quien}: familia desconocida")
        if "efectos_base" in ev:
            _efectos(ev["efectos_base"], quien, reglas, leyes, juego, err)
        if "opciones" in ev:
            ops = ev["opciones"]
            if not isinstance(ops, list) or not ops:
                err.append(f"{quien}: «opciones» debe ser una lista con al menos una opción")
                continue
            if len(ops) > reglas["max_opciones_evento"]:
                err.append(f"{quien}: más de {reglas['max_opciones_evento']} opciones")
            for op in ops:
                if not isinstance(op, dict) or any(k not in ("texto", "efectos") for k in op):
                    err.append(f"{quien}: cada opción lleva solo «texto» y «efectos»")
                    continue
                t = _texto(op.get("texto"), reglas["max_opcion_evento"], reglas)
                if t:
                    err.append(f"{quien}: el texto de una opción {t}")
                _efectos(op.get("efectos"), quien, reglas, leyes, juego, err)


def _num(v) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def _entero(v) -> bool:
    return _num(v) and float(v).is_integer()


# Espacios de Unicode por encima del código 32 (sim/escenario.gd › ESPACIOS, la misma lista): con los de código 32 o menor dejan un
# texto «en blanco». Son los de str.isspace; se fijan a mano para que GDScript y Python digan lo mismo.
ESPACIOS = "\u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000"


def _en_blanco(t: str) -> bool:
    """Escenario.en_blanco: vacío o solo caracteres de código 32 o menor y ESPACIOS."""
    return all(ord(c) <= 32 or c in ESPACIOS for c in t)


def _invisible(c: str, reglas: dict) -> bool:
    u = ord(c)
    return u < 32 or any(a <= u <= b for a, b in reglas.get("caracteres_invisibles", []))


def _texto(t, maximo: int, reglas: dict, obligatorio: bool = True) -> str:
    if t is None and not obligatorio:
        return ""
    if not isinstance(t, str):
        return "debe ser texto"
    if _en_blanco(t):
        return "no puede quedar vacío" if obligatorio else ""
    if len(t) > maximo:
        return f"tiene más de {maximo} caracteres"
    for p in reglas["prohibido_en_textos"]:
        if p in t.lower():
            return f"no puede llevar «{p}»"
    if any(_invisible(c, reglas) for c in t):
        return "tiene un carácter no permitido"
    return ""


def _campos(c: dict, quien: str, reglas: dict, regiones: set, hc: dict, extra: set, err: list) -> None:
    for k, v in c.items():
        if k not in CAMPOS and k not in extra:
            err.append(f"{quien}: campo desconocido «{k}»")
        elif k in TEXTOS:
            m = _texto(v, reglas["max_alias" if k == "lider_nombre" else "max_nombre"], reglas)
            if m:
                err.append(f"{quien}: «{k}» {m}")
        elif k == "sigla" and not (isinstance(v, str) and re.fullmatch(reglas["patron_sigla"].strip("^$"), v)):
            err.append(f"{quien}: sigla no válida")
        elif k == "color" and not (isinstance(v, str) and re.fullmatch(reglas["patron_color"].strip("^$"), v)):
            err.append(f"{quien}: color no válido")
        elif k == "region_fuerte" and (not isinstance(v, str) or v not in regiones):
            err.append(f"{quien}: región desconocida «{v}»")
        elif k == "ideologia":
            if not isinstance(v, dict) or any(e not in ("eco", "inst") or not _num(x) or abs(x) > 1 for e, x in v.items()):
                err.append(f"{quien}: ideología fuera de [-1, 1] o con ejes desconocidos")
        elif k in ("escanos_senado", "escanos_camara"):
            tope = hc["total_senadores" if k == "escanos_senado" else "total_diputados"]
            if not _entero(v) or not 0 <= v <= tope:
                err.append(f"{quien}: «{k}» va de 0 a {tope}")


def _inicio(e: dict, final: dict, ministros: list, hc: dict, err: list, coalicion_base: list = (), hc_hoy: dict = None) -> None:
    """Campos de la Fase 4 (sim/inicio_escenario.gd): inicio, bancada_propia y gabinete_sugerido."""
    if "inicio" in e and e["inicio"] not in INICIOS:
        err.append("«inicio» va como «campana» o «gobierno»")
    b = e.get("bancada_propia")
    if b is not None:
        if e.get("inicio") != "gobierno":
            err.append("«bancada_propia» solo sirve si el escenario empieza en el gobierno")
        err += [f"«bancada_propia»: campo desconocido «{k}»" for k in b if k not in ("senadores", "diputados")]
        for k, clave, total in (("senadores", "escanos_senado", hc["total_senadores"]), ("diputados", "escanos_camara", hc["total_diputados"])):
            v = b.get(k)
            if not _entero(v) or not 0 <= v <= total:
                err.append(f"«bancada_propia.{k}» va de 0 a {total}")
            elif v + congreso.suma_partidos(e, final, coalicion_base, clave, hc_hoy or hc, hc) > total:
                err.append(f"tu bancada ({v} {k}) y los partidos pasan de {total}")
    por_id = {m["id"]: m for m in ministros}
    for slot, mid in e.get("gabinete_sugerido", {}).items():
        if not isinstance(mid, str) or mid not in por_id or por_id[mid].get("ministerio", mid) != slot:
            err.append(f"gabinete sugerido: «{mid}» no es un candidato a «{slot}»")


def _calendario(e: dict, reglas: dict, leyes: dict, err: list) -> None:
    """Campo «calendario» (sim/escenario_calendario.gd › EscenarioCalendario): solo «inicio_mandato», una fecha AAAA-MM-DD que existe, desde
    anio_min_calendario y no después del inicio del mandato del juego (data/leyes.json › calendario)."""
    if "calendario" not in e:
        return
    c = e["calendario"]
    if not isinstance(c, dict):
        err.append("«calendario» debe ser un objeto")
        return
    err += [f"«calendario»: campo desconocido «{k}»" for k in c if k not in ("inicio_mandato", "fin_mandato")]
    f = c.get("inicio_mandato")
    hoy = leyes["calendario"]["fecha_inicio_mandato"]
    try:
        ok = isinstance(f, str) and re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}", f) and date.fromisoformat(f).isoformat() == f
    except ValueError:
        ok = False
    minimo = max(reglas["anio_min_calendario"], ANIO_MIN_CALENDARIO)
    if not ok or not minimo <= int(f[:4]) or f > hoy:
        err.append(f"«calendario.inicio_mandato» va como AAAA-MM-DD: una fecha que exista, desde el año {minimo} y no después del {hoy}")


def validar(e, reglas: dict, coalicion: list, ministros: list, regiones: set, hc: dict, leyes: dict = None, juego: dict = None) -> list:
    err: list = []
    if not isinstance(e, dict):
        return ["no es un objeto JSON"]
    if len(json.dumps(e, ensure_ascii=False)) > reglas["max_bytes"]:
        err.append("pesa demasiado")
    if e.get("formato") != reglas["formato"] or not _entero(e.get("version")) or e.get("version") != reglas["version"]:
        err.append("formato o versión desconocidos")
    err += [f"campo desconocido «{k}»" for k in e if k not in RAIZ]
    if not isinstance(e.get("id"), str) or not re.fullmatch(reglas["patron_id"].strip("^$"), e["id"]):
        err.append("id no válido")
    for campo, tope, oblig in (("titulo", "max_titulo", True), ("autor", "max_autor", False), ("descripcion", "max_descripcion", False)):
        m = _texto(e.get(campo), reglas[tope], reglas, oblig)
        if m:
            err.append(f"«{campo}» {m}")
    if "ficcion" in e and not isinstance(e["ficcion"], bool):
        err.append("«ficcion» debe ser verdadero o falso")
    if not isinstance(e.get("inicio", ""), str) or not isinstance(e.get("bancada_propia", {}), dict) or not isinstance(e.get("gabinete_sugerido", {}), dict):
        err.append("«inicio», «bancada_propia» o «gabinete_sugerido» con otra forma")
    congreso.errores(e, hc, err)
    hc_hoy, hc = hc, congreso.hemiciclo(e, hc)  # escaños y bancada contra el Congreso del escenario (el de hoy sin «congreso»)
    ps = e.get("partidos", {})
    if not isinstance(ps, dict) or not isinstance(ps.get("quitar", []), list) or not isinstance(ps.get("cambiar", {}), dict) or not isinstance(ps.get("agregar", []), list) or not isinstance(e.get("ministros", {}), dict):
        err.append("«partidos» o «ministros» con otra forma")
    elif any(k not in ("quitar", "cambiar", "agregar") for k in ps):
        err.append("«partidos» con una sección desconocida")
    if err:
        return err
    orig = {p["id"]: p for p in coalicion}
    quitar = ps.get("quitar", [])
    if any(not isinstance(q, str) for q in quitar):
        return ["«quitar» debe ser una lista de ids"]
    if len(set(quitar)) != len(quitar) or any(q not in orig for q in quitar):
        err.append("«quitar» con ids desconocidos o repetidos")
    final = {}
    for pid, p in orig.items():
        if pid in quitar:
            continue
        q = dict(p)
        cambio = ps.get("cambiar", {}).get(pid, {})
        if not isinstance(cambio, dict):
            err.append(f"partido «{pid}»: debe ser un objeto")
            continue
        _campos(cambio, f"partido «{pid}»", reglas, regiones, hc, set(), err)
        q.update({k: v for k, v in cambio.items() if k not in ("ideologia", "lider_nombre")})
        final[pid] = q
    err += [f"no se puede cambiar «{k}»" for k in ps.get("cambiar", {}) if k not in orig or k in quitar]
    for a in ps.get("agregar", []):
        if not isinstance(a, dict):
            err.append("cada partido agregado debe ser un objeto")
            continue
        pid = a.get("id", "")
        if not isinstance(pid, str) or not re.fullmatch(reglas["patron_id"].strip("^$"), pid) or pid in orig or pid in final or pid == SIN_MILITANCIA:
            err.append(f"partido agregado con id no válido «{pid}»")
        if not isinstance(a.get("basado_en"), str) or a.get("basado_en") not in orig:
            err.append(f"«{pid}» debe basarse en un partido existente")
        if not isinstance(a.get("nombre"), str) or not isinstance(a.get("sigla"), str):
            err.append(f"«{pid}» necesita nombre y sigla")
        _campos(a, f"partido «{pid}»", reglas, regiones, hc, {"id", "basado_en"}, err)
        base = orig.get(a.get("basado_en")) if isinstance(a.get("basado_en"), str) else None
        q = dict(base or {}, escanos_senado=0, escanos_camara=0)
        q.update(a)
        final[str(pid)] = q
    if not reglas["min_partidos"] <= len(final) <= reglas["max_partidos"]:
        err.append(f"tiene {len(final)} partidos (de {reglas['min_partidos']} a {reglas['max_partidos']})")
    for clave, nombre in (("sigla", "sigla"), ("nombre", "nombre")):
        vistos = [str(p.get(clave, "")).lower() for p in final.values()]
        err += [f"{nombre} repetida: «{v}»" for v in sorted({v for v in vistos if vistos.count(v) > 1})]
    fz = e.get("fuerza_regional")
    if fz is not None:
        if not isinstance(fz, dict):
            err.append("«fuerza_regional» debe ser un objeto")
        else:
            for reg, fila in fz.items():
                if reg not in regiones or not isinstance(fila, dict):
                    err.append(f"«fuerza_regional»: región desconocida «{reg}»")
                    continue
                for pid, v in fila.items():
                    if pid not in final:
                        err.append(f"«fuerza_regional» en «{reg}»: «{pid}» no está en el escenario")
                    elif not _num(v) or not 0 <= v <= 100:
                        err.append(f"«fuerza_regional» en «{reg}»: la fuerza de «{pid}» va de 0 a 100")
                if sum(v for v in fila.values() if _num(v)) <= 0:
                    err.append(f"«fuerza_regional» en «{reg}»: algún partido debe tener fuerza")
    for clave, total in (("escanos_senado", hc["total_senadores"]), ("escanos_camara", hc["total_diputados"])):
        if fz:  # con fuerza por región los escaños se recalculan y suman lo mismo que los partidos del juego
            break
        suma = sum(int(p.get(clave, 0)) for p in final.values())
        if suma > total:
            err.append(f"«{clave}» suma {suma} y el máximo es {total}")
    _inicio(e, final, ministros, hc, err, coalicion, hc_hoy)
    errores_modos(e, final, reglas, _texto, err)
    ids_min = {m["id"] for m in ministros}
    for mid, c in e.get("ministros", {}).items():
        if mid not in ids_min or not isinstance(c, dict):
            err.append(f"ministro desconocido «{mid}»")
            continue
        err += [f"ministro «{mid}»: campo desconocido «{k}»" for k in c if k not in ("alias", "partido")]
        if "partido" in c and (not isinstance(c["partido"], str) or (c["partido"] not in final and c["partido"] != SIN_MILITANCIA)):
            err.append(f"ministro «{mid}»: partido «{c['partido']}» no está en el escenario")
        if "alias" in c and _texto(c["alias"], reglas["max_alias"], reglas):
            err.append(f"ministro «{mid}»: alias no válido")
    if leyes is not None and juego is not None:
        _eventos(e, reglas, leyes := cascara_esc.leyes_con(e, leyes), juego, err)  # días contra el mandato del escenario (calendario.fin_mandato)
        catalogo.quitar(e, juego, err)
        catalogo.mover(e, leyes, juego, err)
        cartas_esc.quitar(e, leyes, juego, err, reglas, _texto)
        _calendario(e, reglas, leyes, err)
        economia_esc.errores(e, reglas, leyes, _texto, err), legitimidad_esc.errores(e, reglas, leyes, _texto, err)
        cascara_esc.errores(e, reglas, leyes, ministros, regiones, _texto, err)
    return err


def autoprueba(reglas: dict, coalicion: list, ministros: list, regiones: set, leyes: dict, juego: dict) -> list:
    """Pruebas negativas de los eventos de escenario (como tests/test_epocas_eventos.gd): cada caso debe dar al menos un error."""
    base = json.loads((DATA / "escenarios" / "chile_2025.json").read_text(encoding="utf-8"))
    ev = {"id": "esc_x", "tipo": "programado", "etapa": "gobierno", "dia_objetivo": 10, "titulo": "Hecho", "descripcion": "Algo pasa.",
          "opciones": [{"texto": "Sí", "efectos": [{"ind": "capital", "delta": 2}]}], "historia": "Pasó.", "meta": {"fecha_real": "1990-01-01"}}
    opc = lambda efs: {"opciones": [{"texto": "a", "efectos": efs}]}  # noqa: E731
    sin_ops = {k: v for k, v in ev.items() if k != "opciones"}
    casos = [{}, {"id": "evt_x"}, {"id": "esc_"}, {"tipo": "aleatorio_semilla"}, {"etapa": "colonia"}, {"dia_objetivo": 0}, {"dia_objetivo": 99999},
             {"dia_objetivo": 2.5}, {"titulo": 3}, {"titulo": "<b>x</b>"}, {"historia": "x" * 400}, {"opciones": []}, opc([{"ind": "suerte", "delta": 1}]),
             opc([{"ind": "capital", "delta": 9}]), opc([{"ind": "capital", "delta": 1, "region": "maule"}]), {"votacion": {"tipo_ley": "simple"}},
             {"plazo": {"semanas": 2}}, {"meta": {"fecha_real": "ayer"}}, {"hora_etiqueta": "25h"}, {"familia": "magia"},
             # tipos que antes rompían el validador (TypeError: unhashable) y un delta NaN que antes pasaba
             {"etapa": ["gobierno"]}, {"familia": ["politica"]}, opc([{"ind": ["capital"], "delta": 1}]), opc([{"ind": "capital", "delta": float("nan")}]),
             opc([{"ind": "capital", "delta": float("inf")}]),
             # efectos base con opciones (no se aplicarían), aviso de memoria con opciones o efectos, «memoria» que no es booleano
             {"efectos_base": [{"ind": "capital", "delta": 1}]}, {"memoria": True}, {"memoria": "si"},
             # día fuera de su etapa: la campaña (con segunda vuelta) y la previa son más cortas que el mandato
             {"etapa": "campana", "dia_objetivo": dias_etapa(leyes, "campana") + 1}, {"etapa": "previa", "dia_objetivo": dias_etapa(leyes, "previa") + 1}]
    buenos = [dict(sin_ops, memoria=True, efectos_base=[]), dict(ev, efectos_base=[]), dict(ev, etapa="campana", dia_objetivo=dias_etapa(leyes, "campana"))]
    fallos = []
    for i, c in enumerate(casos):
        e = json.loads(json.dumps(base))
        e["eventos"] = [dict(ev, **c)]
        err = validar(e, reglas, coalicion, ministros, regiones, leyes["hemiciclo"], leyes, juego)
        if (i == 0) == bool(err):  # el primero es el evento bien formado: no debe dar errores
            fallos.append(f"autoprueba de eventos: {c} {'no se rechaza' if i else 'se rechaza: ' + str(err)}")
    # calendario (épocas, bloque 3): malos y buenos (quitar_eventos y mover_eventos: validar_escenarios_catalogo.autoprueba)
    un_id = sorted(juego["ids"])[0]
    malos_raiz = [{"calendario": "1990-03-11"}, {"calendario": {}},
                  {"calendario": {"inicio_mandato": "1990-02-30"}},
                  {"calendario": {"inicio_mandato": "1990-3-11"}}, {"calendario": {"inicio_mandato": "1500-03-11"}},
                  {"calendario": {"inicio_mandato": "2030-03-11"}}, {"calendario": {"inicio_mandato": "1990-03-11", "fin": "1994-03-11"}},
                  {"calendario": {"inicio_mandato": 1990}}, {"calendario": {"inicio_mandato": "1000-03-11"}}]
    for c in malos_raiz:
        e = dict(json.loads(json.dumps(base)), **c)
        if not validar(e, reglas, coalicion, ministros, regiones, leyes["hemiciclo"], leyes, juego):
            fallos.append(f"autoprueba de épocas: {str(c)[:80]} no se rechaza")
    for c in ({"quitar_eventos": [un_id]}, {"calendario": {"inicio_mandato": "1541-06-11"}}, {"calendario": {"inicio_mandato": leyes["calendario"]["fecha_inicio_mandato"]}}):
        e = dict(json.loads(json.dumps(base)), **c)
        err = validar(e, reglas, coalicion, ministros, regiones, leyes["hemiciclo"], leyes, juego)
        if err:
            fallos.append(f"autoprueba de épocas: {c} se rechaza: {err}")
    for b in buenos:  # aviso de memoria sin opciones, efectos base vacíos con opciones y el último día de la campaña: pasan
        e = json.loads(json.dumps(base))
        e["eventos"] = [b]
        err = validar(e, reglas, coalicion, ministros, regiones, leyes["hemiciclo"], leyes, juego)
        if err:
            fallos.append(f"autoprueba de eventos: {b} se rechaza: {err}")
    return fallos


def main() -> int:
    reglas = json.loads((DATA / "escenarios" / "reglas.json").read_text(encoding="utf-8"))
    coalicion = json.loads((DATA / "coalicion.json").read_text(encoding="utf-8"))
    ministros = json.loads((DATA / "ministros.json").read_text(encoding="utf-8"))
    regiones = {r["id"] for r in json.loads((DATA / "regiones.json").read_text(encoding="utf-8"))}
    leyes = json.loads((DATA / "leyes.json").read_text(encoding="utf-8"))
    hc = leyes["hemiciclo"]
    juego = catalogo_juego()
    archivos = [Path(a) for a in sys.argv[1:]] or sorted(p for p in (DATA / "escenarios").glob("*.json") if p.name not in NO_ESCENARIOS)
    fallos = 0
    for f in archivos:
        e = json.loads(f.read_text(encoding="utf-8"))
        err = validar(e, reglas, coalicion, ministros, regiones, hc, leyes, juego)
        if not sys.argv[1:] and isinstance(e, dict) and e.get("id") != f.stem:
            err.append("el id no coincide con el nombre del archivo")
        for x in err:
            print(f"ERROR {f.name}: {x}")
        fallos += len(err)
    base = json.loads((DATA / "escenarios" / "chile_2025.json").read_text(encoding="utf-8"))
    args = (reglas, coalicion, ministros, regiones, hc, leyes, juego)
    for x in autoprueba(reglas, coalicion, ministros, regiones, leyes, juego) + autoprueba_modos(validar, base, args) + catalogo.autoprueba(validar, base, args) \
            + cartas_esc.autoprueba(validar, base, args) + congreso.autoprueba(validar, base, args) + economia_esc.autoprueba(validar, base, args) + legitimidad_esc.autoprueba(validar, base, args) + cascara_esc.autoprueba(validar, base, args):
        print("ERROR", x)
        fallos += 1
    if not fallos:
        print(f"OK: {len(archivos)} escenarios válidos (y las pruebas negativas de los eventos y de los modos)")
    return 1 if fallos else 0


if __name__ == "__main__":
    sys.exit(main())
