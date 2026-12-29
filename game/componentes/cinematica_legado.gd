class_name CinematicaLegado
extends Control
## Cinemática del legado (dueño, 24-dic-2026: «siento que el legado debe verse epico, con algo como una cinemtica»). Al llegar a la
## pantalla final de un gobierno, antes del balance: La Moneda al atardecer, el Chile que dejas región por región (la aprobación final
## de cada una y tus obras), tres cifras que cuentan (aprobación, leyes y obras) y el veredicto del legado. Hecha en el motor, con el arte
## propio (SiluetaMoneda, MapaChile, partículas) y los sonidos del juego; sale solo de lo que pasó en la partida (ActaLegado).
## - Despedida completa solo cuando de verdad dejas La Moneda: la bandera baja y «Dejas La Moneda». Si sigues gobernando (segundo
##   mandato) o puedes postular otra vez (reforma de reelección), es un cierre de periodo corto, sin tratarte de expresidente.
## - Tono sobrio, nunca triunfal, en un gobierno caído, en los tramos bajos y en los escenarios medidos por legitimidad (dictadura,
##   FinLegitimidad) o con final histórico: luz gris, sin fanfarria ni brillo.
## - Se salta con un toque (o Escape/Enter). Sin animaciones (Movimiento.activo) no aparece y `al_terminar` corre al instante; con
##   «Reducir movimiento» va sin partículas ni destellos.

const DURACION_COMPLETA := 9.5
const DURACION_CORTA := 6.0
const SUELO_VERTICAL := 0.4  # en vertical el suelo (y la base de La Moneda) queda a este alto de la pantalla

var acta: Dictionary = {}
var sobria: bool = false
var despedida: bool = true
var fecha: String = ""
var nombre_tramo: String = ""
var al_terminar: Callable
var _t: float = 0.0  # 0..1 avance de la secuencia
var _saliendo: bool = false
var _fondo: Control
var _mapa: MapaChile
var _cifras: Array[Label] = []
var _textos: Dictionary = {}
static var _vistas: Dictionary = {}  # partida y periodo ya mostrados en esta sesión (volver a la pantalla final no la repite)


static func una_vez(capa: Control, motor: MotorTurno) -> void:
	## La muestra la primera vez que se llega al final de este gobierno en la sesión.
	var k := "%d:%d:%s" % [motor.estado.semilla, motor.estado.ciclo, motor.estado.etapa]
	if _vistas.has(k):
		return
	_vistas[k] = true
	mostrar(capa, motor, func() -> void: pass)


static func tono_sobrio(motor: MotorTurno, p_acta: Dictionary) -> bool:
	## Sin celebración: gobierno caído, tramos bajos, escenarios de legitimidad o final histórico de la época.
	return motor.estado.etapa == "crisis" or String(p_acta.get("tramo", "")) in ["caido", "sin_huella"] or FinLegitimidad.aplica(motor) \
			or not EscenarioFinales.historico(motor).is_empty()


static func deja_la_moneda(motor: MotorTurno) -> bool:
	## true si este cierre es la despedida: no sigues gobernando ni puedes postular a la reelección.
	var e := motor.estado
	return not (e.etapa == "fin_mandato" and (motor.mandato.puede_segundo_mandato() or motor.mod.reeleccion.podra_postular()))


