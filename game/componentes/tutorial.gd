class_name Tutorial
extends Control
## Tutorial de la primera partida: 6 pasos cortos de la primera semana (partido, cartas, movimientos, campaña, terminar la
## semana y la meta). Saltable. Y una ayuda el primer día de gobierno (promesas,
## delegación, internos, agenda, ahorro, crisis y caja, mundo y transporte).
## Solo se guarda una preferencia local (user://preferencias.json) para no repetirlos; Ajustes › «Repetir tutorial» la borra.

static var ruta: String = "user://preferencias.json"

const CLAVES := ["tutorial_visto", "ayuda_gobierno", GuiaLinea.CLAVE]

## Recorrido de la primera semana (ronda 9, Fondo Audiovisual, punto 7: «que alguien que nunca lo jugó entienda la primera semana
## en menos de 2 minutos»): 6 pasos, una frase corta cada uno que dice qué tocar y para qué. Antes eran 8 pasos más largos (§EP);
## lo que solo sirve al gobernar quedó en PASOS_GOBIERNO y lo de cada panel en PrimeraVez. Cada paso resalta su botón (objetivos de
## PantallaDia). Se salta con «Saltar tutorial» y se repite desde Ajustes › «Repetir tutorial». Cuenta de palabras y tiempo de
## lectura: tests/test_tutorial_primera_semana.gd (≈200 palabras por minuto).
const PASOS := [
	["1. Tu partido", "Toca Congreso para armar tu partido: cargos de la directiva, listas al Congreso y pactos."],
	["2. Juega cartas", "Toca una carta dos veces o deslízala hacia arriba. Cada carta de campaña queda como promesa para tu gobierno."],
	["3. Movimientos", "Mira el rayo: cada carta cuesta de 1 a 3 movimientos. Lo que no gastes se guarda, hasta {tope}."],
	["4. Tu campaña", "Toca Mapa › Campaña para armar tu spot de televisión y salir a terreno por región."],
	["5. Terminar semana", "Toca «Terminar semana» al acabar. Si llega una crisis con cuenta regresiva, respóndela esa misma semana: suma aprobación."],
	["6. La meta", "Mira la semana: en la {sem}.ª de campaña se vota y necesitas cerca del {umbral} %. Si ganas, nombras tu gabinete y gobiernas."],
]
const PASOS_GOBIERNO := [
	["Ya gobiernas", "Cumple tus promesas: están en Congreso y en tu mano. Lo que no cumplas pesa en tu legado."],
	["Delegación", "Suelta una carta sobre el ícono izquierdo y un ministro la ejecuta por {deleg_mov} movimiento, menos que jugarla (puede fallar). Hasta {deleg} por semana."],
	["Internos", "En Gabinete › Internos tienes movimientos propios: buscar metas, acelerar obras, reducir errores y empujar una promesa canjeando una carta."],
	["Agenda legislativa", "En Congreso presentas proyectos de ley con urgencia simple, suma o discusión inmediata, y sigues los que van en trámite."],
	["Ahorro", "Lo que no gastes se guarda para la semana siguiente, hasta {tope}. El número junto al rayo es lo que tienes hoy."],
	["Crisis y caja", "Responde las crisis con cuenta regresiva la misma semana para el bono. Vigila la caja fiscal: bajo {fiscal_critico} resta aprobación."],
	["El mundo y el transporte", "En Mapa: la vista «Mundo» (visitas de Estado y organismos) y el botón del tren (Metro, trenes y tus obras)."],
]

signal cerrado


static func abierto(capa: Node) -> bool:
	## Hay un tutorial o la ayuda del primer día de gobierno en pantalla: la cola de eventos espera (#4, #71, #72).
	return capa.get_children().any(func(c: Node) -> bool: return c is Tutorial and not c.is_queued_for_deletion() and not c.has_meta("_saliendo"))

var pasos: Array = PASOS  # PASOS o PASOS_GOBIERNO
var clave := "tutorial_visto"  # preferencia que lo marca como visto
var leyes: Dictionary = {}  # data/leyes.json: las cifras del texto salen de ahí (nunca fijas)
var umbral := 0.0  # voto para ganar en 1ª vuelta con la dificultad de la partida (UmbralEleccion); 0: el de leyes.json
var objetivos: Array = []  # un Control por paso, en el mismo orden que PASOS
var _paso: int = 0
var _marco: PanelContainer
var _titulo: Label
var _texto: Label
var _contador: Label
var _siguiente: Button
var _velo: Control  # P9: oscurece todo salvo el elemento explicado (foco con hueco)


