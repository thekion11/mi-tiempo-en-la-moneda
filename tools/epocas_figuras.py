#!/usr/bin/env python3
"""Figuras de las épocas: políticos fallecidos que se pueden encarnar en un gobierno de data/epocas/ (docs/EPOCAS.md «Figuras»; dueño,
22-dic-2026: «la idea es también poder ser cualquier político ya fallecido»).

Fuente curada a mano: tools/epocas_figuras.json (fechas con su fuente, reseña, y por gobierno el bando, el tipo y el cargo de partida).
Salida: data/epocas/figuras.json (lo que lee sim/epoca_figuras.gd), fuera de la huella como el resto de data/epocas/.
tools/importar_epocas.py llama a `escribir()` al importar y a `errores()` en --verificar (con pruebas negativas propias: `autoprueba()`).

Uso suelto:  python3 tools/epocas_figuras.py            revisa la fuente curada y lo generado
             python3 tools/epocas_figuras.py --escribir  regenera data/epocas/figuras.json desde la fuente curada
"""
import json
import re
import sys
from datetime import date
from pathlib import Path

import epocas_comun as ec

CURADO = ec.ROOT / "tools" / "epocas_figuras.json"
SALIDA = ec.SALIDA / "figuras.json"
ARCHIVO = "figuras.json"  # importar_epocas.verificar lo excluye de los paquetes de época
FORMATO = "epoca-figuras-mis-anos-en-la-moneda"
PATRON_ID = re.compile(r"^fig_[a-z0-9_]{2,40}$")
PATRON_FECHA = re.compile(r"^(\d{4})(?:-(\d{2})(?:-(\d{2}))?)?$")
CAMPOS_FIGURA = {"id", "nombre", "nacimiento", "fallecimiento", "nota_fechas", "fuente", "resena", "jugable"}
CAMPOS_JUGABLE = {"gobierno", "bando", "tipo", "cargo"}
CAMPOS_FUENTE = {"institucion", "titulo", "url", "tipo", "consultado"}


def fecha_valida(f) -> bool:
    """AAAA, AAAA-MM o AAAA-MM-DD que existe."""
    m = PATRON_FECHA.match(f) if isinstance(f, str) else None
    if not m:
        return False
    try:
        date(int(m.group(1)), int(m.group(2) or 1), int(m.group(3) or 1))
    except ValueError:
        return False
    return True


def muerte_ok(f: str, corte: str) -> bool:
    """Muerte en el corte o antes. Una fecha parcial solo vale si su último día posible no pasa del corte (un «2021» o un «2021-12» no
    basta: podría ser posterior al 22 de diciembre)."""
    partes = f.split("-")
    ultimo = f if len(partes) == 3 else (f + "-31" if len(partes) == 2 else f + "-12-31")
    return ultimo <= corte


def _reglas() -> dict:
    return ec.leer(ec.DATA / "escenarios" / "reglas.json")


def _texto(t, maximo: int, reglas: dict, obligatorio: bool = True) -> str:
    """Motivo si el texto no sirve ("" si sirve): las mismas reglas de un texto de escenario (reglas.json)."""
    if t is None and not obligatorio:
        return ""
    if not isinstance(t, str) or not t.strip():
        return "debe ser un texto no vacío"
    if len(t) > maximo:
        return f"pasa de {maximo} caracteres"
    for p in reglas["prohibido_en_textos"]:
        if p in t.lower():
            return f"lleva «{p}»"
    for a, b in reglas["caracteres_invisibles"]:
        if any(a <= ord(c) <= b for c in t):
            return "lleva caracteres invisibles"
    return ""


def gobiernos_por_id() -> dict:
    """{id de gobierno: gobierno del paquete} de data/epocas/."""
    out = {}
    for e in ec.leer(ec.SALIDA / "indice.json").get("epocas", []):
        ruta = ec.SALIDA / e["archivo"]
        if ruta.exists():
            out.update({g["id"]: g for g in ec.leer(ruta).get("gobiernos", [])})
    return out


