"""Validación del catálogo del mundo (data/mundo.json) y de su configuración en data/leyes.json › mundo. Lo usa tools/validate_data.py."""
import json
from pathlib import Path


def validar(mundo: dict, ids_fuentes: set, leyes: dict, validar_schema) -> None:
    """Catálogo del mundo: 193 países con ISO único, Chile incluido, fuentes existentes; y la configuración de leyes.json apunta a países y grupos reales."""
    validar_schema("mundo.json", mundo)
    isos = [p["iso"] for p in mundo["paises"]]
    if len(set(isos)) != len(isos):
        raise ValueError("mundo.json: códigos ISO repetidos")
    if "CHL" not in isos:
        raise ValueError("mundo.json: falta Chile (CHL)")
    for f in mundo["fuentes"]:
        if f not in ids_fuentes:
            raise ValueError(f"mundo.json: la fuente {f} no está en fuentes.json")
    cfg = leyes["mundo"]
    grupos = {p["grupo_onu"] for p in mundo["paises"]}
    if set(cfg["relacion_base_grupo"].keys()) != grupos:
        raise ValueError("leyes.json mundo: relacion_base_grupo debe tener exactamente los grupos de mundo.json")
    for iso, v in cfg["relaciones_iniciales"].items():
        if iso not in isos or iso == "CHL":
            raise ValueError(f"leyes.json mundo: relaciones_iniciales nombra un país desconocido ({iso})")
        if not 0 <= v <= 100:
            raise ValueError(f"leyes.json mundo: relación inicial fuera de 0-100 ({iso})")
    ids = [o["id"] for o in cfg["visita"]["objetivos"]]
    if len(set(ids)) != len(ids):
        raise ValueError("leyes.json mundo: objetivos de visita repetidos")
    orgs = {o["id"]: o for o in mundo["organismos"]}
    if len(orgs) != len(mundo["organismos"]):
        raise ValueError("mundo.json: organismos repetidos")
    for o in mundo["organismos"]:
        if o["fuente"] not in ids_fuentes:
            raise ValueError(f"mundo.json: la fuente {o['fuente']} del organismo {o['id']} no está en fuentes.json")
    for f in mundo["consejo"]["fuentes"]:
        if f not in ids_fuentes:
            raise ValueError(f"mundo.json: la fuente {f} del Consejo no está en fuentes.json")
    for iso in mundo["consejo"]["permanentes"]:
        if iso not in isos:
            raise ValueError(f"mundo.json: miembro permanente desconocido ({iso})")
    dip = leyes["diplomacia"]
    for c in dip["ingresos"]["candidatos"]:
        if c["id"] not in orgs or orgs[c["id"]]["estado_chile"] == "miembro":
            raise ValueError(f"leyes.json diplomacia: {c['id']} no es un organismo al que Chile pueda ingresar")
        for iso in list(c["paises_clave"]) + list(c["relaciones"].keys()):
            if iso not in isos or iso == "CHL":
                raise ValueError(f"leyes.json diplomacia: país desconocido en {c['id']} ({iso})")
    cs = dip["consejo"]
    if cs["votantes"] != len(isos):
        raise ValueError("leyes.json diplomacia: votantes debe ser el número de Estados Miembros de mundo.json")
    for bloque, lista in cs["bloques"].items():
        for iso in lista:
            if iso not in mundo["consejo"]["permanentes"]:
                raise ValueError(f"leyes.json diplomacia: el bloque {bloque} nombra a un país que no es miembro permanente ({iso})")
    for r in cs["resoluciones"]:
        if set(r["opciones"].keys()) != {"favor", "abstencion", "contra"}:
            raise ValueError(f"leyes.json diplomacia: la resolución {r['id']} debe tener favor, abstencion y contra")
        for o in r["opciones"].values():
            for b in o["bloques"]:
                if b not in cs["bloques"]:
                    raise ValueError(f"leyes.json diplomacia: bloque desconocido en la resolución {r['id']} ({b})")
    import json, pathlib
    validar_acuerdos(json.loads((pathlib.Path(__file__).resolve().parent.parent / "data" / "acuerdos.json").read_text(encoding="utf-8")), mundo, ids_fuentes, leyes)
    print(f"[INFO] Mundo: {len(isos)} países, {len(ids)} objetivos de visita, {len(orgs)} organismos")


