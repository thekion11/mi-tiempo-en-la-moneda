#!/usr/bin/env python3
"""Textos visibles de las épocas históricas (data/epocas/) y su capa inglesa (data/i18n/en/epocas_<archivo>.json).

Cada texto que ve el jugador en una época (títulos, descripciones, opciones, hechos, cargos, mecánicas, ramas, finales,
legitimidad, cáscara, figuras y fuentes) tiene una ruta estable: los pasos por una lista usan «@<id>» cuando el elemento
tiene id propio (gobiernos, eventos, cartas, ramas, medidores, presiones, finales) y el índice solo cuando no lo tiene
(opciones de un evento, hechos de una lista). Así, agregar o reordenar cartas, eventos o gobiernos no corre las traducciones.
game/idioma_datos.gd resuelve las mismas rutas con la misma regla (IdiomaDatos.claves_lista).

Dos clases de texto:
- TRADUCIR: debe tener inglés en la capa (tools/i18n_cobertura.py --verificar falla si falta uno).
- PROPIOS: nombres de personas y títulos de documentos citados; se listan y no se traducen (convención: la cita conserva el
  título original; la institución de una fuente sí se traduce, con su nombre oficial y una glosa).

Uso:
  python3 tools/i18n_epocas.py              # resumen por archivo y clase
  python3 tools/i18n_epocas.py --faltan     # cada texto sin inglés (archivo, ruta, español)
  python3 tools/i18n_epocas.py --json SAL   # los que faltan como {archivo: {ruta: español}} (para traducir)
  python3 tools/i18n_epocas.py --verificar  # sale con 1 si falta alguno
"""
import json
import pathlib
import re
import sys

RAIZ = pathlib.Path(__file__).resolve().parent.parent
EPOCAS = RAIZ / "data" / "epocas"
CAPA = RAIZ / "data" / "i18n" / "en"

# Paquete de época (colonia.json, regimen_militar.json…).
EPOCA = ["titulo", "resumen", "regimen.constitucion", "regimen.legislativo", "contexto_economico.moneda", "contexto_economico.inflacion",
         "contexto_economico.crisis.*", "contexto_economico.exportaciones_principales.*", "gobiernos.*.gobernante.cargo", "gobiernos.*.figuras.*.rol",
         "gobiernos.*.eventos.*.titulo", "gobiernos.*.eventos.*.descripcion", "gobiernos.*.eventos.*.opciones.*.texto", "gobiernos.*.eventos.*.lo_que_paso",
         "gobiernos.*.rival_historico.presidente_real.estilo", "gobiernos.*.rival_historico.contrincante.nota", "gobiernos.*.economia.hechos.*",
         "gobiernos.*.economia.inflacion", "gobiernos.*.economia.exportaciones_principales.*", "gobiernos.*.eleccion.candidatura",
         "gobiernos.*.bandos.*.nombre",  # bandos y partidos: los nombres de partidos reales quedan iguales en la capa (nombre propio)
         "fuentes.*.institucion"]  # la fuente de un evento se arma «{institucion}: {titulo}»; el título queda en su idioma original
EPOCA_PROPIOS = ["gobiernos.*.gobernante.nombre", "gobiernos.*.figuras.*.nombre", "gobiernos.*.bandos.*.lider",
                 "gobiernos.*.rival_historico.presidente_real.nombre", "gobiernos.*.rival_historico.contrincante.nombre", "fuentes.*.titulo"]
