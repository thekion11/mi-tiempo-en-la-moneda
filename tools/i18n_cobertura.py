#!/usr/bin/env python3
"""Cobertura de la traducción al inglés (interfaz y datos).

Interfaz: extrae de game/**/*.gd los literales que llegan a la pantalla (mismo criterio amplio que tools/textos_ui.py,
más los que ya van dentro de tr()/Idioma.t()) y los compara con el catálogo gettext game/i18n/en.po (msgid = español).
Datos: compara los campos de texto de data/*.json listados en FUENTES con la capa paralela data/i18n/en/<archivo>.json
(por id y campo). También revisa que cada traducción conserve los marcadores de formato (%s, %d, %.1f…) y las
etiquetas BBCode del original, y avisa de traducciones viejas (el español cambió desde que se tradujo: --sellar).

Uso:
  python3 tools/i18n_cobertura.py                 # resumen por archivo
  python3 tools/i18n_cobertura.py --faltan        # además, cada clave que falta (interfaz y datos)
  python3 tools/i18n_cobertura.py --faltan game/pantallas/pantalla_fin.gd
  python3 tools/i18n_cobertura.py --pot salida.po # escribe las claves de la interfaz que faltan como plantilla .po
  python3 tools/i18n_cobertura.py --sellar        # guarda la huella del español traducido (data/i18n/en/_origen.json)
  python3 tools/i18n_cobertura.py --verificar     # sale con 1 si hay marcadores rotos, claves duplicadas en en.po o rutas de datos sin origen (--estricto es lo mismo)
"""
import hashlib
import json
import pathlib
import re
import sys

from i18n_textos import BBCODE, CLAVE_INTERNA, LITERAL, MARCAS, NO_UI, desescapar, es_texto, sin_comentario

RAIZ = pathlib.Path(__file__).resolve().parent.parent
PO = RAIZ / "game" / "i18n" / "en.po"
CAPA = RAIZ / "data" / "i18n" / "en"
ORIGEN = CAPA / "_origen.json"