static func mostrar(capa: Control, motor: MotorTurno, fin: Callable, p_despedida: int = -1, p_sobria: int = -1) -> CinematicaLegado:
	## La pone sobre `capa` si hay un gobierno que cerrar y las animaciones están activas; si no, llama a `fin` al tiro.
	## `p_despedida` y `p_sobria` en 0 o 1 fuerzan el cierre corto o la despedida y el tono (solo para el video de muestra, tests/
	## captura_cinematica.gd); en -1 los decide la partida.
	var e := motor.estado
	var a := ActaLegado.armar(motor) if e.etapa in ["fin_mandato", "crisis"] else {}
	if a.is_empty() or not Movimiento.activo():
		fin.call()
		return null
	var c := CinematicaLegado.new()
	c.acta = a
	c.sobria = tono_sobrio(motor, a) if p_sobria < 0 else p_sobria == 1
	c.despedida = deja_la_moneda(motor) if p_despedida < 0 else p_despedida == 1
	c.fecha = Barras.fecha_texto(motor.catalogo_leyes, e.etapa, e.turno_actual, e.dia_actual, e.ciclo, e.dias_carrera).substr(4)
	c.nombre_tramo = TarjetaLegado.nombre_tramo(String(a["tramo"]), motor)
	c.al_terminar = fin
	c.name = "CinematicaLegado"
	capa.add_child(c)
	return c


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	accessibility_name = Idioma.t("Cinemática del legado. Toca para saltarla.")
	gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.pressed:
			salir())
	_fondo = Control.new()
	_fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fondo.draw.connect(_dibujar_fondo)
	add_child(_fondo)
	if Movimiento.intenso() and not sobria:
		var motas := Particulas.new()
		motas.cantidad = 24
		add_child(motas)
	_armar_mapa()
	_armar_textos()
	_ubicar.call_deferred()
	modulate.a = 0.0
	var dur := DURACION_COMPLETA if despedida else DURACION_CORTA
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.6)
	tw.parallel().tween_method(_avanzar, 0.0, 1.0, dur)
	tw.tween_interval(1.4)
	tw.tween_callback(salir)
	Feedback.sonar("pagina" if sobria else "multitud")


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel") or ev.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		salir()


func salir() -> void:
	if _saliendo:
		return
	_saliendo = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void:
		if al_terminar.is_valid():
			al_terminar.call()
		queue_free())


func _horizontal() -> bool:
	return size.x > size.y


func _armar_mapa() -> void:
	_mapa = MapaChile.new()
	_mapa.leyenda = false
	_mapa.ciudades_visibles = false
	_mapa.animar = false
	_mapa.estirar_x = 2.2
	_mapa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mapa.cargar_geo(Datos.leer_json("res://data/geo/regiones_mapa.json"))
	_mapa.actualizar({})
	_mapa.accessibility_name = Idioma.t("Mapa del Chile que dejaste")  # aquí no se toca
	_mapa.modulate.a = 0.0
	add_child(_mapa)
	var marco := Panel.new()  # el mapa enmarcado como un cuadro, con filo dorado (sobrio: crema)
	marco.name = "Marco"
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marco.add_theme_stylebox_override("panel", Tema.caja(Color(0, 0, 0, 0), 6, Color(Tema.CREMA if sobria else Tema.ORO, 0.85), 2))
	_mapa.add_child(marco)
	marco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _armar_textos() -> void:
	var cab := VBoxContainer.new()  # el periodo y el título, a todo el ancho
	cab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cab.add_theme_constant_override("separation", 4)
	cab.name = "Cabecera"
	add_child(cab)
	var col := VBoxContainer.new()  # cifras, veredicto y cierre, junto al mapa
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 10)
	col.name = "Textos"
	add_child(col)
	var acento := Tema.CREMA if sobria else Tema.ORO
	var periodo := Idioma.t("PERIODO %d · %s") % [int(acta["ciclo"]), fecha.to_upper()]
	_textos["periodo"] = Tema.etiqueta(periodo, 11, acento, true)
	_textos["titulo"] = Tema.etiqueta(Idioma.t("Tu legado") if despedida else Idioma.t("Cierre del periodo"), 30, Tema.TEXTO, true)
	var fila := BoxContainer.new()  # en vertical las cifras van una bajo otra, grandes; en horizontal, en fila
	fila.name = "Cifras"
	fila.add_theme_constant_override("separation", 14)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var media := -1.0
	for f in (acta.get("informe", {}) as Dictionary).get("indices", []):
		if String(f["id"]) == "aprobacion":
			media = float(f["fin"])
	if media < 0.0:  # sin informe: la media de las regiones
		var reg: Dictionary = acta["regiones"]
		media = 0.0
		for k in reg.keys():
			media += float(reg[k]) / maxf(1.0, float(reg.size()))
	for par in [[media, Idioma.t("aprobación"), true], [float((acta["leyes"] as Array).size()), Idioma.t("leyes"), false], [float((acta["obras"] as Array).size()), Idioma.t("obras"), false]]:
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cifra := Tema.etiqueta_corta("0", 30, acento, true)
		cifra.set_meta("hasta", float(par[0]))
		cifra.set_meta("pct", bool(par[2]))
		v.add_child(cifra)
		v.add_child(Tema.etiqueta_corta(String(par[1]), 11, Tema.TEXTO_SUAVE))
		_cifras.append(cifra)
		fila.add_child(v)
	_textos["cifras"] = fila
	_textos["veredicto"] = Tema.etiqueta(Idioma.t(nombre_tramo).to_upper(), 24, acento if String(acta["tramo"]) != "caido" else Tema.BAJA_TEXTO, true)
	var cierre := Idioma.t("Dejas La Moneda.") if despedida else (Idioma.t("Sigues en carrera: el país te vuelve a medir.") if acta["resultado"] == "fin_mandato" else Idioma.t("El periodo se cierra."))
	if acta["resultado"] == "crisis":
		cierre = Idioma.t("Tu gobierno no terminó el periodo.")
	_textos["cierre"] = Tema.etiqueta(cierre, 15, Tema.TEXTO)
	_textos["saltar"] = Tema.etiqueta(Idioma.t("Toca para seguir: el informe completo está en tu balance"), 11, Tema.TEXTO_SUAVE)
	for k in ["periodo", "titulo", "cifras", "veredicto", "cierre", "saltar"]:
		var n: Control = _textos[k]
		n.modulate.a = 0.0
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		(cab if k in ["periodo", "titulo"] else col).add_child(n)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_instance_valid(_mapa):
		_ubicar()


