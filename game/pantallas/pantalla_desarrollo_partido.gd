class_name PantallaDesarrolloPartido
extends Control
## Desarrollo del partido a pantalla completa (dueño, 8-dic-2026, docs/DECISIONES.md §EP): tras fundar el partido y ANTES de la
## pantalla de juego, el jugador ve la identidad de su partido, elige la directiva central, inscribe sus listas parlamentarias y
## asigna los cabezas de lista por región, y conoce a las figuras de su entorno. Solo presentación: reutiliza los sistemas que ya
## existían (motor.mod.partido de §EB y motor.mod.previa de §DZ) con sus mismas acciones y entradas del guardado; no agrega cifras.
## Los puestos que hoy existen en los datos son la directiva central (leyes.json › partido_estructura › directivas) y los cabezas de
## lista por región (› figuras). Desde §ER la pantalla ocurre en la semana del partido (semana 1 de la etapa previa, una semana antes de
## las electorales) y suma los cargos de la directiva: presidencia, secretaría general, tesorería y vocerías (› cargos, PanelCargos);
## desde §R12-estructura, como organigrama con cargos opcionales y contratación por currículum.

signal listo

const EMBLEMA := "res://game/arte/marca/emblema.png"  # ícono del 8-dic guardado como emblema decorativo (§EQ)

var motor: MotorTurno
var _aviso: Label
var _cuerpo: VBoxContainer


static func corresponde(p_motor: MotorTurno) -> bool:
	## ¿Se muestra? Solo en una partida nueva con partido estructurado y la inscripción aún abierta (semana 1 de la etapa previa).
	return p_motor != null and p_motor.estado.etapa == "previa" and p_motor.mod.partido.activa() and p_motor.mod.previa.inscripcion_abierta() and p_motor.estado.turno_actual == 1


func _ready() -> void:
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		m.add_theme_constant_override("margin_" + lado, 16)
	m.add_theme_constant_override("margin_top", roundi(maxf(28.0, Tema.margen_superior())))  # muesca o cámara
	m.add_theme_constant_override("margin_bottom", 113)  # deja libre el botón principal (mismo rectángulo que fundación y gabinete)
	add_child(m)
	var v := FilasUI.col(8)
	m.add_child(v)
	var cab := HBoxContainer.new()  # cabecera con el emblema de la banda a la derecha (dueño, 8-dic-2026, §EQ)
	var tit := FilasUI.col(2)
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_child(Tema.etiqueta(tr("SEMANA DEL PARTIDO") if motor.mod.previa.es_semana_partido() else tr("ANTES DE LA CAMPAÑA"), 10, Tema.ORO, true))
	tit.add_child(Tema.etiqueta("Arma tu partido", 24, Tema.TEXTO, true))
	cab.add_child(tit)
	if ResourceLoader.exists(EMBLEMA):
		var em := TextureRect.new()
		em.name = "Emblema"
		em.texture = Tema.textura_arte(EMBLEMA)
		em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		em.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		em.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		em.custom_minimum_size = Vector2(56, 56)
		em.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cab.add_child(em)
	v.add_child(cab)
	var intro := tr("Elige la directiva, inscribe tus listas al Congreso y pon un cabeza de lista en cada región. Todo se puede seguir ajustando en Congreso › Tu partido hasta el cierre de la inscripción.")
	if motor.mod.previa.es_semana_partido():
		intro = tr("Esta semana, antes de las semanas electorales, es solo para tu partido: arma el organigrama y contrata a tu equipo comparando currículums; se fija al cerrar la semana. ") + intro
	v.add_child(Tema.etiqueta(intro, 12, Tema.TEXTO_SUAVE))
	_aviso = Tema.etiqueta("", 12, Tema.ORO, true)
	_aviso.name = "Aviso"
	v.add_child(_aviso)
	_cuerpo = FilasUI.col(10)
	var sc := FilasUI.scroll(_cuerpo)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	_pintar()
	var ir := FilasUI.boton_pie(tr("Jugar la semana del partido") if motor.mod.previa.es_semana_partido() else tr("Ir a la etapa previa"))
	ir.name = "Continuar"
	ir.pressed.connect(func() -> void: listo.emit())
	add_child(ir)
	Movimiento.escalonar(v, 0.05, 0.05)


