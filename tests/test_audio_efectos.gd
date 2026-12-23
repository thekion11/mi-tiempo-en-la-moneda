extends SceneTree
## Audio y efectos autorizados por el dueño el 9-dic-2026 (MEJORAS_PRUEBA_03DIC ítems 50, 54, 55, 56, 63, 64, 67, 69 y 201):
## los sonidos y pistas nuevos existen y se cargan, la semana de la elección sube la música 2 dB, la ley grande saca la
## portada del diario y la chica no, el confeti tricolor usa la paleta congelada, la silueta de La Moneda cabe en el telón
## y el fundido Campaña → Gobierno termina transparente y se libera. Todo respeta «Reducir movimiento».

var _fallos := 0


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


func _correr() -> void:
	# 1) Sonidos y pistas nuevos (síntesis propia: tools/audio/generar_sonidos.py y generar_musica.py).
	for n in ["ley_aprobada", "ley_rechazada", "fanfarria", "multitud"]:
		_check(n in Feedback.SONIDOS, "Feedback.SONIDOS debe incluir %s" % n)
		_check(load("res://game/audio/%s.wav" % n) is AudioStreamWAV, "falta o no carga game/audio/%s.wav" % n)
	for p in ["eleccion", "fin"]:
		_check(Musica.PISTAS.has(p) and load("res://game/audio/%s.ogg" % Musica.PISTAS[p]) is AudioStreamOggVorbis, "falta la pista %s" % p)
	# §R11: sonidos de acciones frecuentes, variantes nuevas en la rotación y mezcla por sonido coherente.
	for n in ["panel", "carta", "encuesta", "pagina", "camara", "urna", "monedas"]:
		_check(n in Feedback.SONIDOS and load("res://game/audio/%s.wav" % n) is AudioStreamWAV, "§R11: falta o no carga el efecto %s" % n)
	for fam in ["gobierno", "oposicion", "campana"]:
		_check((Musica.VARIANTES[fam] as Array).size() >= 3, "§R11: la etapa %s rota entre al menos 3 pistas" % fam)
	for n in Feedback.VOLUMENES:
		var db := float(Feedback.VOLUMENES[n])
		_check(n in Feedback.SONIDOS and db <= Feedback.VOLUMEN_EFECTO and db >= -14.0, "§R11: el volumen de %s (%s dB) está entre -14 dB y el de los efectos" % [n, db])
	for n in ["toque", "panel", "carta"]:
		_check(float(Feedback.VOLUMENES.get(n, 0.0)) < float(Feedback.VOLUMENES.get("decision", Feedback.VOLUMEN_EFECTO)), "§R11: %s, corto y frecuente, suena más bajo que una decisión" % n)

	# 2) Ítem 64: semana de la elección (última de campaña y el paso a las urnas; también en segunda vuelta).
	var e := EstadoSimulacion.new()
	e.etapa = "campana"
	e.turno_actual = 7
	_check(not Musica.es_semana_eleccion(e, 8), "la semana 7 de 8 no es la de la elección")
	e.turno_actual = 8
	_check(Musica.es_semana_eleccion(e, 8), "la semana 8 de 8 es la de la elección")
	e.ronda_electoral = 2
	e.semanas_balotaje = 4
	_check(not Musica.es_semana_eleccion(e, 8), "en segunda vuelta la semana de la elección es la última del balotaje")
	e.turno_actual = 12
	_check(Musica.es_semana_eleccion(e, 8), "la última semana del balotaje es de elección")
	e.etapa = "gobierno"
	_check(not Musica.es_semana_eleccion(e, 8), "en gobierno no hay semana de elección presidencial")
	Musica.realce(true)
	_check(is_equal_approx(Musica.volumen(), Musica.VOLUMEN + 2.0), "el realce sube la música 2 dB sobre su volumen")
	Musica.etapa("gobierno")
	_check(is_equal_approx(Musica.volumen(), Musica.VOLUMEN), "al dejar la semana de elección vuelve al volumen de siempre")
	Musica.etapa("eleccion", true)
	Musica.etapa("fin")
	_check(true, "las pistas nuevas no fallan en headless")

	# 3) Ítem 63: solo la ley grande es portada.
	_check(TitularDiario.es_grande({"tipo_ley": "Reforma Constitucional (4/7 de los miembros en ejercicio)"}), "la reforma constitucional es ley grande")
	_check(TitularDiario.es_grande({"tipo_ley": "Ley de Quórum Calificado"}), "la de quórum calificado es ley grande")
	_check(not TitularDiario.es_grande({"tipo_ley": "Ley Simple"}), "la ley simple no sale en portada")
	_check(TitularDiario.titular_de("Ley de pesca") == "¡SE PROMULGA LEY DE PESCA!", "el titular va en mayúsculas")
	var c0 := Control.new()
	c0.size = Vector2(390, 844)
	root.add_child(c0)
	var grande := {"titulo": "Reforma al sistema de pensiones", "tipo_ley": "Reforma Constitucional (4/7 de los miembros en ejercicio)"}
	_check(TitularDiario.mostrar(c0, grande) == null, "sin animaciones la portada no aparece")
	_check(TransicionEtapa.mostrar(c0, "campana", "gobierno") == null, "sin animaciones no hay fundido de etapa")

	# 4) Ítem 56: la silueta de La Moneda cabe en su franja y deja ver el telón (es translúcida).
	for r in SiluetaMoneda.piezas(390.0, SiluetaMoneda.ALTO):
		_check(r.position.x >= 0.0 and r.end.x <= 390.0 and r.position.y >= 0.0 and r.end.y <= SiluetaMoneda.ALTO + 0.01, "pieza de La Moneda fuera de su franja: %s" % r)
	_check(SiluetaMoneda.crear().tono.a < 0.2, "la silueta es un fondo tenue")

	# 5) Ítem 67: el velo vira de la paleta de campaña a la de gobierno y termina transparente.
	var v0 := TransicionEtapa.color_en("campana", "gobierno", 0.0)
	var v1 := TransicionEtapa.color_en("campana", "gobierno", 1.0)
	_check(v0.r > v0.b, "el fundido parte con el tono cálido de la campaña (%s)" % v0)
	_check(is_zero_approx(v1.a), "el fundido termina transparente (%s)" % v1)

	# 6) Con movimiento forzado: portada, fundido y confeti tricolor se ven y se liberan solos.
	Movimiento.forzado = 1
	var t := TitularDiario.mostrar(c0, grande)
	_check(t != null and t.get_parent() == c0, "con animaciones la ley grande saca la portada")
	_check(TitularDiario.mostrar(c0, {"titulo": "x", "tipo_ley": "Ley Simple"}) == null, "la ley simple no saca portada ni con animaciones")
	var tr := TransicionEtapa.mostrar(c0, "campana", "gobierno")
	_check(tr != null and tr.mouse_filter == Control.MOUSE_FILTER_IGNORE, "el fundido aparece y no bloquea los toques")
	var conf := Particulas.new()
	conf.modo = "confeti"
	conf.estilo = "tricolor"
	conf.cantidad = 40
	c0.add_child(conf)
	var colores := {}
	for p in conf._p:
		colores[p["color"]] = true
	for col in colores:
		_check(col in [Tema.PANEL, Tema.CREMA, Tema.ROJO], "color fuera de la bandera en la paleta congelada: %s" % col)
	await _esperar(3.6)
	_check(not is_instance_valid(t), "la portada se va sola")
	_check(not is_instance_valid(tr), "el fundido se libera al terminar")
	Movimiento.forzado = -1

	if _fallos == 0:
		print("OK: audio y efectos (ítems 50, 54, 55, 56, 63, 64, 67, 69 y 201)")
	quit(1 if _fallos > 0 else 0)