# Datos traducibles: archivo de data/ -> (ruta de la lista, campo id, patrones de campo). Un patrón usa «*» para cualquier
# índice de lista o clave de diccionario. Con id "" las claves son rutas desde la raíz.
FUENTES = {
    "cartas.json": ("", "id", ["titulo", "sabor", "diferido.texto", "dato_real"]),
    "cartas_curadas.json": ("", "id", ["titulo", "sabor", "diferido.texto", "dato_real", "castigo.texto"]),
    "eventos.json": ("", "id", ["titulo", "descripcion", "opciones.*.texto", "opciones.*.diferido.texto", "votacion.nota"]),
    "juego_eventos_reales.json": ("", "id", ["titulo", "descripcion", "opciones.*.texto", "opciones.*.diferido.texto"]),
    "elenco_ampliado.json": ("personajes", "id", ["rol", "lineas.*.*", "agenda.*.texto", "rasgo", "frase"]),
    "lineas_personajes.json": ("", "", ["**"]),
    "desenlaces.json": ("", "", ["**"]),
    "metas.json": ("", "id", ["nombre", "descripcion", "sector_nombre"]),
    "ministros.json": ("", "id", ["alias", "cartera", "rasgo", "frase", "bio", "voz.muletillas.*"]),
    "asesores.json": ("", "id", ["nombre", "perfil", "historia", "consejos.*", "roce.linea", "voz.muletillas.*"]),
    "subsidios.json": ("", "id", ["nombre", "base_legal"]),
    "ideologia.json": ("", "", ["preguntas.*.texto", "preguntas.*.opciones.*.etiqueta", "banco.*.texto", "banco.*.opciones.*.etiqueta", "perfiles.*.nombre", "perfiles.*.descripcion"]),
    "propuestas.json": ("", "id", ["titulo", "variantes.*.nombre", "variantes.*.corrector_texto", "variantes.*.antes.corrector_texto"]),
    "prensa.json": ("", "", ["**"]), "medios_accion.json": ("", "", ["**"]),
    "carrera_vida.json": ("", "", ["origenes.*.nombre", "origenes.*.texto", "instituciones.*.nombre", "carreras.*.nombre", "pagos.*.nombre", "pagos.*.texto", "trabajos.*.nombre", "focos.*.nombre",
                                   "focos.*.texto", "focos_cargo.*.*.nombre", "focos_cargo.*.*.texto", "cargos.*.nombre", "cargos.*.requisitos", "campana.acciones.*.nombre",
                                   "campana.acciones.*.texto", "eventos.*.titulo", "eventos.*.texto", "eventos.*.opciones.*.texto", "eventos.*.opciones.*.cronica", "razones.*",
                                   "contactos.tipos.*.nombre", "contactos.tipos.*.texto", "congreso.comisiones.*.nombre", "congreso.comisiones.*.texto", "congreso.votaciones.*.titulo",
                                   "congreso.votaciones.*.texto", "gobierno_regional.proyectos.*.nombre", "gobierno_regional.proyectos.*.texto", "gobierno.carteras.*.nombre",
                                   "gobierno.interpelacion.opciones.*.nombre", "gobierno.interpelacion.opciones.*.texto", "adp.servicios.*.nombre", "sectores.*", "ascensos.nombres.*.*",
                                   "empresa.niveles.*.nombre", "partido_interno.cargos.*.nombre", "partido_propio.orientaciones.*.nombre", "partido_propio.requisitos", "partido_propio.foco.nombre",
                                   "partido_propio.foco.texto", "logros.*.nombre", "logros.*.texto", "epilogo.destinos.*.titulo", "epilogo.destinos.*.texto", "herencia.papeles.*",
                                   "herencia.esqueletos.*.nombre", "herencia.esqueletos.*.titulo", "herencia.esqueletos.*.descripcion"]),
    # §R24 «Carrera desde el liceo»: textos del liceo (las claves de «textos» llevan puntos: la capa de datos las busca enteras)
    "carrera_liceo.json": ("", "", ["infancia.*.titulo", "infancia.*.texto", "infancia.*.opciones.*.texto", "infancia.*.opciones.*.cronica", "focos.*.nombre",
                                    "focos.*.texto", "eventos.*.titulo", "eventos.*.texto", "eventos.*.opciones.*.texto", "eventos.*.opciones.*.cronica",
                                    "lecturas.*.titulo", "lecturas.*.texto", "preguntas.*.pregunta", "preguntas.*.opciones.*", "preguntas.*.explica", "textos.*",
                                    "razones.*", "logros.*.nombre", "logros.*.texto"]),
    "leyes.json": ("", "", ["reforma_reeleccion.versiones.*.nombre", "encargos_ministros.por_ministerio.*.titulo", "encargos_ministros.por_ministerio.*.texto", "encargos_ministros.estilos.*.texto", "reforma_reeleccion.versiones.*.texto", "afiliacion.opciones.*.nombre", "afiliacion.opciones.*.descripcion", "afiliacion.opciones.*.pros.*", "afiliacion.opciones.*.contras.*", "dificultad.niveles.*.nombre",
                            "dificultad.niveles.*.descripcion", "habilidades.opciones.*.nombre", "habilidades.opciones.*.descripcion",
                            "partida_corta.nombre_corta", "partida_corta.nombre_completa", "partida_corta.descripcion_corta",
                            "partida_corta.descripcion_completa", "logros.catalogo.*.nombre", "logros.catalogo.*.texto",
                            "finales.lista.*.titulo", "finales.lista.*.texto", "tipos_ley.*.nombre",
                            "balas_plata.catalogo.*.titulo", "balas_plata.catalogo.*.texto", "balas_plata.catalogo.*.requiere.*.falla",
                            "balas_plata.catalogo.*.requiere.*.alternativa", "balas_plata.catalogo.*.riesgo.texto",
                            "puntos_habilidad.nodos.*.nombre", "puntos_habilidad.nodos.*.texto", "puntos_habilidad.nodos.*.poder.nombre", "puntos_habilidad.nodos.*.poder.texto", "puntos_habilidad.oculta.pista", "puntos_habilidad.oculta.titulo_aviso", "puntos_habilidad.oculta.texto_aviso",
                            "actores.consecuencias.por_actor.*.texto_aliado", "actores.consecuencias.por_actor.*.texto_hostil",
                            "indices_sociales.nucleo.*.nombre", "indices_sociales.nucleo.*.unidad", "indices_sociales.indices.*.nombre", "indices_sociales.indices.*.unidad",
                            "indices_sociales.panel.*.nombre", "indices_sociales.panel.*.texto", "vitrina.areas.*.nombre", "vitrina.areas.*.logros", "vitrina.nivel.tramos.*.nombre", "vitrina.temporadas.tramos.*.*.titulo", "vitrina.temporadas.tramos.*.*.texto",
                            "vitrina.subida.textos.*.titulo", "vitrina.subida.textos.*.texto", "vitrina.sin_inversion.textos.*.titulo", "vitrina.sin_inversion.textos.*.texto", "vitrina.sede.tipos.*.nombre", "vitrina.sede.tipos.*.texto", "vitrina.sede.tipos.*.gana_texto.titulo", "vitrina.sede.tipos.*.gana_texto.texto", "vitrina.sede.preguntas.*", "vitrina.sede.carpeta.*.opciones.*.nombre", "vitrina.sede.textos.*", "vitrina.sede.legado.*", "economia.titulo_informe", "economia.texto_ilustrativo", "economia.texto_motivo", "economia.texto_motivo_fiscal", "economia.grupos.*.nombre", "economia.textos_estado.*", "economia.indicadores.*.nombre", "economia.indicadores.*.unidad",
                            "economia.indicadores.*.sectores.titulo", "economia.indicadores.*.sectores.texto_fuente", "economia.indicadores.*.sectores.partes.*.nombre", "economia.comunicados.*.*",
                            "economia.informe_real.escenarios.*.nombre", "economia.informe_real.escenarios.*.texto", "economia.informe_real.riesgos.textos.*", "economia.informe_real.resumen.*.titulo", "economia.informe_real.resumen.fiscal.texto",
                            "economia.informe_real.resumen.temas.*.titulo", "economia.informe_real.resumen.temas.*.textos.*", "economia.informe_real.resumen.politica.*.*",
                            "sucesion.textos.*", "veto.mociones.*.titulo", "veto.mociones.*.detalle", "veto.mociones.*.parcial.texto", "veto.mociones.*.aditivo.texto", "veto.mociones.*.diferido.texto", "veto.mociones.*.variantes.*.titulo", "veto.mociones.*.variantes.*.detalle", "veto.mociones.*.variantes.*.parcial", "veto.mociones.*.variantes.*.aditivo",
                            "plebiscito.tipos.*.titulo", "plebiscito.acciones.*.titulo", "plebiscito.acciones.*.detalle", "plebiscito.texto_motivo", "medios_accion.*.texto_motivo", "medios_accion.filtracion.texto_revelado", "medios_accion.avisaje.escrutinio.texto_motivo",
                            "bancadas.texto_motivo", "redes.plantillas.*.texto", "bancadas.ofertas.*.titulo", "bancadas.ofertas.*.detalle",
                            "tabla_congreso.comisiones.*.nombre", "expresidente.destinos.*.nombre", "expresidente.destinos.*.texto", "expresidente.titulos.*", "expresidente.lineas.*", "expresidente.noticias.*.*", "tabla_congreso.texto_archivo", "foco_semana.texto_motivo", "agenda.urgencias.*.nombre",
                            "sala_crisis.personas.*.cargo", "sala_crisis.personas.*.antes.*.cargo", "sala_crisis.gob_antes.*.cargo", "sala_crisis.tipos.*.titulo", "sala_crisis.tipos.*.descripcion",
                            "sala_crisis.tipos.*.inspirado", "sala_crisis.tipos.*.nombre", "sala_crisis.tipos.*.etapas.*.texto",
                            "sala_crisis.tipos.*.etapas.*.opciones.*.texto", "sala_crisis.tipos.*.etapas.*.opciones.*.detalle", "sala_crisis.tipos.*.textos_balance.*",
                            "sala_crisis.tipos.*.etapas.*.opciones.*.reaccion.texto", "sala_crisis.textos_balance.*", "sala_crisis.sin_respuesta",
                            "exterior.vecinos.*.lideres.*.cargo", "exterior.incidentes.lista.*.*.titulo", "exterior.incidentes.lista.*.*.descripcion",
                            "exterior.texto_motivo", "exterior.textos.niveles.*", "exterior.textos.gestos.*", "exterior.textos.gestos_desc.*",
                            "exterior.textos.opciones.*", "exterior.textos.cumbres.*.nombre", "exterior.textos.cumbres.*.descripcion",
                            "exterior.textos.cumbre_opciones.*", "exterior.textos.tratados.*.nombre", "exterior.textos.tratados.*.descripcion",
                            "exterior.textos.tipos_tratado.*", "exterior.textos.posturas.*", "exterior.textos.posturas_desc.*",
                            "exterior.textos.lineas.*.*.*", "exterior.textos.resultado_ronda.*",
                            "ley_presupuestos.titulo_evento", "ley_presupuestos.texto_evento", "ley_presupuestos.orientaciones.*.nombre",
                            "ley_presupuestos.orientaciones.*.texto", "ley_presupuestos.meta_balance.texto_motivo", "ley_presupuestos.debate.partidas.*.nombre",
                            "ley_presupuestos.debate.demandas.*.texto", "ley_presupuestos.debate.demandas.*.titular",
                            "instituciones.reformas.*.nombre", "instituciones.reformas.*.descripcion", "instituciones.reformas.*.regla_texto",
                            "tecnologias.catalogo.*.nombre", "tecnologias.catalogo.*.texto", "hoja_de_ruta.nombre", "hoja_de_ruta.texto_motivo", "hoja_de_ruta.caminos.*.nombre", "hoja_de_ruta.caminos.*.lema", "hoja_de_ruta.caminos.*.gana", "hoja_de_ruta.caminos.*.cuesta", "hoja_de_ruta.pasos.*.nombre", "hoja_de_ruta.pasos.*.texto", "hoja_de_ruta.pasos.*.titular", "sistemas_r8.combos.lista.*.nombre", "sistemas_r8.combos.texto_castigo",
                            "sistemas_r8.tc.texto_motivo", "sistemas_r8.vecinos.texto_motivo", "sistemas_r8.metas.excluyentes.*.texto", "reglas_vigentes.texto_motivo", "instituciones.jefaturas.cargos.*.cargo", "instituciones.jefaturas.cargos.*.cargo_f",
                            "instituciones.jefaturas.perfiles.*.nombre", "autoridades_estado.voz_nombrado.frases.*", "autoridades_estado.voz_nombrado.reaccion.*",
                            "desafio_semanal.modificadores.*.nombre", "desafio_semanal.modificadores.*.descripcion",
                            "compartir_final.diario", "compartir_final.titulares.*.*",
                            "empresas_estado.episodios.tipos.*.titulo", "empresas_estado.episodios.tipos.*.texto",
                            "empresas_estado.episodios.tipos.*.opciones.*.nombre", "empresas_estado.episodios.tipos.*.opciones.*.texto",
                            "empresas_estado.episodios.tipos.*.ignorar.texto",
                            "modo_historia.calificaciones.*.nombre", "modo_historia.caido.nombre", "modo_historia.escenarios.*.nombre",
                            "modo_historia.escenarios.*.resumen", "modo_historia.escenarios.*.contexto",
                            "modo_historia.escenarios.*.objetivos.*.texto", "modo_historia.escenarios.*.objetivos.*.pista",
                            "legado_carrera.tramos.*.nombre", "legado_carrera.caido.nombre", "legado_carrera.niveles.*.nombre", "legado_gobierno.texto_motivo",
                            "personaje.estilos.*.reaccion",
                            # §R9: campaña activa, campaña que importa y debates (antes salían en español jugando en inglés)
                            "campana_activa.spot.*.*.nombre", "campana_activa.spot.publicos.*.descripcion",
                            "oposicion_activa.posturas.*.nombre", "oposicion_activa.posturas.*.descripcion", "oposicion_activa.duraciones.*.nombre",
                            "oposicion_activa.comisiones.*.nombre", "oposicion_activa.comisiones.*.descripcion", "oposicion_activa.mesa.opciones.*.nombre",
                            "oposicion_activa.criticar.temas.*.nombre", "oposicion_activa.bancada.*.nombre", "oposicion_activa.bancada.*.descripcion",
                            "oposicion_ofensiva.fiscalizar.temas.*.nombre", "oposicion_ofensiva.fiscalizar.temas.*.descripcion",
                            "oposicion_ofensiva.investigadora.nombre", "oposicion_ofensiva.investigadora.descripcion", "oposicion_ofensiva.interpelacion.nombre",
                            "oposicion_ofensiva.interpelacion.descripcion", "oposicion_ofensiva.acusacion.nombre", "oposicion_ofensiva.acusacion.descripcion",
                            "oposicion_ofensiva.ley_alternativa.temas.*.nombre", "oposicion_ofensiva.ley_alternativa.temas.*.descripcion",
                            "oposicion_ofensiva.alianza.opciones.*.nombre", "oposicion_ofensiva.alianza.opciones.*.descripcion",
                            "entrevistas_campana.medios.*.titulo", "entrevistas_campana.temas.*.pregunta", "entrevistas_campana.temas.*.opciones.*.texto",
                            "campana_activa.terreno.*.nombre", "campana_activa.terreno.*.descripcion", "campana_r9.rivales.*.cargo", "campana_r9.rivales.*.perfil", "campana_r9.eventos.*.titulo", "campana_r9.eventos.*.descripcion",
                            "campana_r9.eventos.*.opciones.*.texto", "cadena_debates.sectores.nombres.*", "cadena_debates.cadena.texto_motivo",
                            "cadena_debates.cadena.motivos.*.titulo", "cadena_debates.cadena.motivos.*.descripcion", "cadena_debates.cadena.temas.*.texto",
                            "cadena_debates.cadena.temas.*.detalle", "cadena_debates.cadena.temas.*.ref", "cadena_debates.cadena.tonos.*.texto",
                            "cadena_debates.cadena.tonos.*.detalle", "cadena_debates.cadena.cierres.*.texto", "cadena_debates.cadena.cierres.*.detalle",
                            "cadena_debates.cadena.aviso_despacho", "cadena_debates.debate.rival_campana.cargo", "cadena_debates.debate.pistas.*",
                            "cadena_debates.debate.texto_motivo", "cadena_debates.debate.tonos.*.texto", "cadena_debates.debate.resultados.*.texto",
                            "cadena_debates.debate.motivos.*.titulo", "cadena_debates.debate.motivos.*.descripcion", "cadena_debates.debate.temas.*.texto",
                            "cadena_debates.debate.temas.*.pregunta", "cadena_debates.debate.temas.*.lineas.*.*", "cadena_debates.debate.temas.*.respuestas.*",
                            "cadena_debates.debate.reacciones.publico.*", "exigencia.choques.lista.*.titulo", "exigencia.choques.lista.*.texto", "exigencia.fiscal.recorte.titulo",
                            "exigencia.fiscal.recorte.texto", "exigencia.fiscal.crisis_deuda.titulo", "exigencia.fiscal.crisis_deuda.texto",
                            "exigencia.fiscal.ahorro.texto_motivo", "legado.gradual.titulo_aviso", "legado.gradual.texto_aviso",
                            "sala_crisis.resultado.texto_motivo", "ley_presupuestos.rechazo.texto_motivo", "agenda.texto_premio",
                            "primarias_partido.retadores.*.perfil", "promesas_ambicion.niveles.*.nombre", "promesas_ambicion.niveles.*.descripcion",  # §R13: retadores de las primarias internas
                            "legado_gobierno.sellos.lista.*.nombre", "legado_gobierno.sellos.lista.*.texto", "legado_gobierno.memoria_actores.texto_motivo",  # §R15: sellos del legado y la memoria de aliados y enemigos
                            "legado_informe.estado.*.nombre", "legado_informe.estado.*.unidad", "legado_informe.areas.*.nombre", "legado_informe.areas.*.texto", "instituciones.quina.candidatos.*.cargo", "instituciones.quina.candidatos.*.frase", "instituciones.quina.candidatos.*.sombra", "instituciones.quina.gestiones.*.titulo", "instituciones.quina.gestiones.*.detalle", "instituciones.quina.gestiones.*.ofertas.*.titulo", "instituciones.quina.reaccion_un_voto.*.texto", "instituciones.quina.eventos.*.titulo", "instituciones.quina.eventos.*.texto", "instituciones.quina.eventos.*.texto_obra", "instituciones.quina.eventos.*.opciones.*.texto", "instituciones.quina.textos.*", "instituciones.quina.textos.*.*", "instituciones.tc_sillas.opciones_presidente.*.titulo", "instituciones.tc_sillas.opciones_presidente.*.detalle", "instituciones.tc_sillas.textos.*", "instituciones.tc_sillas.textos.*.*", "instituciones.toma_razon.evento.titulo", "instituciones.toma_razon.evento.texto", "instituciones.toma_razon.evento.texto_constitucional", "instituciones.toma_razon.evento.opciones.*", "instituciones.toma_razon.textos.*", "instituciones.nuevas.eventos.*.titulo", "instituciones.nuevas.eventos.*.texto", "instituciones.nuevas.eventos.*.opciones.*.texto", "instituciones.nuevas.eventos.*.opciones.*.antes.texto", "instituciones.nuevas.aviso_panel_texto", "empresas_estado.rebaja.texto_pone", "empresas_estado.rebaja.texto_quita", "empresas_estado.rebaja.tipos.*.nombre", "empresas_estado.rebaja.tipos.*.texto", "instituciones.nuevas.eventos.*.fallos.*.*.titulo", "instituciones.nuevas.eventos.*.fallos.*.*.texto"]),  # informe del legado
    # r12: identidad de las empresas del Estado (solo presentación; gerencias ficticias).
    "empresas_perfil.json": ("", "", ["empresas.*.corto", "empresas.*.que_hace", "empresas.*.dato", "sectores.*.que_hace", "perfiles.*.titulo", "perfiles.*.cv"]),
    "inauguraciones.json": ("", "", ["familias.*.nombre", "familias.*.boton", "familias.*.corto", "familias.*.tomas.*.texto", "familias.*.tomas.*.sin_estaciones", "remates.*"]),  # inauguraciones con detalle (solo presentación)
    # r8: voz escrita (piezas por registro; las claves del generador que buscan palabras en los datos en español no se traducen),
    # figuras con cara fuera del elenco y autoridades regionales ficticias.
    "voces_escritas.json": ("", "", ["nucleos.*.*.*.*", "tuteo.*.*.*", "contexto.*.*.*", "oficios.*.*", "humor.*.*", "estilo_animo.*.*.*", "respuestas.*.*.*", "generador.familias.*.aperturas.*", "generador.familias.*.cierres.*", "generador.temas_ministerio.*.*", "generador.casa_ministerio.*", "generador.temas_grupo.*.*", "generador.casa_grupo.*", "generador.vocativo.*", "generador.muletillas_neutras.*.1", "generador.muletillas_tu.*.1", "generador.origen.*", "generador.origenes.*.1", "perfiles.*.temas.*", "perfiles.*.casa", "perfiles.*.aperturas.*", "perfiles.*.cierres.*", "perfiles.*.resumen"]),
    "instituciones.json": ("", "id", ["nombre", "cabeza", "como_se_nombra", "capitulo", "ley", "funciones.*"]),
    "figuras_entorno.json": ("personajes", "id", ["rol", "rasgo", "bio", "lineas.*.*", "voz.muletillas.*"]),
    "regiones_voz.json": ("", "", ["textos.temperamentos.*", "textos.cargo_gobernador", "textos.cargo_gobernadora", "textos.cargo_antes.*.gobernador", "textos.cargo_antes.*.gobernadora", "textos.cargo_alcalde", "textos.cargo_alcaldesa", "textos.pedido.*", "textos.pedido.opciones.*", "textos.protesta_gob.*", "textos.protesta_gob.opciones.*", "textos.protesta_alc.*", "textos.protesta_alc.opciones.*", "textos.apoyo.*", "textos.crisis.*.titulo", "textos.crisis.*.descripcion", "textos.crisis.*.opciones.*", "textos.nota_ui", "lineas.*.*.*", "regiones.*.obras.*", "regiones.*.identidad", "alcaldes.*.obra"]),
    # §R10: sabor de las cartas de proyectos reales, fichas de países y acuerdos, encuestadoras, y el mundo en inglés.
    "sabores_reales.json": ("", "", ["temas.*.lineas.*", "categorias.*.*", "tipos.*.*", "estado.*.*", "sectores.*.*", "modos.*.*", "etapas.*"]),
    "textos_mundo.json": ("", "", ["**"]),
    "encuestas_textos.json": ("", "", ["**"]),
    "mundo.json": ("", "", ["paises.*.nombre", "paises.*.nombre_oficial", "paises.*.continente", "paises.*.subregion", "paises.*.grupo_onu",
                            "organismos.*.nombre", "organismos.*.que_hace"]),
    "acuerdos.json": ("lista", "id", ["nombre", "tipo"]),
    "debate_memoria.json": ("", "", ["titulo", "racha.texto", "remates.*.*", "ataques.*.*", "hechos.*.preguntas.*", "hechos.*.respuestas.*", "hechos.*.porque"]),
    "indicadores_reales.json": ("", "", ["rotulo", "indicadores.*.nombre", "indicadores.*.unidad", "indicadores.*.mide", "indicadores.*.dato"]),
    "crisis_largas.json": ("", "", ["crisis.*.nombre"]),
    "eventos_crisis.json": ("", "id", ["titulo", "descripcion", "opciones.*.texto", "opciones.*.diferido.texto"]),
    "oposicion_gobierno.json": ("", "", ["acciones.*.nombre", "acciones.*.titulo.*", "acciones.*.descripcion.*", "acciones.*.linea.*", "acciones.*.opciones.*.texto", "resultados.*.titulo", "resultados.*.descripcion", "motivos.*.texto", "areas.*", "carteras.*", "niveles.*.nombre", "replicas.*.*"]),
    "indultos.json": ("", "", ["casos.*.titulo", "casos.*.lugar", "casos.*.ficha.quien", "casos.*.ficha.delito", "casos.*.ficha.pena", "casos.*.ficha.cumplido", "casos.*.ficha.regla", "casos.*.gancho", "casos.*.paginas.*", "casos.*.duda", "casos.*.opciones.*.texto", "casos.*.opciones.*.ahora", "casos.*.opciones.*.despues", "segundas.*.titulo", "segundas.*.gancho", "segundas.*.opciones.*.texto", "segundas.*.opciones.*.despues"]),
    "red_metro.json": ("", "", ["reglas.texto_motivo"]),
    "estaciones_identidad.json": ("", "", ["reglas.texto_motivo", "partes.*.nombre", "partes.*.opciones.*.nombre", "partes.*.opciones.*.detalle", "partes.*.opciones.*.nombre_calle", "partes.*.opciones.*.detalle_calle"]),
    "imprevistos_obra.json": ("", "", ["reglas.texto_motivo", "reglas.texto_marca", "reglas.sin_respuesta", "casos.*.titulo", "casos.*.texto", "casos.*.opciones.*.texto", "casos.*.opciones.*.bien", "casos.*.opciones.*.mal", "casos.*.opciones.*.marca"]),
    "dias_red.json": ("", "", ["reglas.texto_motivo", "reglas.sin_respuesta.mal", "dias.*.titulo", "dias.*.texto", "dias.*.opciones.*.texto", "dias.*.opciones.*.bien", "dias.*.opciones.*.mal"]),
    "voz_ciudadana.json": ("", "", [f"{g}.*.{c}" for g in ("concretas", "nombres", "ambiguas") for c in ("firma", "texto", "cumplido", "lugar", "fondo", "opciones.*.texto", "opciones.*.propone", "opciones.*.remate")] + ["contingencias.*.titulo", "contingencias.*.pregunta", "contingencias.*.posturas.*.texto"]),
    "lineas_libres.json": ("", "", ["modos.*.nombre", "modos.*.obra", "textos.*", "ritmos.*.nombre", "reto.reglas.*.nombre", "referencias.*.nombre", "decisiones.lista.*.titulo", "decisiones.lista.*.texto",
                                    "decisiones.lista.*.opciones.*.texto", "decisiones.lista.*.opciones.*.nota", "decisiones.lista.*.opciones.*.ventaja", "decisiones.lista.*.opciones.*.corto"]),  # construcción libre de líneas
    "campana_mazo.json": ("eventos", "id", ["titulo", "descripcion", "opciones.*.texto"]),
    # §R15: versiones alternativas de los eventos fijos de la campaña
    "campana_variantes.json": ("variantes", "id", ["titulo", "descripcion", "opciones.*.texto"]),
}
# Épocas históricas (data/epocas/): las mide tools/i18n_epocas.py con rutas estables por id (todos los textos visibles: cartas, eventos,
# ramas, medidor, finales, legitimidad, cáscara, figuras y fuentes); aquí solo se suman al resumen y a --verificar y --sellar.
import i18n_epocas  # noqa: E402  (tools/ está en sys.path al correr la herramienta)
import i18n_resto  # noqa: E402  (29-dic-2026: rutas de leyes.json y vecinos.json que no se medían, y las frases que arma sim/)
FUENTES["leyes.json"] = (FUENTES["leyes.json"][0], FUENTES["leyes.json"][1], FUENTES["leyes.json"][2] + i18n_resto.LEYES)
FUENTES.update(i18n_resto.FUENTES)
for _a, _r in i18n_resto.MAS.items():
    FUENTES[_a] = (FUENTES[_a][0], FUENTES[_a][1], FUENTES[_a][2] + _r)