def validar_instituciones(inst: list, ids_fuentes: set, leyes: dict, validar_schema) -> None:
    """Instituciones del Estado: ids únicos, fuente existente, y cada reforma de leyes.json apunta a una institución y a un tipo de ley reales."""
    validar_schema("instituciones.json", inst)
    ids = [i["id"] for i in inst]
    if len(set(ids)) != len(ids):
        raise ValueError("instituciones.json: ids repetidos")
    for i in inst:
        if i["fuente"] not in ids_fuentes:
            raise ValueError(f"instituciones.json: la fuente {i['fuente']} no está en fuentes.json")
        if i["rango"] == "constitucional" and (not i["capitulo"] or not i["articulos"]):
            raise ValueError(f"instituciones.json: {i['id']} es constitucional y no cita capítulo ni artículos")
        if i["rango"] == "legal" and not i["ley"]:
            raise ValueError(f"instituciones.json: {i['id']} es de rango legal y no cita su ley")
    tipos = {t["id"] for t in leyes["tipos_ley"] if t.get("requiere_votacion", True)}
    vistos = set()
    for r in leyes["instituciones"]["reformas"]:
        if r["id"] in vistos:
            raise ValueError(f"leyes.json instituciones: reforma repetida ({r['id']})")
        vistos.add(r["id"])
        if r["institucion"] not in ids:
            raise ValueError(f"leyes.json instituciones: la reforma {r['id']} nombra una institución desconocida")
        if r["tipo_ley"] not in tipos:
            raise ValueError(f"leyes.json instituciones: la reforma {r['id']} usa un tipo de ley sin votación o desconocido")
    jef = leyes["instituciones"]["jefaturas"]  # §EF punto 4: cargos con institución real, perfiles conocidos y semanas dentro del mandato
    perfiles = {p["id"] for p in jef["perfiles"]}
    if len(perfiles) != len(jef["perfiles"]):
        raise ValueError("leyes.json instituciones › jefaturas: perfiles repetidos")
    cargos = set()
    for c in jef["cargos"]:
        if c["id"] in cargos:
            raise ValueError(f"leyes.json jefaturas: cargo repetido ({c['id']})")
        cargos.add(c["id"])
        if c["institucion"] not in ids:
            raise ValueError(f"leyes.json jefaturas: el cargo {c['id']} nombra una institución desconocida")
        if c["propone"] not in ("presidente", "quina_corte_suprema", "senado"):
            raise ValueError(f"leyes.json jefaturas: quién propone {c['id']} no es válido")
        if c["quorum"]["regla"] not in ("mayoria", "fraccion") or (c["quorum"]["regla"] == "fraccion" and not 0 < c["quorum"]["fraccion"]["num"] <= c["quorum"]["fraccion"]["den"]):
            raise ValueError(f"leyes.json jefaturas: quórum inválido en {c['id']}")
        if not c["semanas"] or any(not 1 <= w <= 208 for w in c["semanas"]):
            raise ValueError(f"leyes.json jefaturas: semanas fuera del mandato en {c['id']}")
    q = leyes["instituciones"].get("quina")  # §IN: la quina (personas ficticias de cada cupo, cargos que existen) y las instituciones nuevas
    if q:
        cands = [c["id"] for c in q["candidatos"]]
        if len(set(cands)) != len(cands):
            raise ValueError("leyes.json instituciones › quina: candidatos repetidos")
        for cid, cc in q["cargos"].items():
            if cid not in cargos or cc["institucion"] not in ids:
                raise ValueError(f"leyes.json quina: el cargo {cid} no está en jefaturas o su institución no existe")
            for cupo in cc["cupos"]:
                if sum(1 for c in q["candidatos"] if c["origen"] == cupo) < q["tam_quina"]:
                    raise ValueError(f"leyes.json quina: el cupo {cupo} no alcanza para una quina")
        if not any(c["antiguedad"] for c in q["candidatos"] if c["origen"] == "judicial"):
            raise ValueError("leyes.json quina: el cupo de carrera necesita al menos una persona por antigüedad")
    for ev in leyes["instituciones"].get("nuevas", {}).get("eventos", []):
        if ev["institucion"] not in ids:
            raise ValueError(f"leyes.json instituciones › nuevas: {ev['id']} nombra una institución desconocida")
    print(f"[INFO] Instituciones: {len(ids)} fichas, {len(vistos)} reformas")
    validar_subsidios(json.loads((Path(__file__).resolve().parents[1] / "data" / "subsidios.json").read_text(encoding="utf-8")), ids_fuentes, leyes)  # V3-11