func _ubicar() -> void:
	## Vertical: el cielo y La Moneda arriba (hasta SUELO_VERTICAL), el título bajo el palacio, y abajo las cifras grandes a la izquierda y
	## el mapa alto a la derecha. Horizontal: palacio abajo a la izquierda, textos arriba a la izquierda, mapa a la derecha.
	var cab: Control = get_node("Cabecera")
	var col: Control = get_node("Textos")
	var fila: BoxContainer = col.get_node("Cifras")
	var decor: Variant = _mapa.get("_decor")
	if decor is Control:  # sin el recuadro de océano con cuadrícula: el mapa flota sobre el cielo
		(decor as Control).visible = false
	var h := _horizontal()
	var escala := 1.5 if h else 1.0  # en horizontal la pantalla lógica es más ancha: letra más grande
	for par in [["periodo", 11], ["titulo", 30], ["veredicto", 26], ["cierre", 16], ["saltar", 11]]:
		(_textos[par[0]] as Label).add_theme_font_size_override("font_size", roundi(float(par[1]) * escala))
	for c in _cifras:
		c.add_theme_font_size_override("font_size", roundi((30.0 if h else 40.0) * escala))
	fila.vertical = not h
	fila.add_theme_constant_override("separation", 56 if h else 14)  # en fila, cada cifra con su aire
	if h:
		_mapa.position = Vector2(size.x * 0.62, size.y * 0.06)
		_mapa.size = Vector2(size.x * 0.2, size.y * 0.62)
		cab.position = Vector2(size.x * 0.06, size.y * 0.08)
		cab.size = Vector2(size.x * 0.5, 0.0)
		col.position = Vector2(size.x * 0.06, size.y * 0.3)
		col.size = Vector2(size.x * 0.5, size.y * 0.4)
	else:
		var suelo := size.y * SUELO_VERTICAL
		cab.position = Vector2(22.0, suelo + 12.0)
		cab.size = Vector2(size.x - 44.0, 0.0)
		_mapa.position = Vector2(size.x * 0.5, suelo + 92.0)
		_mapa.size = Vector2(size.x * 0.46, size.y - suelo - 110.0)
		col.position = Vector2(22.0, suelo + 100.0)
		col.size = Vector2(size.x * 0.48 - 22.0, size.y - suelo - 120.0)


