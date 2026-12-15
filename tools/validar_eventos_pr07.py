"""PR-07: validación de los eventos con cuenta regresiva (`plazo`) y ventana de oportunidad (`ventana`); §FB #110: acusación constitucional. La llama validate_data.py."""


def validar(e: dict, por_id: dict, ctx: str) -> None:
    if e["tipo"] == "cadena" and "opciones" not in e:
        raise ValueError(f"{ctx}: un evento en cadena debe tener opciones")
    if "plazo" in e:  # crisis con cuenta regresiva (PR-07)
        pz = e["plazo"]
        if "opciones" not in e or not 1 <= pz["semanas"] <= 12:
            raise ValueError(f"{ctx}: plazo exige opciones y semanas en 1..12")
        dest = por_id.get(pz["evento"])
        if dest is None or dest["tipo"] != "cadena":
            raise ValueError(f"{ctx}: el plazo apunta a un evento inexistente o que no es de tipo cadena")
        if not pz["resuelven"] or any(not 0 <= i < len(e["opciones"]) for i in pz["resuelven"]):
            raise ValueError(f"{ctx}: plazo.resuelven debe listar opciones existentes")
    for i, o in enumerate(e.get("opciones", [])):  # §DT-3: la respuesta ingeniosa resuelve una crisis con cuenta regresiva
        if o.get("ingenio") and ("plazo" not in e or i not in e["plazo"]["resuelven"]):
            raise ValueError(f"{ctx} opción {i}: «ingenio» solo en una opción que resuelve una crisis con plazo")
    if "ventana" in e:  # ventana de oportunidad (PR-07)
        v = e["ventana"]
        if not 1 <= v["semanas"] <= 12 or not 1.0 < v["factor"] <= 2.0 or not v["categoria"]:
            raise ValueError(f"{ctx}: ventana con semanas 1..12, factor en (1, 2] y categoría")
        if "opcion" in v and not 0 <= v["opcion"] < len(e.get("opciones", [])):
            raise ValueError(f"{ctx}: ventana.opcion inexistente")
    ac = e.get("votacion") or {}
    if ac.get("modo") == "acusacion":  # §FB #110: acusación constitucional (quórums propios de cada cámara y ministerio acusado)
        for k in ("quorum_camara", "quorum_senado"):
            if ac.get(k, {}).get("regla") not in ("mayoria", "fraccion") or ac[k].get("base_quorum") not in ("presentes", "en_ejercicio"):
                raise ValueError(f"{ctx}: acusación sin {k} válido (regla y base_quorum)")
        if not str(ac.get("ministerio", "")).startswith("min_") or not 0.0 <= float(ac.get("recargo_votos", 0.0)) < 1.0:
            raise ValueError(f"{ctx}: acusación sin ministerio acusado (min_*) o con recargo_votos fuera de [0, 1)")