def validar_subsidios(subs: list, ids_fuentes: set, leyes: dict) -> None:
    """Subsidios (V3-11): ids únicos, fuente existente, base legal citada, flexible booleano y costos positivos; leyes.json › subsidios con rango de ajuste coherente."""
    ids = [s["id"] for s in subs]
    if len(set(ids)) != len(ids):
        raise ValueError("subsidios.json: ids repetidos")
    for s in subs:
        if s["fuente"] not in ids_fuentes:
            raise ValueError(f"subsidios.json: la fuente {s['fuente']} no está en fuentes.json")
        if not s.get("base_legal") or not isinstance(s.get("flexible"), bool):
            raise ValueError(f"subsidios.json: {s['id']} debe citar base_legal y decir si es flexible")
        if s["costo_semanal"] <= 0 or s["costo_retiro"] < 0:
            raise ValueError(f"subsidios.json: {s['id']} con costos fuera de rango")
    c = leyes["subsidios"]
    if not 0 < c["factor_min"] < 1 < c["factor_max"] or c["ajuste_paso"] <= 0:
        raise ValueError("leyes.json subsidios: rango de ajuste incoherente")
    print(f"[INFO] Subsidios: {len(ids)} ({sum(1 for s in subs if not s['flexible'])} fijados por ley)")
def validar_acuerdos(acuerdos: dict, mundo: dict, ids_fuentes: set, leyes: dict) -> None:
    """Acuerdos comerciales (data/acuerdos.json, V3-13): ids únicos, socios de mundo.json, reales con fuente e inventados rotulados."""
    isos = {p["iso"] for p in mundo["paises"]}
    ids = [a["id"] for a in acuerdos["lista"]]
    if len(set(ids)) != len(ids):
        raise ValueError("acuerdos.json: ids repetidos")
    for f in acuerdos["fuentes"]:
        if f not in ids_fuentes:
            raise ValueError(f"acuerdos.json: la fuente {f} no está en fuentes.json")
    for a in acuerdos["lista"]:
        for iso in a["socios"]:
            if iso not in isos or iso == "CHL":
                raise ValueError(f"acuerdos.json: socio desconocido en {a['id']} ({iso})")
        if not 0 <= a["peso"] <= 1:
            raise ValueError(f"acuerdos.json: peso fuera de 0-1 en {a['id']}")
        if a["real"] and (a["fuente"] not in ids_fuentes or a["rotulo"] != "real"):
            raise ValueError(f"acuerdos.json: {a['id']} es real y no cita una fuente de fuentes.json")
        if not a["real"] and (a["rotulo"] != "inventado" or a["vigente"]):
            raise ValueError(f"acuerdos.json: {a['id']} es inventado: debe ir rotulado «inventado» y no vigente")
    cfg = leyes["acuerdos"]
    if cfg["tipo_ley"] not in {t["id"] for t in leyes["tipos_ley"]}:
        raise ValueError("leyes.json acuerdos: tipo_ley desconocido")
    ind = {i["id"] for i in leyes["economia"]["indicadores"]}
    if set(cfg["efecto_semanal"]) != set(cfg["tope_semanal"]) or not set(cfg["efecto_semanal"]) <= ind:
        raise ValueError("leyes.json acuerdos: efecto_semanal y tope_semanal deben nombrar los mismos indicadores económicos")
    print(f"[INFO] Acuerdos: {sum(a['real'] for a in acuerdos['lista'])} reales, {sum(not a['real'] for a in acuerdos['lista'])} inventados")