IGNORAR = {"game/componentes/rostro_rasgos.gd", "game/traduccion_plantillas.gd"}  # tablas de palabras clave que se buscan en las biografías en español
PLANTILLAS = {"Inaugurar: ", "Acelerar: ", "Relicitar: ", "Ampliar: ", "Conservar: "}  # prefijos de tools/generar_cartas.py (data/i18n/en/plantillas.json)

def textos_ui(carpeta: str = "game") -> dict[str, list[str]]:
    ## Texto -> lugares («archivo:línea») donde aparece.
    res: dict[str, list[str]] = {}
    for ruta in sorted((RAIZ / carpeta).rglob("*.gd")):
        rel = str(ruta.relative_to(RAIZ))
        if rel in IGNORAR:
            continue
        for n, linea in enumerate(ruta.read_text(encoding="utf-8").splitlines(), 1):
            codigo = sin_comentario(linea)
            if "# i18n: no" in linea or not codigo.strip() or codigo.lstrip().startswith(("const ARCHIVOS", "class_name", "extends", "signal")):
                continue
            for m in LITERAL.finditer(codigo):
                if m.group(1):  # &"StringName" o ^"NodePath"
                    continue
                t = desescapar(m.group(2))
                antes, despues = codigo[: m.start()], codigo[m.end():]
                if re.search(r"\b(tr|Idioma\.t)\(\s*$", antes) and re.match(r"\s*\)", despues) and re.search(r"[A-Za-zÁÉÍÓÚÑáéíóúñ]", t):
                    res.setdefault(t, []).append(f"{rel}:{n}")  # ya va dentro de tr(): es texto de pantalla
                    continue
                if not es_texto(t) or re.match(r"\s*:(?!=)", despues) and not re.search(r"\?\s*$", antes):  # clave de diccionario o rama de match
                    continue
                if NO_UI.search(antes) and not re.search(r"\b(tr|t|atr)\(\s*$", antes):
                    continue
                if CLAVE_INTERNA.search(antes) or re.search(r"(==|!=|\bin)\s*$", antes) or re.search(r"\.name\s*=\s*$", antes):
                    continue
                res.setdefault(t, []).append(f"{rel}:{n}")
    return res