static func _prefs() -> Dictionary:
	if not FileAccess.file_exists(ruta):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	return d if d is Dictionary else {}


static func _escribir(d: Dictionary) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))


static func prefs() -> Dictionary:
	## Preferencias locales de ayudas (también las usa Desbloqueos).
	return _prefs()


static func escribir(d: Dictionary) -> void:
	_escribir(d)


static func debe_mostrar(p_clave: String = "tutorial_visto") -> bool:
	return not bool(_prefs().get(p_clave, false))


static func marcar_visto(p_clave: String = "") -> void:
	## Sin clave marca todas las ayudas (saltarlas en pruebas o en «Partida rápida»); con clave, solo esa.
	var d := _prefs()
	for k in (CLAVES if p_clave == "" else [p_clave]):
		d[k] = true
	_escribir(d)
	if p_clave == "":
		PrimeraVez.marcar_todo()  # también la bienvenida y las ayudas de cada panel (#81, #84)


static func reiniciar() -> void:
	## Ajustes › «Repetir tutorial»: borra las claves de ayudas vistas para que vuelvan a mostrarse. Las demás preferencias quedan.
	var d := _prefs()
	for k in CLAVES:
		d.erase(k)
	d.erase(PrimeraVez.PREF)  # la bienvenida y las ayudas de cada panel vuelven a salir (#81, #84)
	_escribir(d)


var _hoja: PanelContainer  # §R9: la hoja se mueve para no tapar el elemento de cada paso


func _ready() -> void:
	set_meta("atras", _cerrar)  # botón Atrás de Android: salta el tutorial
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_velo = Control.new()
	_velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_velo.draw.connect(_dibujar_velo)
	add_child(_velo)
	_marco = PanelContainer.new()
	var sb := Tema.caja(Color(0, 0, 0, 0), 14, Tema.ORO, 3)
	_marco.add_theme_stylebox_override("panel", sb)
	_marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_marco)
	var hoja := PanelContainer.new()
	_hoja = hoja
	hoja.add_theme_stylebox_override("panel", Tema.caja(Tema.OCEANO, 22, Color("#4C84AE"), 2))
	hoja.position = Vector2(16, 120)
	hoja.custom_minimum_size = Vector2(358, 250)  # tamaño fijo: los botones no cambian de sitio entre pasos
	hoja.size = Vector2(358, 250)
	add_child(hoja)
	var v := FilasUI.col(8)
	hoja.add_child(v)
	_contador = Tema.etiqueta("", 10, Tema.ORO, true)
	_titulo = Tema.etiqueta("", 20, Tema.TEXTO, true)
	_texto = Tema.etiqueta("", 13, Tema.TEXTO_SUAVE)
	_texto.custom_minimum_size = Vector2(0, 76)
	v.add_child(_contador)
	v.add_child(_titulo)
	v.add_child(_texto)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var saltar := Tema.boton(tr("Saltar tutorial") if clave == "tutorial_visto" else tr("Saltar ayuda"), Tema.PANEL, Tema.TEXTO, 13, 48)
	saltar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	saltar.pressed.connect(_cerrar)
	_siguiente = Barras.boton_jugar()
	_siguiente.custom_minimum_size = Vector2(0, 48)
	_siguiente.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_siguiente.pressed.connect(_avanzar)
	fila.add_child(saltar)
	fila.add_child(_siguiente)
	v.add_child(fila)
	await get_tree().process_frame  # espera el layout de la pantalla de día para ubicar el marco
	await get_tree().process_frame
	_mostrar()


