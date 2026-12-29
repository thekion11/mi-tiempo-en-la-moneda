"""Partes de la traducción al inglés que tools/i18n_cobertura.py no medía (registro del 29-dic-2026, entrada 11; repaso conjunto H).

La herramienta decía 100 % mientras unos 380 textos salían en español jugando en inglés: los de data/leyes.json fuera de su lista
(agendas del elenco, estilos y pasado de tu personaje, crear empresas, personalizar el partido, redes, países, vocería, visitas,
presupuesto a los ministerios…), data/vecinos.json y las frases que arma sim/ en español (motivos de «¿Por qué pasó esto?», avisos
de los asesores, empresas del Estado, facultades y presupuesto extra, errores de los escenarios). Este módulo agrega:

- LEYES y FUENTES: rutas de data/ que se ven en pantalla (se suman a i18n_cobertura.FUENTES).
- sim(): los textos de sim/*.gd que llegan a la pantalla y si tienen traducción. Una frase fija basta con estar en game/i18n/en.po;
  una con marcas (%s, %d) o un prefijo que sim/ completa («Alcaldía de » + comuna) además debe estar escrita en game/: en una lista
  de plantillas que se reconocen al mostrarlas (game/textos_sim.gd, ErroresEscenario, FrasesSim) o armada de nuevo por la pantalla.
"""
import pathlib
import re

RAIZ = pathlib.Path(__file__).resolve().parent.parent

# Rutas de data/leyes.json (mismo formato que i18n_cobertura.FUENTES: «*» = cualquier índice o clave).
LEYES = [
    "agendas_elenco.tipos.*.titulo", "agendas_elenco.tipos.*.opciones.*.texto", "agendas_elenco.tipos.*.opciones.*.diferido.texto",
    "acuerdos.capitulos.*.nombre", "acuerdos.texto_motivo",
    "adp.perfiles.*.nombre", "adp.perfiles.*.detalle", "adp.servicios.*.nombre", "adp.texto_escandalo", "adp.texto_motivo",
    "aprobacion_sintonia.texto_motivo", "banco_central.texto_motivo", "banco_central.texto_motivo_tasa",
    "coalicion.tension.respuestas.*.titulo", "coalicion.tension.respuestas.*.detalle", "coalicion.tension.texto_motivo",
    "consultas_ministros.opciones.*.texto", "consultas_ministros.opciones.*.detalle", "consultas_ministros.texto_motivo",
    "diplomacia.consejo.resoluciones.*.titulo", "diplomacia.consejo.resoluciones.*.descripcion", "diplomacia.ingresos.candidatos.*.meta",
    "discursos.cuenta_publica.texto_cumplido", "discursos.cuenta_publica.texto_incumplido", "discursos.punto_prensa.texto_motivo",
    "elecciones_vecinas.lista.*.cargo", "elecciones_vecinas.rotulo",
    "empresas_estado.texto_motivo", "empresas_estado.acciones.texto_motivo", "empresas_estado.acciones.nombrar.*.texto",
    "empresas_estado.propiedad.texto_motivo", "empresas_estado.propiedad.modelos.*.nombre", "empresas_estado.propiedad.modelos.*.texto",
    "empresas_estado.propiedad.sectores.*.nombre",
    "facciones.texto_motivo", "fases_obra.*.titulo", "fases_obra.*.descripcion",
    "fondo_estabilizacion.nombre", "fondo_estabilizacion.texto_motivo", "fondo_estabilizacion.texto_deposito",
    "fondo_estabilizacion.deuda.riesgo_pais.texto_motivo", "gabinete.relleno.modos.*.nombre",
    "giras.ausencia.texto_motivo", "giras.beneficio.texto_motivo", "hechos_cartas.texto", "intermedias.texto_motivo", "intermedias.texto_riesgo",
    "legado_carrera.texto_motivo", "ley_presupuestos.sin_presentar.texto_motivo", "logros.texto_motivo", "luna_de_miel.texto_motivo",
    "luna_de_miel.texto_fin", "mundo.tramos_relacion.*.texto", "mundo.visita.objetivos.*.nombre", "mundo.visita.objetivos.*.descripcion",
    "mundo.visita.objetivos.*.texto_exito", "mundo.visita.objetivos.*.texto_fracaso",
    "partido_estructura.directivas.*.nombre", "partido_estructura.directivas.*.detalle", "partido_estructura.figuras.*.nombre",
    "personaje.texto_motivo", "personaje.texto_motivo_estilo", "personaje.texto_motivo_pasado", "personaje.texto_motivo_prensa",
    "personaje.texto_motivo_relacion", "personaje.estilos.*.nombre", "personaje.estilos.*.prensa.titular", "personaje.etapas.*.*.nombre",
    "personaje.rasgos.*.nombre", "personaje.pasado.esqueletos.*.nombre", "personaje.pasado.esqueletos.*.titulo",
    "personaje.pasado.esqueletos.*.descripcion", "personaje.relaciones.figuras.*.nombre", "personaje.relaciones.figuras.*.papel",
    "personaje.relaciones.figuras.*.aliado.titulo", "personaje.relaciones.figuras.*.aliado.descripcion",
    "personaje.relaciones.figuras.*.enemigo.titulo", "personaje.relaciones.figuras.*.enemigo.descripcion",
    "personalizacion_partido.bases.opciones.*.nombre", "personalizacion_partido.bases.opciones.*.descripcion",
    "personalizacion_partido.simbolos.*.nombre", "personalizacion_partido.lemas.*",
    "piso_ideologico.texto_motivo", "prensa.influencia.texto_motivo",
    "presupuesto_ministerial.niveles.*.nombre", "presupuesto_ministerial.desvio.eventos.*.texto", "primarias_partido.retadores.*.nombre",
    "puntos_habilidad.texto_motivo", "puntos_habilidad.poderes.texto_motivo", "recompensa_video.cosmeticos.*.nombre",
    "redes.publicar.*.texto", "redes.respuestas.*.texto", "redes.autores.*.nombre", "redes.tendencia.texto_motivo",
    "remocion.texto_motivo", "remocion.adp.texto_motivo", "remocion.ministro.texto_motivo", "remocion.autonomos.*.via",
    "subsidios.texto_motivo", "tc.texto_motivo", "tecnologias.texto_motivo", "tecnologias.carta.texto_motivo", "tecnologias.carta.titular",
    "tecnologias.ramas.*", "veto.texto_motivo", "voceria.texto_motivo", "voceria.tipos.*.texto", "voceria.tipos.*.detalle",
]
# Otros archivos de data/ (mismo formato que i18n_cobertura.FUENTES).
FUENTES = {"vecinos.json": ("", "", ["paises.*.tema", "potencias.*.tema"])}
# Rutas que se suman a archivos que i18n_cobertura.FUENTES ya mide.
MAS = {"voz_ciudadana.json": ["reglas.texto_motivo"]}