def leer_po(ruta: pathlib.Path = PO) -> tuple[dict[str, str], list[str]]:
    ## msgid -> msgstr del catálogo; también la lista de msgid repetidos. Una entrada con msgctxt (el mismo español con
    ## otro sentido, p. ej. «Presidencia de la República» bajo la firma) queda como «contexto\x04msgid», como en gettext.
    pares: dict[str, str] = {}
    repetidos: list[str] = []
    if not ruta.exists():
        return pares, repetidos
    actual, campo, buf = {}, None, ""

    def cerrar() -> None:
        if campo:
            actual[campo] = buf

    def guardar() -> None:
        if actual.get("msgid"):
            clave = (actual["msgctxt"] + "\x04" if actual.get("msgctxt") else "") + actual["msgid"]
            if clave in pares:
                repetidos.append(clave)
            pares[clave] = actual.get("msgstr", "")

    for linea in ruta.read_text(encoding="utf-8").splitlines() + [""]:
        s = linea.strip()
        if s.startswith(("msgctxt ", "msgid ", "msgstr ")):
            cerrar()
            if s.startswith(("msgctxt ", "msgid ")) and "msgid" in actual:
                guardar()
                actual = {}
            campo, buf = s.split(" ", 1)[0], desescapar(s.split(" ", 1)[1][1:-1])
        elif s.startswith('"') and campo:
            buf += desescapar(s[1:-1])
        elif not s:
            cerrar()
            campo = None
            guardar()
            actual = {}
    return pares, repetidos