def revisar(cur: dict, gobiernos: dict, regex: list, reglas: dict) -> list:
    """Errores de la fuente curada contra los gobiernos importados, la lista de no utilizables y las reglas de escenario."""
    err = []
    corte = cur.get("corte")
    if corte != ec.CORTE:
        err.append(f"corte {corte!r}: debe ser {ec.CORTE} (5 años antes del corte del dataset)")
        corte = ec.CORTE
    tipos = [t[0] for t in cur.get("tipos", []) if isinstance(t, list) and len(t) == 2]
    if not tipos or len(tipos) != len(cur.get("tipos", [])):
        err.append("tipos: debe ser una lista de [id, etiqueta]")
    if not isinstance(cur.get("rival_si_llego"), list):
        err.append("rival_si_llego: debe ser una lista de formas de llegar")
    ids, pares = set(), set()
    largo_nombre, largo_cargo, largo_resena = int(reglas["max_alias"]), int(reglas["max_cargo_jugador"]), int(reglas["max_resena_jugador"])
    for k, f in enumerate(cur.get("figuras", [])):
        donde = f"figuras[{k}]"
        if not isinstance(f, dict):
            err.append(f"{donde}: debe ser un objeto")
            continue
        donde = f"{f.get('id', donde)}"
        err += [f"{donde}: campo desconocido «{c}»" for c in f if c not in CAMPOS_FIGURA]
        if not (isinstance(f.get("id"), str) and PATRON_ID.match(f["id"])):
            err.append(f"{donde}: id inválido (fig_…)")
        elif f["id"] in ids:
            err.append(f"{donde}: id repetido")
        ids.add(f.get("id"))
        for campo, maximo in (("nombre", largo_nombre), ("resena", largo_resena)):
            m = _texto(f.get(campo), maximo, reglas)
            if m:
                err.append(f"{donde}: «{campo}» {m}")
        m = _texto(f.get("nota_fechas"), largo_cargo, reglas, False)
        if m:
            err.append(f"{donde}: «nota_fechas» {m}")
        muerte = f.get("fallecimiento")
        if not fecha_valida(muerte):
            err.append(f"{donde}: fallecimiento {muerte!r} no es una fecha (AAAA, AAAA-MM o AAAA-MM-DD)")
        elif not muerte_ok(muerte, corte):
            err.append(f"{donde}: fallecimiento {muerte} posterior al corte {corte} (o parcial en el año del corte)")
        nac = f.get("nacimiento")
        if nac is not None and (not fecha_valida(nac) or (fecha_valida(muerte) and nac[:4] > muerte[:4])):
            err.append(f"{donde}: nacimiento {nac!r} no es una fecha anterior a la muerte")
        fu = f.get("fuente")
        if not isinstance(fu, dict):
            err.append(f"{donde}: falta la fuente")
        else:
            err += [f"{donde}: fuente con campo desconocido «{c}»" for c in fu if c not in CAMPOS_FUENTE]
            for c in ("institucion", "titulo"):
                if not (isinstance(fu.get(c), str) and fu[c].strip()):
                    err.append(f"{donde}: fuente sin «{c}»")
            if not (isinstance(fu.get("url"), str) and fu["url"].startswith("https://")):
                err.append(f"{donde}: la fuente necesita una dirección https")
            elif ec.url_nombra(fu["url"]):
                err.append(f"{donde}: la dirección de la fuente nombra a una persona no utilizable")
        for ruta, texto in ec.recorrer_textos({k2: v for k2, v in f.items() if k2 != "id"}):
            err += [f"{donde}: nombre no utilizable «{x}» en {ruta}" for x, _p, _a, _b in ec.menciones(texto, regex)]
        jug = f.get("jugable")
        if not isinstance(jug, list) or not jug:
            err.append(f"{donde}: «jugable» debe ser una lista no vacía")
            continue
        for j in jug:
            if not isinstance(j, dict):
                err.append(f"{donde}: cada «jugable» es un objeto")
                continue
            err += [f"{donde}: jugable con campo desconocido «{c}»" for c in j if c not in CAMPOS_JUGABLE]
            g = gobiernos.get(j.get("gobierno"))
            if g is None:
                err.append(f"{donde}: el gobierno «{j.get('gobierno')}» no está en data/epocas/")
                continue
            if j.get("bando") not in {b["id"] for b in g.get("bandos", [])}:
                err.append(f"{donde}: «{j.get('bando')}» no es un bando de {g['id']}")
            if j.get("tipo") not in tipos:
                err.append(f"{donde}: tipo «{j.get('tipo')}» desconocido")
            m = _texto(j.get("cargo"), largo_cargo, reglas)
            if m:
                err.append(f"{donde}: «cargo» {m}")
            if (g["id"], f.get("id")) in pares:
                err.append(f"{donde}: repetida en {g['id']}")
            pares.add((g["id"], f.get("id")))
            if g.get("gobernante", {}).get("nombre") == f.get("nombre"):
                err.append(f"{donde}: es el gobernante de {g['id']} (ese modo es «Jugar como» el gobernante)")
    return err


def generar(cur: dict) -> dict:
    """data/epocas/figuras.json: lo que el juego necesita (la fuente como «institución: título», sin dirección)."""
    figs = []
    for f in cur["figuras"]:
        fu = f["fuente"]
        figs.append({"id": f["id"], "nombre": f["nombre"], "nacimiento": f.get("nacimiento"), "fallecimiento": f["fallecimiento"],
                     "resena": f["resena"], "fuente": f"{fu['institucion']}: {fu['titulo']}",
                     "jugable": [{k: j[k] for k in ("gobierno", "bando", "tipo", "cargo")} for j in f["jugable"]]})
    return {"formato": FORMATO, "version": 1,
            "nota": "Generado por tools/importar_epocas.py desde tools/epocas_figuras.json (figuras fallecidas el " + cur["corte"] + " o antes, "
                    "con su fuente): no editar a mano. Fuera de Datos.cargar_todo y de la huella; lo lee sim/epoca_figuras.gd.",
            "corte": cur["corte"], "tipos": cur["tipos"], "rival_si_llego": cur["rival_si_llego"], "figuras": figs}