func _mostrar() -> void:
	var p: Array = pasos[_paso]
	_contador.text = tr("PASO %d DE %d") % [_paso + 1, pasos.size()]
	_titulo.text = String(p[0])
	_texto.text = tr(String(p[1])).format({"pa": int(leyes.get("mano", {}).get("pa_por_turno", 5)), "deleg": int(leyes.get("delegacion", {}).get("max_por_turno", 2)), "deleg_mov": int(leyes.get("delegacion", {}).get("costo_mov", 1)), "gab": int(leyes.get("gabinete", {}).get("tamano", 8)), "tope": int(leyes.get("mano", {}).get("tope_ahorro", 10)), "sem": int(leyes.get("hemiciclo", {}).get("semanas_campana", 8)), "umbral": roundi(umbral if umbral > 0.0 else float(leyes.get("hemiciclo", {}).get("umbral_victoria_presidencial", 52))), "fiscal_critico": int(leyes.get("dinamica", {}).get("fiscal_critico", 30)), "rap_ap": Tema.dec(_bono_rapidez(leyes, "aprobacion")), "rap_cap": Tema.dec(_bono_rapidez(leyes, "capital"))})
	_siguiente.text = tr("Siguiente") if _paso < pasos.size() - 1 else tr("Entendido")
	if _paso < objetivos.size() and is_instance_valid(objetivos[_paso]) and objetivos[_paso] is Control:
		var r: Rect2 = (objetivos[_paso] as Control).get_global_rect().grow(6.0)
		if Movimiento.activo() and _marco.visible and _marco.size.x > 0.0:  # el foco viaja al siguiente elemento
			var tw := _marco.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(_marco, "global_position", r.position, 0.32)
			tw.tween_property(_marco, "size", r.size, 0.32)
		else:
			_marco.size = r.size
			_marco.global_position = r.position  # global: sigue alineado aunque la pantalla esté entrando (Movimiento.entrar_pantalla)
		_marco.visible = true
		_ubicar_hoja(r)
	else:
		_marco.visible = false


func _ubicar_hoja(r: Rect2) -> void:
	## §R9: la hoja del tutorial nunca tapa lo que explica: va arriba si el elemento está abajo y abajo si está arriba; en el escritorio
	## ancho, además, del lado contrario.
	if _hoja == null:
		return
	var area := get_viewport_rect().size
	var x := 16.0
	if area.x > 900.0 and r.get_center().x < area.x * 0.5:
		x = area.x - _hoja.size.x - 16.0
	var y := 120.0
	if r.get_center().y < area.y * 0.5 or Rect2(Vector2(x, y), _hoja.size).intersects(r):
		y = maxf(120.0, minf(area.y - _hoja.size.y - 16.0, r.end.y + 16.0)) if r.end.y + 16.0 + _hoja.size.y <= area.y else maxf(16.0, r.position.y - _hoja.size.y - 16.0)
	_hoja.global_position = Vector2(x, y)


static func _bono_rapidez(leyes: Dictionary, ind: String) -> float:
	## Bono por responder rápido una crisis (leyes.json › crisis_rapidas › bono_rapidez), para el texto del paso 6.
	for e in leyes.get("crisis_rapidas", {}).get("bono_rapidez", []):
		if String(e["ind"]) == ind:
			return float(e["delta"])
	return 0.0


func _avanzar() -> void:
	if _paso >= pasos.size() - 1:
		_cerrar()
		return
	_paso += 1
	_mostrar()


func _cerrar() -> void:
	marcar_visto(clave)
	queue_free()  # antes de avisar: la cola de eventos ya no lo ve abierto (#4, #71, #72)
	cerrado.emit()


var _hueco_previo: Rect2 = Rect2()


func _process(_delta: float) -> void:
	if _velo != null and _marco != null:  # el velo solo cambia cuando el foco se mueve
		var r := Rect2(_marco.global_position, _marco.size) if _marco.visible else Rect2()
		if r != _hueco_previo:
			_hueco_previo = r
			_velo.queue_redraw()
	if _marco != null and Movimiento.activo():  # el marco dorado late
		_marco.modulate.a = 0.7 + 0.3 * sin(float(Time.get_ticks_msec()) / 180.0)


func _dibujar_velo() -> void:
	## Velo oscuro con un hueco en el elemento explicado: se ve nítido y todo lo demás queda atenuado.
	var oscuro := Color(0, 0, 0, 0.62)
	var full := Rect2(Vector2.ZERO, _velo.size)
	if _marco == null or not _marco.visible:
		_velo.draw_rect(full, oscuro)
		return
	var h := Rect2(_marco.global_position - _velo.global_position, _marco.size).intersection(full)
	_velo.draw_rect(Rect2(0, 0, full.size.x, h.position.y), oscuro)
	_velo.draw_rect(Rect2(0, h.end.y, full.size.x, full.size.y - h.end.y), oscuro)
	_velo.draw_rect(Rect2(0, h.position.y, h.position.x, h.size.y), oscuro)
	_velo.draw_rect(Rect2(h.end.x, h.position.y, full.size.x - h.end.x, h.size.y), oscuro)