def escapar_po(t: str) -> str:
    return t.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")


def escribir_po(pares: dict[str, str], ruta: pathlib.Path = PO, lugares: dict[str, list[str]] | None = None) -> None:
    ## Escribe el catálogo ordenado (con «#: archivo:línea» del primer lugar si se conoce).
    lineas = [
        "# Mis Años en La Moneda: textos de la interfaz en inglés (msgid = texto original en español).",
        "# Cobertura y claves faltantes: python3 tools/i18n_cobertura.py --faltan",
        'msgid ""', 'msgstr ""', '"Content-Type: text/plain; charset=UTF-8\\n"', '"Language: en\\n"', "",
    ]
    for k in sorted(pares, key=lambda x: ((lugares or {}).get(x, ["~"])[0], x)):
        if lugares and k in lugares:
            lineas.append("#: " + lugares[k][0])
        lineas += [f'msgid "{escapar_po(k)}"', f'msgstr "{escapar_po(pares[k])}"', ""]
    ruta.write_text("\n".join(lineas), encoding="utf-8")


NO_TEXTO = {"nota", "citar", "unidades", "id", "tipo", "grupo"}  # claves que no son texto para el jugador


def _rutas(v, patron: list[str], pref: str = ""):
    ## Recorre `v` siguiendo el patrón («*» = cualquier índice o clave, «**» = todo); entrega (ruta, texto).
    if patron == ["**"]:
        if isinstance(v, str):
            if v.strip() and pref:
                yield pref.lstrip("."), v
        elif isinstance(v, (list, dict)):
            for k, h in (enumerate(v) if isinstance(v, list) else v.items()):
                if str(k) not in NO_TEXTO:
                    yield from _rutas(h, patron, f"{pref}.{k}")
        return
    if not patron:
        if isinstance(v, str) and v.strip():
            yield pref.lstrip("."), v
        return
    p, resto = patron[0], patron[1:]
    if p == "*":
        hijos = enumerate(v) if isinstance(v, list) else (v.items() if isinstance(v, dict) else [])
        for k, h in hijos:
            yield from _rutas(h, resto, f"{pref}.{k}")
    elif isinstance(v, dict) and p in v:
        yield from _rutas(v[p], resto, f"{pref}.{p}")
    elif isinstance(v, list) and p.isdigit() and int(p) < len(v):
        yield from _rutas(v[int(p)], resto, f"{pref}.{p}")


