"""§C5-3: crisis largas (data/crisis_largas.json y data/eventos_crisis.json). La llama validate_data.py antes de revisar los eventos."""
import json

INDICADORES = {"aprobacion", "capital", "cohesion", "fiscal", "riesgo_ejecucion", "viviendas_anio"}


def sumar(eventos: list, carpeta) -> list:
    """Catálogo con los capítulos y los enlaces puestos, como sim/crisis_largas.gd; ValueError si algo no calza."""
    x = json.loads((carpeta / "crisis_largas.json").read_text(encoding="utf-8"))
    caps = json.loads((carpeta / "eventos_crisis.json").read_text(encoding="utf-8"))
    todos = eventos + caps
    por_id = {e["id"]: e for e in todos}
    for e in x["enlaces"]:
        ctx = f"crisis larga, enlace de {e['evento']}"
        origen = por_id.get(e["evento"])
        if origen is None or not 0 <= e["opcion"] < len(origen.get("opciones", [])):
            raise ValueError(f"{ctx}: evento u opción inexistente")
        op = origen["opciones"][e["opcion"]]
        if "cadena" in op:
            raise ValueError(f"{ctx}: la opción {e['opcion']} ya lleva cadena")
        if not 1 <= e["cadena"]["semanas"] <= 60:
            raise ValueError(f"{ctx}: semanas fuera de 1..60")
        op["cadena"] = e["cadena"]
    for c in caps:
        ctx = f"capítulo {c['id']}"
        if len(c["opciones"]) < 3:
            raise ValueError(f"{ctx}: lleva al menos 3 opciones")
        for r in c.get("ramas", []):
            dest, si = por_id.get(r["evento"]), r["si"]
            if dest is None or dest["tipo"] != "cadena":
                raise ValueError(f"{ctx}: rama a un evento inexistente o que no es cadena")
            if "decision" in si:
                o = por_id.get(si["decision"]["evento"])
                if o is None or not 0 <= si["decision"]["idx"] < len(o["opciones"]):
                    raise ValueError(f"{ctx}: rama con una decisión inexistente")
            elif si.get("ind") not in INDICADORES or ("bajo" in si) == ("sobre" in si):
                raise ValueError(f"{ctx}: la condición lleva un indicador y «bajo» o «sobre»")
    revisar(x["crisis"], caps, por_id)
    return todos


def revisar(crisis: dict, caps: list, por_id: dict) -> None:
    """Cada capítulo pertenece a una crisis, se llega a él y ninguna crisis da vueltas en círculo."""
    dueno = {i: k for k, c in crisis.items() for i in c["eventos"]}
    for c in caps:
        if c["id"] not in dueno:
            raise ValueError(f"capítulo {c['id']}: no está en ninguna crisis")

    def siguientes(e: dict) -> set:
        s = {o["cadena"]["evento"] for o in e.get("opciones", []) if "cadena" in o} | {r["evento"] for r in e.get("ramas", [])}
        return s | ({e["plazo"]["evento"]} if "plazo" in e else set())

    for k, c in crisis.items():
        largo: dict = {}

        def paso(i: str, camino: tuple) -> int:
            if i in camino:
                raise ValueError(f"crisis {k}: vuelve en círculo a {i}")
            if i not in largo:
                e = por_id[i]
                ramas = {r["evento"] for r in e.get("ramas", [])}
                largo[i] = max([paso(j, camino + (i,)) + (0 if j in ramas else 1) for j in siguientes(e)], default=1)
            return largo[i]

        if paso(c["inicio"], ()) < 4:
            raise ValueError(f"crisis {k}: dura menos de 4 capítulos")
        faltan = [i for i in c["eventos"] if i not in largo]
        if faltan:
            raise ValueError(f"crisis {k}: no se llega a {faltan}")