# Textos de sim/ que no llegan a la pantalla tal cual (claves internas, piezas para reconocer nombres o recortar frases). Cada uno con
# su motivo: si alguno empieza a mostrarse, hay que sacarlo de aquí y traducirlo.
INTERNOS = {
    "Don": "agendas_elenco: reconoce un tratamiento antes del nombre", "Doña": "ídem", "Padre": "ídem", "Madre": "ídem",
    "Ministerio de ": "debate_memoria/oposicion_gobierno: se quita del nombre de la cartera", "Ministerio del ": "ídem",
    "Ministerio de la ": "ídem", "Ministerio ": "ídem", "SIM_SIN_NATIVO": "variable de entorno",
    "(del ": "texto_es: contracciones del español", "(al ": "ídem", "De el ": "ídem", "Del ": "ídem", "de el ": "ídem", "del ": "ídem",
    "A el ": "ídem", "Al ": "ídem",
    "%s, pero %s": "entrevistas_gabinete.resumen junta fortalezas y riesgos de datos (game/textos_sim.gd lo arma de nuevo en el idioma)",
    "la agenda del gobierno": "textos_prensa: respaldo si data/prensa.json no trae el tema; en inglés la copia traducida trae los suyos",
    "cada %d semanas": "ídem, respaldo de las cadencias de data/prensa.json",
    " and ": "relato_desenlace._citar: el conector ya en inglés (solo se usa jugando en inglés)",
}
# Trozos del Corrector de realismo (sim/motor_legal.gd › corregir) que sim/ pega en una sola frase: game/frases_sim.gd (FrasesSim, #334)
# traduce la frase entera. Cada trozo cuenta como traducido si su frase entera está en en.po y en FrasesSim.
FRASES_ENTERAS = {
    "La meta pide %s y la capacidad actual es ~%s. ": [
        "La meta pide %s y la capacidad actual es ~%s. Te ofrezco construirla por tramos: el primero cubre el %d %%.",
        "La meta pide %s y la capacidad actual es ~%s. Te propongo una versión viable (%d %% de la meta)."],
    "Te ofrezco construirla por tramos: el primero cubre el %d %%.": [
        "La meta pide %s y la capacidad actual es ~%s. Te ofrezco construirla por tramos: el primero cubre el %d %%."],
    "Te propongo una versión viable (%d %% de la meta).": [
        "La meta pide %s y la capacidad actual es ~%s. Te propongo una versión viable (%d %% de la meta)."],
    " Te propongo una versión viable: el %d %% de la carta, lo que la caja alcanza a pagar.": [
        "La caja fiscal tiene %s puntos y esta acción pide %s. Te propongo una versión viable: el %d %% de la carta, lo que la caja alcanza a pagar."],
}
# Plantillas de sim/ que la pantalla traduce tal cual con Idioma.t() y llena después (no están escritas en game/): basta su entrada en en.po.
LLENA_LA_PANTALLA = {
    "Postulaste a ser sede: %s": "sim/motor_vitrina.gd › texto_hito; game/componentes/panel_vitrina.gd › _hitos: Idioma.t(titulo) % Idioma.t(nombre)",
}
_PREFIJO = re.compile(r"(\s|: |de |«)$")  # «Alcaldía de » + nombre, «facultad: » + título: sim/ completa el texto


def plantilla(t: str) -> str:
    ## La plantilla con que se traduce un texto de sim/: el texto si tiene marcas, «texto%s» si es un prefijo que sim/ completa.
    return t + "%s" if "%" not in t and _PREFIJO.search(t) else t


def sim(textos_ui, po: dict[str, str], ui: dict[str, list[str]]) -> tuple[dict[str, list[str]], dict[str, list[str]]]:
    ## (traducidos, faltan) de los textos de sim/ que llegan a la pantalla: texto -> lugares. `ui`: los de game/.
    ok: dict[str, list[str]] = {}
    faltan: dict[str, list[str]] = {}
    for t, lugares in textos_ui("sim").items():
        if t in INTERNOS:
            continue
        if t in FRASES_ENTERAS:
            hecho = all(po.get(f) and f in ui for f in FRASES_ENTERAS[t])
        else:
            p = plantilla(t)
            hecho = bool(po.get(p))
            if hecho and "%" in p and p not in LLENA_LA_PANTALLA:
                hecho = p in ui
        (ok if hecho else faltan)[t] = lugares
    return ok, faltan