def textos_datos(archivo: str) -> dict[str, dict[str, str]]:
    ## id (o "" en modo ruta) -> {campo: texto en español}.
    lista, clave, patrones = FUENTES[archivo]
    raiz = json.loads((RAIZ / "data" / archivo).read_text(encoding="utf-8"))
    res: dict[str, dict[str, str]] = {}
    if clave == "":
        for pat in patrones:
            for r, t in _rutas(raiz, pat.split(".")):
                res.setdefault("", {})[r] = t
        return res
    items = raiz
    for p in filter(None, lista.split(".")):
        items = items[p]
    for it in items:
        for pat in patrones:
            for r, t in _rutas(it, pat.split(".")):
                res.setdefault(str(it[clave]), {})[r] = t
    return res


def capa(archivo: str) -> dict:
    ## La capa de un archivo de data/: la suya (épocas: plana, epocas_colonia.json) más las que la continúan con el mismo «archivo»
    ## (leyes_resto.json sigue a leyes.json: textos agregados sin tocar la capa grande, que otras ramas también editan).
    ruta = CAPA / archivo.replace("/", "_")
    c = json.loads(ruta.read_text(encoding="utf-8")) if ruta.exists() else {"textos": {}}
    for extra in sorted(CAPA.glob(ruta.stem + "_*.json")):
        x = json.loads(extra.read_text(encoding="utf-8"))
        if isinstance(x, dict) and x.get("archivo") == archivo:
            for k, v in x.get("textos", {}).items():
                c["textos"][k] = {**c["textos"].get(k, {}), **v} if isinstance(v, dict) else v
    return c