_P = "escenario.propias."
INDICE = ["epocas.*.titulo", "escenario.titulo", "escenario.descripcion", "escenario.descripcion_sin_congreso", "escenario.generico.nombre",
          "escenario.otros.nombre", "escenario.nombre_generico", "escenario.lider_neutro", "escenario.alias_bloque.*",
          "escenario.economia.inflacion", "escenario.economia.inflacion_tope", "escenario.economia.inflacion_baja", "escenario.economia.texto",
          "escenario.economia.exportaciones", "escenario.economia.moneda", "escenario.economia.sin_informe", "escenario.economia.bordes.*",
          "escenario.economia.fuentes.*",
          _P + "cartas.*.carta.titulo", _P + "cartas.*.carta.sabor", _P + "cartas.*.carta.dato_real", _P + "cartas.*.carta.diferido.texto",
          _P + "cartas.*.carta.fuente", _P + "eventos.*.evento.titulo", _P + "eventos.*.evento.descripcion", _P + "eventos.*.evento.historia",
          _P + "eventos.*.evento.opciones.*.texto", _P + "eventos.*.evento.opciones.*.diferido.texto", _P + "eventos.*.evento.fuente",
          _P + "ramas.*.opciones.*.texto", _P + "ramas.*.siguientes.*.titulo", _P + "ramas.*.siguientes.*.descripcion",
          _P + "ramas.*.siguientes.*.historia", _P + "ramas.*.siguientes.*.fuente", _P + "ramas.*.siguientes.*.opciones.*.texto",
          _P + "mecanicas.*.medidor.rotulo", _P + "mecanicas.*.medidor.descripcion", _P + "mecanicas.*.medidor.fuente",
          _P + "mecanicas.*.medidor.lectura.titulo", _P + "mecanicas.*.medidor.lectura.descripcion", _P + "mecanicas.*.medidor.lectura.normal",
          _P + "mecanicas.*.medidor.tramos.*.texto", _P + "mecanicas.*.medidor.tramos.*.aviso.titulo",
          _P + "mecanicas.*.medidor.tramos.*.aviso.descripcion", _P + "mecanicas.*.medidor.votacion.*.titulo",
          _P + "mecanicas.*.medidor.votacion.*.descripcion",
          "escenario.cascara.ministerios.*.nombres.*.cartera", "escenario.cascara.ministerios.*.nombres.*.corto",
          "escenario.cascara.finales.*.*.titulo", "escenario.cascara.finales.*.*.texto", "escenario.cascara.finales.*.*.evitado",
          "escenario.cascara.finales.*.*.fuente", "escenario.cascara.institucionales.bloques.*.nombre",
          "escenario.cascara.institucionales.bloque_aproximado.*",
          "escenario.legitimidad.por_regimen.*.rotulo", "escenario.legitimidad.por_regimen.*.texto_deriva",
          "escenario.legitimidad.por_regimen.*.fuente_deriva", "escenario.legitimidad.por_regimen.*.epilogo",
          "escenario.legitimidad.por_regimen.*.presiones.*.texto", "escenario.legitimidad.por_regimen.*.presiones.*.fuente"]
# escenario.modos.* no: los traduce game/componentes/textos_epoca.gd con en.po (por plantilla).
FIGURAS = ["tipos.*.1", "figuras.*.resena", "figuras.*.jugable.*.cargo", "figuras.*.fuente"]
FIGURAS_PROPIOS = ["figuras.*.nombre"]
MARCA = re.compile(r"\{[a-z_0-9]+\}")  # «{institucion}: {titulo}» no tiene palabras que traducir


def campos(archivo: str) -> tuple[list[str], list[str]]:
    if archivo == "indice.json":
        return INDICE, []
    if archivo == "figuras.json":
        return FIGURAS, FIGURAS_PROPIOS
    return EPOCA, EPOCA_PROPIOS


def clave_elemento(e) -> str:
    ## Id propio de un elemento de lista (misma regla que IdiomaDatos._clave_elemento).
    if not isinstance(e, dict):
        return ""
    for k in ("id", "carta", "evento", "medidor"):
        v = e.get(k)
        if isinstance(v, dict):
            v = v.get("id")
        if isinstance(v, str) and re.fullmatch(r"[A-Za-z0-9_\-]+", v):
            return v
    return ""


def claves_lista(lista: list) -> dict[str, int]:
    ## clave estable -> índice. Si un id se repite, se le suma el primer gobierno del elemento («frente+gob_x»); si aun así se
    ## repite o no hay id, ese elemento solo se alcanza por índice.
    base = [clave_elemento(e) for e in lista]
    largas = [(b + "+" + str((e.get("gobiernos") or [""])[0])) if b and base.count(b) > 1 and isinstance(e, dict) else b
              for b, e in zip(base, lista)]
    return {k: i for i, k in enumerate(largas) if k and largas.count(k) == 1}


def _recorrer(v, patron: list[str], pref: list[str]):
    if not patron:
        if isinstance(v, str) and v.strip():
            yield ".".join(pref), v
        return
    p, resto = patron[0], patron[1:]
    if p == "*":
        if isinstance(v, list):
            inv = {i: k for k, i in claves_lista(v).items()}
            for i, h in enumerate(v):
                yield from _recorrer(h, resto, pref + ["@" + inv[i] if i in inv else str(i)])
        elif isinstance(v, dict):
            for k, h in v.items():
                yield from _recorrer(h, resto, pref + [k])
    elif isinstance(v, dict) and p in v:
        yield from _recorrer(v[p], resto, pref + [p])
    elif isinstance(v, list) and p.isdigit() and int(p) < len(v):
        yield from _recorrer(v[int(p)], resto, pref + [p])


