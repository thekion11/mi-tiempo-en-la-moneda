extends SceneTree
## Animaciones del Congreso: remate del hemiciclo, sello, firma, avance de etapas de la agenda, escaños por bloques e hitos de la
## cadena y los debates. Apagadas quedan al instante en su estado final; encendidas terminan exactas; con «Reducir movimiento» no se
## desplaza, escala ni gira nada. El resultado siempre está escrito desde el primer cuadro y ningún voto cambia.

const VOTO := {"aprobada": true, "camara": 96, "abst_camara": 9, "contra_camara": 50, "min_camara": 78, "total_camara": 155,
	"senado": 20, "abst_senado": 5, "contra_senado": 25, "min_senado": 26, "total_senado": 50}
var _fallos := 0
var _nombres: Dictionary


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _esperar(seg: float) -> void:
	await create_timer(seg).timeout
	for i in range(3):
		await process_frame


func _init() -> void:
	_correr.call_deferred()


func _hemi(favor: int, minimo: int) -> Hemiciclo:
	var h := Hemiciclo.new()
	h.size = Vector2(358, 205)
	h.configurar_votos(50, favor, 5, 45 - favor)
	root.add_child(h)
	h.rematar(h.animar_votacion(minimo, favor))
	return h


func _pagina(camara: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size = Vector2(358, 500)
	root.add_child(col)
	var golpe := OverlaysDia._pagina_votacion(col, camara, VOTO, _nombres)
	_check((golpe > 0.0) == Movimiento.activo(), "el golpe del sello solo se espera con animaciones (%s)" % golpe)
	var texto := " ".join(col.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	_check(texto.contains("APROBADA" if camara == "camara" else "RECHAZADA"), "el resultado va escrito (%s)" % camara)
	_check(texto.contains("18 votos de margen" if camara == "camara" else "faltaron 6"), "la cifra del resultado va escrita desde el inicio: %s" % texto)
	return col


func _etapas_quietas(fila: HBoxContainer, n: int, donde: String) -> void:
	for i in range(n + 1):
		var l := fila.get_child(i) as Label
		var caja := l.get_theme_stylebox("normal") as StyleBoxFlat
		_check(caja.bg_color.is_equal_approx(Tema.ORO if i < n else Tema.OCEANO), "%s: fondo final de la etapa %d" % [donde, i])
		_check(l.get_theme_color("font_color").is_equal_approx(Tema.TINTA if i < n else Tema.TEXTO), "%s: tinta final de la etapa %d" % [donde, i])
		_check(l.scale.is_equal_approx(Vector2.ONE), "%s: escala 1 en la etapa %d" % [donde, i])
	_check(((fila.get_child(n) as Label).get_theme_stylebox("normal") as StyleBoxFlat).border_color.is_equal_approx(Tema.CREMA), "%s: borde de la etapa actual" % donde)


func _avanzada() -> HBoxContainer:
	PanelAgenda._etapa_vista["prueba"] = "primer_tramite"
	var fila := PanelAgenda._etapas("prueba", "comision_mixta")
	root.add_child(fila)
	return fila


func _correr() -> void:
	_nombres = Datos.leer_json("res://data/leyes.json")["congreso"]["nombres"]
	# 1) Apagado: todo en su estado final al instante.
	Movimiento.forzado = 0
	for favor in [27, 20]:
		var h := _hemi(favor, 26)
		_check(h.progreso == 1.0 and h.remate == 1.0 and h._contados() == favor, "apagado: recuento y remate en su final (%d)" % favor)
		h.animar(0.8, true)
		_check(h.progreso == 1.0 and h.remate == 1.0, "apagado: los escaños están todos desde el inicio")
		h.queue_free()
	for camara in ["camara", "senado"]:
		_pagina(camara).queue_free()
	var f0 := FirmaLey.crear()
	root.add_child(f0)
	_check(f0.progreso == 1.0 and f0.sello == 1.0, "apagado: ley firmada y timbrada")
	_etapas_quietas(_avanzada(), 2, "apagado")
	var barra0 := ColorRect.new()
	root.add_child(barra0)
	PantallaCongresoElecto._crecer(barra0)
	_check(barra0.scale == Vector2.ONE and barra0.modulate.a == 1.0, "apagado: barra completa")
	var hi0 := HitosCadena.poner(root.get_child(0) as Control if root.get_child(0) is Control else barra0, 2, 3)
	_check(hi0.avance == 1.0 and hi0.mouse_filter == Control.MOUSE_FILTER_IGNORE, "apagado: hito encendido; no recibe toques")

	# 2) Encendido: corre y termina exacto.
	Movimiento.forzado = 1
	var si := _hemi(40, 26)
	var no := _hemi(10, 26)
	var firma := FirmaLey.crear(0.0)
	root.add_child(firma)
	var fila := _avanzada()
	var barra := ColorRect.new()
	root.add_child(barra)
	PantallaCongresoElecto._crecer(barra)
	var hito := HitosCadena.poner(barra0, 2, 3, true, Tema.bien())
	_check(si.progreso < 0.1 and hito.avance == 0.0 and barra.modulate.a < 1.0, "encendido: parten desde el inicio")
	await _esperar(1.3 + Hemiciclo.REMATE * 0.4)
	_check(si.remate > 0.05 and si.remate < 1.0 and not si._apaga and not si._sacude, "aprobada: la onda corre tras el recuento (%s)" % si.remate)
	_check(no._apaga and no._sacude, "rechazada: los asientos se apagan y el hemiciclo se sacude")
	_check(range(40).any(func(i: int) -> bool: return si._luz(i) > 0.2) and si._luz(40) == 0.0, "la onda toca solo los asientos a favor")
	si.animar_votacion(26, 40)  # cambio rápido: el remate anterior no queda a medias
	_check(si.remate == 1.0, "volver a votar corta el remate anterior")
	await _esperar(1.6)
	_check(si.progreso == 1.0 and no.progreso == 1.0 and no.remate == 1.0 and si._contados() == 40 and no._contados() == 10, "encendido: hemiciclos en su final exacto")
	_check(firma.progreso == 1.0 and firma.sello == 1.0, "encendido: firma y timbre terminados")
	_etapas_quietas(fila, 2, "encendido")
	_check(barra.scale.is_equal_approx(Vector2.ONE) and is_equal_approx(barra.modulate.a, 1.0) and hito.avance == 1.0, "encendido: barra e hito en su final")
	var acusa := Hemiciclo.new()
	acusa.size = Vector2(358, 205)
	acusa.cruce_malo = true
	acusa.configurar_bloques(50, [[30, Tema.mal()], [2, Tema.TEXTO_SUAVE], [18, Tema.bien()]], 30, "")
	root.add_child(acusa)
	acusa.rematar(acusa.animar_votacion(26, 30))
	_check(acusa._sacude and not acusa._apaga and acusa._tono == Tema.mal(), "acusación que prospera: onda roja y sacudida")
	acusa.queue_free()  # liberar a media animación no deja errores

	# 3) «Reducir movimiento»: solo fundidos.
	var previo := Ajustes.reducir
	Ajustes.reducir = true
	var sello := SelloVoto.crear(false, 0.05)
	sello.size = Vector2(358, 70)
	var firma_r := FirmaLey.crear(0.05)
	var barra_r := ColorRect.new()
	for n: Control in [sello, firma_r, barra_r]:
		root.add_child(n)
	PantallaCongresoElecto._crecer(barra_r)
	var fila_r := _avanzada()
	var caja: Control = sello.get_child(0)
	for k in range(12):
		_check(caja.scale == Vector2.ONE and is_equal_approx(caja.rotation_degrees, SelloVoto.GIRO), "reducido: el sello no cae ni gira")
		_check(barra_r.scale == Vector2.ONE and firma_r.progreso in [0.0, 1.0], "reducido: ni barra que crece ni pluma que corre")
		_check(fila_r.get_children().all(func(l: Control) -> bool: return l.scale == Vector2.ONE), "reducido: las etapas no laten")
		await _esperar(0.08)
	await _esperar(0.6)
	_check(is_equal_approx(caja.modulate.a, 1.0) and sello._onda < 0.0, "reducido: sello visible, sin onda ni chispas")
	_check(firma_r.sello == 1.0 and is_equal_approx(firma_r.self_modulate.a, 1.0) and is_equal_approx(barra_r.modulate.a, 1.0), "reducido: firma y barra completas")
	_etapas_quietas(fila_r, 2, "reducido")
	Ajustes.reducir = previo
	Movimiento.forzado = -1
	print("test_animar_congreso: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