def traducciones(archivo: str) -> dict[str, dict[str, str]]:
    c = capa(archivo)
    return {"": c.get("textos", {})} if FUENTES[archivo][1] == "" else c.get("textos", {})


def sin_origen(archivo: str) -> list[str]:
    ## Traducciones de la capa cuya ruta ya no existe en el JSON en español: nadie las muestra (se borró o se movió el texto).
    lista, clave, _pat = FUENTES[archivo]
    raiz = json.loads((RAIZ / "data" / archivo).read_text(encoding="utf-8"))
    es = textos_datos(archivo)
    for p in filter(None, lista.split(".")):
        raiz = raiz[p]
    por_id = {str(it[clave]): it for it in raiz} if clave else {"": raiz}
    return [f"{id_}.{campo}".lstrip(".") for id_, campos in traducciones(archivo).items() for campo in campos
            if campo not in es.get(id_, {}) and not any(_rutas(por_id.get(id_), campo.split(".")))]


LLAVES = re.compile(r"\{[a-z_0-9]+\}")


def marcas_rotas(orig: str, trad: str, datos: bool = False) -> bool:
    ## La interfaz usa marcas de formato (%s, %d…); los datos, plantillas {campo}. Ambos pueden traer BBCode.
    pares = [LLAVES, BBCODE] if datos else [MARCAS, BBCODE, LLAVES]
    return any(sorted(r.findall(orig)) != sorted(r.findall(trad)) for r in pares)