def resolver(raiz, ruta: str):
    ## Valor en una ruta estable («gobiernos.@gob_x.eventos.@ev_y.opciones.0.texto»); None si no existe.
    v = raiz
    for paso in ruta.split("."):
        if isinstance(v, list) and paso.startswith("@"):
            i = claves_lista(v).get(paso[1:])
            if i is None:
                return None
            v = v[i]
        elif isinstance(v, list) and paso.isdigit() and int(paso) < len(v):
            v = v[int(paso)]
        elif isinstance(v, dict) and paso in v:
            v = v[paso]
        else:
            return None
    return v


def textos(archivo: str, propios: bool = False) -> dict[str, str]:
    ## ruta estable -> texto en español (los que se traducen, o los nombres propios con propios=True).
    raiz = json.loads((EPOCAS / archivo).read_text(encoding="utf-8"))
    res: dict[str, str] = {}
    for pat in campos(archivo)[1 if propios else 0]:
        for r, t in _recorrer(raiz, pat.split("."), []):
            if propios or re.search(r"[A-Za-zÁÉÍÓÚÑáéíóúñ]", MARCA.sub("", t)):
                res[r] = t
    return res


def capa(archivo: str) -> dict[str, str]:
    ruta = CAPA / ("epocas_" + archivo)
    return json.loads(ruta.read_text(encoding="utf-8")).get("textos", {}) if ruta.exists() else {}


def archivos() -> list[str]:
    return sorted(p.name for p in EPOCAS.glob("*.json"))


def faltan() -> dict[str, dict[str, str]]:
    res: dict[str, dict[str, str]] = {}
    for a in archivos():
        en = capa(a)
        for r, t in textos(a).items():
            if not en.get(r):
                res.setdefault(a, {})[r] = t
    return res


def cobertura(origen: dict, sello: dict, faltan: bool, huella, marcas_rotas) -> int:
    # Para tools/i18n_cobertura.py: cobertura por archivo de época; cada texto visible sin inglés es un error de --verificar.
    errores = 0
    for a in archivos():
        es, en = textos(a), capa(a)
        ok = viejos = 0
        for r, t in es.items():
            clave = f"epocas/{a}||{r}"
            if en.get(r):
                ok += 1
                sello[clave] = huella(t)
                viejos += 1 if clave in origen and origen[clave] != huella(t) else 0
                if marcas_rotas(t, en[r], True) or sorted(re.findall(r"\$[a-z]+", t)) != sorted(re.findall(r"\$[a-z]+", en[r])):
                    print(f"  MARCAS DISTINTAS epocas/{a} {r}")
                    errores += 1
            else:
                errores += 1
                if faltan:
                    print(f"        falta: epocas/{a} {r}: {t[:70]!r}")
        extra = f", {viejos} con el español cambiado (revisar y --sellar)" if viejos else ""
        print(f"  {ok:5d}/{len(es):<5d} {100.0 * ok / max(1, len(es)):5.1f} %  epocas/{a}{extra}")
    return errores


def main() -> int:
    args = sys.argv[1:]
    total = ok = propios = 0
    for a in archivos():
        es, en = textos(a), capa(a)
        hechos = sum(1 for r in es if en.get(r))
        raiz = json.loads((EPOCAS / a).read_text(encoding="utf-8"))
        sobran = [r for r in en if not isinstance(resolver(raiz, r), str)]
        total, ok, propios = total + len(es), ok + hechos, propios + len(textos(a, True))
        extra = f", {len(sobran)} rutas de la capa ya no existen" if sobran else ""
        print(f"  {hechos:5d}/{len(es):<5d} {100.0 * hechos / max(1, len(es)):5.1f} %  epocas/{a}{extra}")
    print(f"ÉPOCAS: {ok}/{total} textos visibles con inglés; {propios} nombres propios y títulos de documentos sin traducir (a propósito)")
    pendientes = faltan()
    if "--faltan" in args:
        for a, rs in pendientes.items():
            for r, t in rs.items():
                print(f"    falta: {a} {r}: {t[:80]!r}")
    if "--json" in args:
        pathlib.Path(args[args.index("--json") + 1]).write_text(json.dumps(pendientes, ensure_ascii=False, indent=1), encoding="utf-8")
    return 1 if pendientes and "--verificar" in args else 0


if __name__ == "__main__":
    sys.exit(main())