def _regex() -> list:
    import importar_epocas as ie  # aquí, no arriba: importar_epocas importa este módulo
    vetada = ec.leer(ec.LISTA_NO_UTILIZABLES)
    vetada["apellidos_sueltos"] = ie.regex_curados(ec.leer(ec.NEUTROS))
    return ec.compilar(vetada)


def escribir() -> int:
    """Regenera data/epocas/figuras.json (lo llama importar_epocas.importar después de escribir los paquetes)."""
    cur = ec.leer(CURADO)
    SALIDA.write_text(json.dumps(generar(cur), ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    n = len(cur["figuras"])
    print(f"Figuras: {n} personas y {sum(len(f['jugable']) for f in cur['figuras'])} formas de jugarlas en data/epocas/{ARCHIVO}")
    return n


def errores() -> list:
    """Todo lo que exige --verificar: la fuente curada válida, lo generado igual a ella y las pruebas negativas."""
    cur = ec.leer(CURADO)
    gobiernos, regex, reglas = gobiernos_por_id(), _regex(), _reglas()
    err = [f"tools/epocas_figuras.json: {x}" for x in revisar(cur, gobiernos, regex, reglas)]
    if not SALIDA.exists() or ec.leer(SALIDA) != generar(cur):
        err.append(f"data/epocas/{ARCHIVO} no coincide con tools/epocas_figuras.json (vuelve a importar)")
    return err + autoprueba(cur, gobiernos, regex, reglas)


def autoprueba(cur: dict, gobiernos: dict, regex: list, reglas: dict) -> list:
    """Pruebas negativas: una figura con cada error inyectado debe dar al menos un error."""
    vivo = next(iter(ec.leer(ec.LISTA_NO_UTILIZABLES)["formas"]))
    gob = next(g for g in gobiernos.values() if g["gobernante"].get("real"))
    casos = {
        "muerte después del corte": lambda f: f.update(fallecimiento="2022-01-01"),
        "muerte parcial en el año del corte": lambda f: f.update(fallecimiento="2021"),
        "muerte del mes del corte sin día": lambda f: f.update(fallecimiento="2021-12"),
        "sin fecha de muerte": lambda f: f.update(fallecimiento=None),
        "fecha que no existe": lambda f: f.update(fallecimiento="1990-02-30"),
        "nacimiento después de la muerte": lambda f: f.update(nacimiento="2030-01-01"),
        "sin fuente": lambda f: f.pop("fuente"),
        "fuente sin dirección https": lambda f: f["fuente"].update(url="http://x.cl"),
        "nombre de una persona viva": lambda f: f.update(nombre=vivo),
        "persona viva en la reseña": lambda f: f.update(resena="Aliado de " + vivo + "."),
        "apellido curado suelto": lambda f: f.update(resena="Rival de Bachelet."),
        "gobierno que no existe": lambda f: f["jugable"][0].update(gobierno="gob_nadie_1900"),
        "bando de otro gobierno": lambda f: f["jugable"][0].update(bando="bando_inexistente"),
        "tipo desconocido": lambda f: f["jugable"][0].update(tipo="rey"),
        "cargo largo": lambda f: f["jugable"][0].update(cargo="x" * (int(reglas["max_cargo_jugador"]) + 1)),
        "cargo con marcas": lambda f: f["jugable"][0].update(cargo="<b>Ministro</b>"),
        "reseña larga": lambda f: f.update(resena="x" * (int(reglas["max_resena_jugador"]) + 1)),
        "id inválido": lambda f: f.update(id="Figura 1"),
        "campo desconocido": lambda f: f.update(vivo=True),
        "sin jugable": lambda f: f.update(jugable=[]),
        "el gobernante": lambda f: (f.update(nombre=gob["gobernante"]["nombre"]),
                                    f["jugable"][0].update(gobierno=gob["id"], bando=gob["bandos"][0]["id"])),
    }
    err = []
    if revisar(cur, gobiernos, regex, reglas):
        err.append("autoprueba de figuras: la fuente curada ya tiene errores")
    for nombre, romper in casos.items():
        c = json.loads(json.dumps(cur))
        c["figuras"] = c["figuras"][:1]
        romper(c["figuras"][0])
        if not revisar(c, gobiernos, regex, reglas):
            err.append(f"autoprueba de figuras: la revisión no detecta «{nombre}»")
    c = json.loads(json.dumps(cur))
    c["figuras"].append(json.loads(json.dumps(c["figuras"][0])))
    if not revisar(c, gobiernos, regex, reglas):
        err.append("autoprueba de figuras: la revisión no detecta un id repetido")
    for buena in ("2021-12-22", "2021-06-30", "1557-04", "1581"):
        if not muerte_ok(buena, ec.CORTE):
            err.append(f"autoprueba de figuras: la muerte {buena} se rechaza")
    return err


def main() -> int:
    if "--escribir" in sys.argv:
        escribir()
    err = errores()
    for x in err:
        print("ERROR:", x)
    if not err:
        cur = ec.leer(CURADO)
        print(f"OK: {len(cur['figuras'])} figuras válidas, fallecidas el {cur['corte']} o antes, y data/epocas/{ARCHIVO} al día")
    return 1 if err else 0


if __name__ == "__main__":
    sys.exit(main())
