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
}
# Frases de sim/ que traduce game/frases_sim.gd (PR #334, rama r34-cifras-pantalla) con su propia entrada en en.po. Mientras ese PR no
# esté en main se cuentan aparte para no duplicar sus msgid; cuando entre, la lista sobra (y se ignora: el archivo existe).
EN_PR_334 = {
    "Gana el Sí: %s", "Gana el No: %s", "%s: el Sí obtiene %s %%. %s", "Plebiscito: el Sí marca %s %% en las encuestas",
    "Faltan %d semanas para votar %s. Puedes hacer una acción de campaña por semana en el Congreso.",
    "La caja fiscal tiene %s puntos y esta acción pide %s.", "Ganaste la elección con %s %% de apoyo.", "Pasaste a segunda vuelta con %s %%.",
    "Perdiste la elección con %s %% de apoyo.", "Se inauguró: %s.", "Se promulga como reforma constitucional.",
    "La ley vuelve al Congreso con el impulso de las urnas.", "La medida se retira y tu capital político lo resiente.",
    "Juega antes cartas sin costo fiscal o que recauden, o espera a que la caja se recupere.", "Primera ley aprobada en el Congreso.",
    "Un partido aliado rompió con tu gobierno.", "Escándalo ministerial.", "Cumpliste una meta interna.",
    "Espera a tener más capital político y cohesión: el apoyo del Congreso sube con ambos.",
    "Prueba con urgencia %s (%d %% de aprobación estimada).", "Consecuencia: «%s»", "Consecuencia de tu decisión", "%s rompe con tu gobierno",
    "%s amenaza con irse", "Cumpliste la obra prometida a %s", "%s recuerda una promesa rota",
    "%s deja tu coalición: pierdes sus votos en el Congreso y su rencor pesará en las votaciones. Podrás reconciliarte más adelante en la Coalición.",
    "%s te da %d semanas para responder en la Coalición: ceder, negociar o no ceder. Si no se calman, se van.",
    "La obra en %s partió y la bancada lo agradece.", "La caja no alcanzó para la obra en %s. La bancada no lo olvidará en la próxima votación.",
    "Cumplió con %s. Así se puede conversar.", "Nos prometió una obra en %s y no cumplió. Lo vamos a recordar.",
    "Nos vamos. Nadie nos escuchó en este gobierno.", "El gobierno se aleja de lo que prometimos juntos. Así no podemos seguir.",
    "Le pedimos cargos en el gabinete y en las regiones y no llegan. Esto tiene plazo.", "Nuestra gente está molesta. Si no hay gestos, nos vamos.",
    # el Corrector de realismo (sim/motor_legal.gd › corregir) en trozos: FrasesSim traduce la frase entera
    "La meta pide %s y la capacidad actual es ~%s. ", "Te ofrezco construirla por tramos: el primero cubre el %d %%.",
    "Te propongo una versión viable (%d %% de la meta).", " Te propongo una versión viable: el %d %% de la carta, lo que la caja alcanza a pagar.",
}
_PREFIJO = re.compile(r"(\s|: |de |«)$")  # «Alcaldía de » + nombre, «facultad: » + título: sim/ completa el texto


def plantilla(t: str) -> str:
    ## La plantilla con que se traduce un texto de sim/: el texto si tiene marcas, «texto%s» si es un prefijo que sim/ completa.
    return t + "%s" if "%" not in t and _PREFIJO.search(t) else t


def sim(textos_ui, po: dict[str, str], ui: dict[str, list[str]]) -> tuple[dict[str, list[str]], dict[str, list[str]], int]:
    ## (traducidos, faltan, en el PR #334) de los textos de sim/ que llegan a la pantalla: texto -> lugares. `ui`: los de game/.
    con_334 = (RAIZ / "game/frases_sim.gd").exists()
    ok: dict[str, list[str]] = {}
    faltan: dict[str, list[str]] = {}
    pr = 0
    for t, lugares in textos_ui("sim").items():
        if t in INTERNOS:
            continue
        if t in EN_PR_334 and not con_334:
            pr += 1
            continue
        p = plantilla(t)
        hecho = bool(po.get(p))
        if hecho and "%" in p:
            hecho = p in ui
        (ok if hecho else faltan)[t] = lugares
    return ok, faltan, pr