func _avanzar(t: float) -> void:
	## La secuencia por tramos de `t`: título (0-0,15), La Moneda (0,1-0,35), el mapa aparece (0,14) y se llena de norte a sur (0,2-0,55), las cifras
	## cuentan (0,55-0,75), veredicto y cierre (0,75-0,9).
	var antes := _t
	_t = t
	_fondo.queue_redraw()
	_aparecer("periodo", t, 0.02, 0.1)
	_aparecer("titulo", t, 0.05, 0.15)
	_mapa.modulate.a = clampf((t - 0.14) / 0.08, 0.0, 1.0)
	if t >= 0.2:
		_llenar_mapa(clampf((t - 0.2) / 0.35, 0.0, 1.0))
	_aparecer("cifras", t, 0.55, 0.6)
	for c in _cifras:
		var hasta := float(c.get_meta("hasta"))
		var x := hasta * clampf((t - 0.56) / 0.18, 0.0, 1.0)
		c.text = (Tema.dec(x) + " %") if bool(c.get_meta("pct")) else str(roundi(x))
	_aparecer("veredicto", t, 0.75, 0.8)
	_aparecer("cierre", t, 0.8, 0.86)
	_aparecer("saltar", t, 0.88, 0.94)
	if antes < 0.75 and t >= 0.75:
		Feedback.sonar("pluma" if sobria else "fanfarria")
		Feedback.vibrar(30)


func _aparecer(k: String, t: float, a: float, b: float) -> void:
	(_textos[k] as Control).modulate.a = clampf((t - a) / (b - a), 0.0, 1.0)


func _llenar_mapa(f: float) -> void:
	## Las regiones se encienden de norte a sur con su aprobación final; las obras aparecen con su región.
	var ids: Array = _mapa.ids_regiones()
	var n := ceili(f * float(ids.size()))
	var vals := {}
	var reg: Dictionary = acta["regiones"]
	for i in range(mini(n, ids.size())):
		if reg.has(ids[i]):
			vals[ids[i]] = float(reg[ids[i]])
	var obras := {}
	var todas := ActaLegado.obras_por_region(acta)
	for k in todas.keys():
		if vals.has(k):
			obras[k] = todas[k]
	_mapa.actualizar(vals, obras)