def huella(t: str) -> str:
    return hashlib.sha1(t.encode("utf-8")).hexdigest()[:10]


def main() -> int:
    args = sys.argv[1:]
    faltan = "--faltan" in args
    filtro = next((a for a in args if not a.startswith("--") and (a.endswith(".gd") or a.endswith(".json"))), "")
    ui = textos_ui()
    po, repetidos = leer_po()
    errores = 0
    por_archivo: dict[str, list[int]] = {}
    for t, lugares in ui.items():
        for archivo in {lg.rsplit(":", 1)[0] for lg in lugares}:
            par = por_archivo.setdefault(archivo, [0, 0])
            par[0] += 1
            par[1] += 1 if po.get(t) else 0
    total = len(ui)
    hechos = sum(1 for t in ui if po.get(t))
    print(f"INTERFAZ (game/): {hechos}/{total} textos distintos traducidos ({100.0 * hechos / max(1, total):.1f} %) en {PO.relative_to(RAIZ)}")
    for archivo, (n, ok) in sorted(por_archivo.items(), key=lambda x: (x[1][1] / x[1][0], x[0])):
        if (not filtro and ok < n) or filtro == archivo:
            print(f"  {ok:4d}/{n:<4d} {archivo}")
            if faltan:
                for t, lugares in sorted(ui.items()):
                    if not po.get(t) and any(lg.startswith(archivo + ":") for lg in lugares):
                        print(f"        falta: {t!r}")
    sim_ok, sim_faltan = i18n_resto.sim(textos_ui, po, ui)
    print(f"FRASES DE sim/ EN PANTALLA: {len(sim_ok)}/{len(sim_ok) + len(sim_faltan)} traducidas "
          f"({100.0 * len(sim_ok) / max(1, len(sim_ok) + len(sim_faltan)):.1f} %)")
    for t, lugares in sorted(sim_faltan.items(), key=lambda x: x[1][0]):
        if "--verificar" in args:  # una frase de sim/ que llega a la pantalla en español también falla la verificación
            print(f"  FRASE DE sim/ SIN TRADUCIR: {lugares[0]} {t!r}")
            errores += 1
        elif faltan and (not filtro or any(lg.startswith(filtro + ":") for lg in lugares)):
            print(f"        falta: {lugares[0]} {t!r}")
    for k, v in po.items():
        if v and marcas_rotas(k, v):
            print(f"  MARCAS DISTINTAS en en.po: {k!r} -> {v!r}")
            errores += 1
    for k in repetidos:
        print(f"  msgid REPETIDO en en.po: {k!r}")
        errores += 1
    origen = json.loads(ORIGEN.read_text(encoding="utf-8")) if ORIGEN.exists() else {}
    sello: dict[str, str] = {}
    print("DATOS (data/ -> data/i18n/en/):")
    for archivo in FUENTES:
        es = textos_datos(archivo)
        en = traducciones(archivo)
        n = ok = viejos = 0
        for id_, campos in es.items():
            for campo, t in campos.items():
                n += 1
                tr = en.get(id_, {}).get(campo, "")
                clave = f"{archivo}|{id_}|{campo}"
                if tr:
                    ok += 1
                    sello[clave] = huella(t)
                    if clave in origen and origen[clave] != huella(t):
                        viejos += 1
                    if marcas_rotas(t, tr, True):
                        print(f"  MARCAS DISTINTAS {archivo} {id_}.{campo}")
                        errores += 1
                elif faltan and (not filtro or filtro == archivo):
                    print(f"        falta: {archivo} {id_ or '(raíz)'} {campo}: {t[:70]!r}")
        for ruta in sin_origen(archivo):
            print(f"  SIN ORIGEN en data/{archivo}: {ruta} (bórrala o corrige la ruta)")
            errores += 1
        extra = f", {viejos} con el español cambiado (revisar y --sellar)" if viejos else ""
        print(f"  {ok:5d}/{n:<5d} {100.0 * ok / max(1, n):5.1f} %  {archivo}{extra}")
    errores += i18n_epocas.cobertura(origen, sello, faltan, huella, marcas_rotas)
    reales = json.loads((RAIZ / "data" / "cartas_reales.json").read_text(encoding="utf-8"))
    por_plantilla = sum(1 for c in reales if any(c["titulo"].startswith(p) for p in PLANTILLAS))
    propias = capa("cartas_reales.json").get("textos", {})
    print(f"  cartas_reales.json: {por_plantilla} títulos por plantilla (plantillas.json) + {len(propias)} traducidos uno a uno; "
          f"el resto son nombres propios de obras o títulos de proyectos de ley en español")
    if "--sellar" in args:
        ORIGEN.write_text(json.dumps(sello, ensure_ascii=False, indent=0, sort_keys=True), encoding="utf-8")
        print(f"sellado: {len(sello)} textos en {ORIGEN.relative_to(RAIZ)}")
    if "--pot" in args:
        salida = pathlib.Path(args[args.index("--pot") + 1])
        escribir_po({t: "" for t in ui if not po.get(t)}, salida, ui)
        print(f"plantilla con {sum(1 for t in ui if not po.get(t))} claves -> {salida}")
    return 1 if errores and {"--verificar", "--estricto"} & set(args) else 0


if __name__ == "__main__":
    sys.exit(main())