func _cambio(texto: String) -> void:
	_aviso.text = texto
	_pintar()


func _pintar() -> void:
	for h in _cuerpo.get_children():
		h.queue_free()
	_cuerpo.add_child(identidad(motor))
	_cuerpo.add_child(PanelCargos.crear(motor, _cambio))  # cargos de la directiva en la semana del partido (§ER)
	_cuerpo.add_child(PanelPartido.crear(motor, _cambio))  # directiva central y cabezas de lista (§EB)
	_cuerpo.add_child(PanelInscripcion.crear(motor, _cambio))  # listas parlamentarias (§DZ)
	var f := figuras(motor)
	if f != null:
		_cuerpo.add_child(f)


static func identidad(p_motor: MotorTurno) -> Control:
	## Ficha de la identidad y la línea del partido: nombre, sigla, perfil ideológico, lema, base social, bastión y habilidad.
	var p: Dictionary = p_motor.estado.partido
	var leyes := p_motor.catalogo_leyes
	var col := FilasUI.col(4)
	col.name = "Identidad"
	col.add_child(Tema.etiqueta("%s (%s)" % [String(p.get("nombre", "")), String(p.get("sigla", ""))], 16, Tema.TEXTO, true))
	col.add_child(Tema.etiqueta(Idioma.t("Línea: %s") % Idioma.t(String(p.get("perfil", ""))), 12, Tema.ORO, false, 700))
	if p.has("lema"):
		col.add_child(Tema.etiqueta("«%s»" % Idioma.t(String(p["lema"])), 11, Tema.TEXTO_SUAVE))
	var bases: Dictionary = leyes.get("personalizacion_partido", {}).get("bases", {}).get("opciones", {})
	if p.has("base_social") and bases.has(String(p["base_social"])):
		col.add_child(Tema.etiqueta(Idioma.t("Base social: %s") % String(bases[String(p["base_social"])]["nombre"]), 11, Tema.TEXTO_SUAVE))
	for r in p_motor.regiones.catalogo:
		if String(r["id"]) == String(p.get("region_bastion", "")):
			col.add_child(Tema.etiqueta(Idioma.t("Región bastión: %s") % NombreRegion.largo(String(r["nombre"])), 11, Tema.TEXTO_SUAVE))
	var hab: Dictionary = leyes.get("habilidades", {}).get("opciones", {})
	if hab.has(String(p.get("habilidad", ""))):
		col.add_child(Tema.etiqueta(Idioma.t("Tu habilidad: %s") % String(hab[String(p["habilidad"])]["nombre"]), 11, Tema.TEXTO_SUAVE))
	var caja := FilasUI.col(6)
	caja.add_child(FilasUI.titulo("Identidad y línea"))
	caja.add_child(FilasUI.tarjeta(col))
	return caja


static func figuras(p_motor: MotorTurno) -> Control:
	## Figuras ficticias del entorno de tu personaje (V3-18) con su vínculo actual; null si la partida no tiene personaje.
	var ids: Array = p_motor.mod.personaje.figuras() if p_motor.mod.personaje != null else []
	if ids.is_empty():
		return null
	var cfg: Dictionary = p_motor.catalogo_leyes["personaje"]["relaciones"]["figuras"]
	var col := FilasUI.col(6)
	col.name = "Figuras"
	col.add_child(FilasUI.titulo("Figuras de tu entorno"))
	var filas := FilasUI.col(4)
	for id in ids:
		var f: Dictionary = cfg.get(String(id), {})
		if f.is_empty():
			continue
		var et := Tema.etiqueta(Idioma.t("%s · %s · vínculo %s") % [String(f["nombre"]), String(f["papel"]), Tema.dec_signo(p_motor.mod.personaje.relacion(String(id)), 0)], 11, Tema.TEXTO_SUAVE)
		et.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		filas.add_child(FichaPersonaje.con_figura("entorno:" + String(id), et, 1))  # r7: con su cara
	col.add_child(FilasUI.tarjeta(filas))
	return col