func _dibujar_fondo() -> void:
	## Cielo (atardecer dorado o gris sobrio), sol que baja, La Moneda y su bandera (baja a media asta en la despedida).
	var w := size.x
	var h := size.y
	var arriba := Color("#2E3B4A") if sobria else Tema.OCEANO.lerp(Tema.ROJO, 0.22)
	var abajo := Color("#55606B") if sobria else Color("#E0874A")
	var franjas := 24
	for i in range(franjas):
		var c := arriba.lerp(abajo, float(i) / float(franjas - 1)).lerp(Tema.OCEANO, clampf(0.35 - _t, 0.0, 0.35) * 2.0)
		_fondo.draw_rect(Rect2(0.0, h * float(i) / float(franjas), w, h / float(franjas) + 1.0), c)
	var base := h * (SUELO_VERTICAL if not _horizontal() else 0.78)
	if not sobria:
		var sol := Vector2(w * 0.28, base - h * 0.1 + h * 0.08 * _t)
		_fondo.draw_circle(sol, 46.0, Color(Tema.ORO, 0.25))
		_fondo.draw_circle(sol, 30.0, Color(Tema.ORO, 0.8))
	var subir := clampf((_t - 0.1) / 0.25, 0.0, 1.0)
	var ancho := minf(w * 0.96, 680.0)
	var alto := ancho * (0.26 if _horizontal() else 0.34)
	var x0 := (w - ancho) * 0.5 if not _horizontal() else w * 0.05
	var y0 := base - alto * subir
	var tinta := Color(Tema.TINTA, 0.92)
	for r in SiluetaMoneda.piezas(ancho, alto):
		_fondo.draw_rect(Rect2(x0 + r.position.x, y0 + r.position.y, r.size.x, r.size.y), tinta)
	_fondo.draw_rect(Rect2(0.0, base, w, h - base), Tema.TINTA)
	_dibujar_plaza(w, h, base)
	var asta := SiluetaMoneda.piezas(ancho, alto)[5]
	var cima := Vector2(x0 + asta.position.x + asta.size.x, y0 + asta.position.y)
	var bajada := clampf((_t - 0.82) / 0.12, 0.0, 1.0) * 0.5 if despedida else 0.0
	var by := cima.y + asta.size.y * bajada
	var bw := 22.0
	var bh := 14.0
	_fondo.draw_rect(Rect2(cima.x, by, bw * 0.34, bh * 0.5), Tema.PANEL.lightened(0.12))
	_fondo.draw_rect(Rect2(cima.x + bw * 0.34, by, bw * 0.66, bh * 0.5), Tema.CREMA)
	_fondo.draw_rect(Rect2(cima.x, by + bh * 0.5, bw, bh * 0.5), Tema.ROJO)
	var brillo := clampf((_t - 0.75) / 0.12, 0.0, 1.0)
	if not sobria and brillo > 0.0 and brillo < 1.0 and Movimiento.intenso():  # el veredicto: un haz dorado barre el cielo
		var xb := w * brillo
		_fondo.draw_colored_polygon(PackedVector2Array([Vector2(xb - 60.0, 0.0), Vector2(xb + 20.0, 0.0), Vector2(xb - 140.0, base), Vector2(xb - 220.0, base)]), Color(Tema.ORO, 0.18 * sin(brillo * PI)))
	if subir > 0.0 and not sobria:
		for i in range(5):  # ventanas encendidas del palacio
			_fondo.draw_rect(Rect2(x0 + ancho * (0.38 + 0.06 * float(i)), y0 + alto * 0.62, 6.0, 9.0), Color(Tema.ORO, 0.7 * subir))


func _dibujar_plaza(w: float, h: float, base: float) -> void:
	## La plaza frente al palacio: el reflejo del cielo en el horizonte y líneas de fuga hacia la puerta, para que el suelo no sea un bloque
	## plano (sobre todo en vertical, donde ocupa más de la mitad de la pantalla).
	var luz := (Color("#55606B") if sobria else Color("#E0874A")).lerp(Tema.TINTA, 0.55)
	var bandas := 10
	var alto := minf(h - base, 120.0)
	for i in range(bandas):
		var f := float(i) / float(bandas)
		_fondo.draw_rect(Rect2(0.0, base + alto * f, w, alto / float(bandas) + 1.0), Color(luz, 0.55 * (1.0 - f) * clampf(_t * 4.0, 0.0, 1.0)))
	_fondo.draw_line(Vector2(0.0, base), Vector2(w, base), Color(Tema.CREMA if sobria else Tema.ORO, 0.35), 2.0)
	var fuga := Vector2(w * 0.5, base)
	for k in range(-6, 7):
		_fondo.draw_line(fuga, Vector2(w * 0.5 + float(k) * w * 0.32, h), Color(Tema.CREMA, 0.05), 1.0)
	for j in range(1, 6):  # baldosas: cada fila más separada, como vistas en perspectiva
		var y := base + (h - base) * pow(float(j) / 6.0, 1.8)
		_fondo.draw_line(Vector2(0.0, y), Vector2(w, y), Color(Tema.CREMA, 0.04), 1.0)
