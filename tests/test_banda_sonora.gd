extends SceneTree
## Banda sonora por etapa del mandato (Fondo Audiovisual, punto 5 de 06-cambios-al-juego-para-postular.md, 15-dic-2026):
## 1) cada pista de Musica.PISTAS y cada efecto de Feedback.SONIDOS existe y carga; las pistas nuevas duran 30 a 60 s y la música entera
##    pesa menos de 3 MB; 2) cada etapa elige su tema (inicio, previa, campaña, gobierno, crisis, plebiscito, final) y las capas respetan su
##    prioridad; 3) con un motor real, Ambiente.senales ve la crisis (sala de crisis) y la campaña de un plebiscito, y su lectura no cambia
##    el estado; 4) el aviso de crisis y la campanilla de logro suenan una vez y nunca al cargar; 5) el toque genérico de botón se engancha;
## 6) costo: la lectura por refresco es de microsegundos y el tiempo por semana del motor no sube.

var _fallos := 0
const NUEVAS := ["inicio", "campana_2", "crisis", "plebiscito", "gobierno_4", "campana_3", "oposicion_3"]  # §R11: tercera y cuarta variante


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO BANDA SONORA: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	_archivos()
	_seleccion()
	var datos := Datos.cargar_todo()
	_motor_real(datos)
	_boton()
	_costo(datos)
	print("test_banda_sonora: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _archivos() -> void:
	var bytes := 0
	for p in Musica.PISTAS:
		var ruta := "res://game/audio/%s.ogg" % Musica.PISTAS[p]
		var s: Variant = load(ruta) if ResourceLoader.exists(ruta) else null
		_check(s is AudioStreamOggVorbis, "falta o no carga la pista %s (%s)" % [p, ruta])
		if s is AudioStreamOggVorbis and p in NUEVAS:
			var largo := (s as AudioStreamOggVorbis).get_length()
			_check(largo >= 30.0 and largo <= 60.0, "la pista %s dura %.1f s (se pide de 30 a 60)" % [p, largo])
		var f := FileAccess.open(ruta, FileAccess.READ)
		bytes += f.get_length() if f != null else 0
	print("música: %d pistas, %d KB en total" % [Musica.PISTAS.size(), bytes / 1024])
	_check(bytes > 0 and bytes < 3 * 1024 * 1024, "la música pesa %d KB (meta: menos de 3 MB)" % (bytes / 1024))
	for n in Feedback.SONIDOS:
		_check(load("res://game/audio/%s.wav" % n) is AudioStreamWAV, "falta o no carga el efecto %s" % n)
	for n in ["toque", "jugar", "ley_aprobada", "ley_rechazada", "crisis", "logro"]:
		_check(n in Feedback.SONIDOS, "Feedback.SONIDOS debe incluir %s" % n)


func _seleccion() -> void:
	var nada := {}
	# Una familia por etapa del mandato.
	for par in [["inicio", "inicio"], ["previa", "previa"], ["campana", "campana"], ["gobierno", "gobierno"], ["oposicion", "oposicion"],
			["eleccion", "eleccion"], ["fin", "fin"], ["fin_mandato", "fin"], ["derrota_electoral", "fin"], ["crisis", "fin"], ["cualquiera", "gobierno"]]:
		_check(Musica.pista_de_etapa(par[0]) == par[1], "la etapa %s debe sonar a %s, suena a %s" % [par[0], par[1], Musica.pista_de_etapa(par[0])])
	_check(Musica.variante("campana", 0) == "campana" and Musica.variante("campana", 1) == "campana_2", "la campaña rota entre sus dos temas")
	_check(Musica.elegir("gobierno", "gobierno_2", nada) == "gobierno_2", "semana normal: el tema de gobierno")
	_check(Musica.elegir("gobierno", "gobierno", {"crisis": true}) == "crisis", "crisis activa: tema de crisis")
	_check(Musica.elegir("gobierno", "gobierno", {"plebiscito": true}) == "plebiscito", "campaña de plebiscito: su tema")
	_check(Musica.elegir("gobierno", "gobierno", {"crisis": true, "plebiscito": true, "fiestas": true}) == "crisis", "la crisis manda sobre el plebiscito y las fiestas")
	_check(Musica.elegir("gobierno", "gobierno", {"plebiscito": true, "fiestas": true}) == "fiestas", "Fiestas Patrias pasa delante del plebiscito por su semana")
	_check(Musica.elegir("gobierno", "gobierno", {"plebiscito": true, "crisis_fiscal": true}) == "plebiscito", "el plebiscito pasa delante de la caja en rojo")
	_check(Musica.elegir("gobierno", "gobierno", {"crisis": true, "tension": true}) == "tension", "la votación en pantalla manda sobre todo")
	for f in ["fin", "eleccion", "inicio"]:
		_check(Musica.elegir(f, f, {"crisis": true, "plebiscito": true, "crisis_fiscal": true}) == f, "%s no cede a las capas de la partida" % f)
	_check(Musica.elegir("fin", "fin", {"tension": true}) == "tension", "la tensión de una votación sigue mandando")
	# Las capas de la partida anterior no siguen sonando al volver al menú (headless: solo se mueven las marcas internas).
	Musica.crisis(true)
	Musica.plebiscito(true)
	Musica.etapa("inicio")
	Musica.etapa("gobierno")
	_check(Musica._elegida() == "gobierno", "tras pasar por el menú la partida nueva parte sin capas (suena %s)" % Musica._elegida())
	Musica.crisis(true)
	_check(Musica._elegida() == "crisis", "Musica.crisis(true) enciende la capa")
	Musica.crisis(false)
	Musica.plebiscito(true)
	_check(Musica._elegida() == "plebiscito", "Musica.plebiscito(true) enciende la capa")
	Musica.plebiscito(false)


func _guardado(m: MotorTurno, datos: Dictionary) -> String:
	return JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos)))


func _motor_real(datos: Dictionary) -> void:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var c := Partida.crear(datos, 7, GeneradorPartido.construir_partido("Son", "SON", "metropolitana", resp, datos["ideologia"]))
	var sc := Ambiente.senales(c)
	_check(not bool(sc["crisis"]) and not bool(sc["plebiscito"]), "en campaña no hay capas de gobierno")
	_check(Musica.pista_de_etapa(c.estado.etapa) == "campana" or Musica.pista_de_etapa(c.estado.etapa) == "previa", "la partida nueva suena a etapa previa o campaña (%s)" % c.estado.etapa)
	LiberarMotor.liberar(c)

	var m := AyudaV2.gobierno(datos, 35)
	var s0 := Ambiente.senales(m)
	_check(not bool(s0["crisis"]) and not bool(s0["plebiscito"]), "gobierno recién empezado: semana normal (%s)" % str(s0))
	_check(Ambiente.avisos(m, s0) == "", "la primera lectura de una partida no suena (cargar un guardado)")
	var antes := _guardado(m, datos)
	for i in range(50):
		Ambiente.avisos(m, Ambiente.senales(m))
	_check(_guardado(m, datos) == antes, "leer las señales de la música no cambia el estado de la partida")
	# Crisis: se abre la sala de crisis.
	_check(bool(m.mod.sala.forzar("terremoto")["ok"]), "se fuerza un terremoto")
	var s1 := Ambiente.senales(m)
	_check(bool(s1["crisis"]), "la sala de crisis enciende la capa de crisis")
	_check(Musica.elegir("gobierno", "gobierno", s1) == "crisis", "con la sala de crisis abierta suena el tema de crisis")
	_check(Ambiente.avisos(m, s1) == "crisis", "al empezar la crisis suena el aviso de crisis")
	_check(Ambiente.avisos(m, Ambiente.senales(m)) == "", "el aviso de crisis suena una sola vez")
	# Logro: sube la cuenta de logros desbloqueados.
	var lg: Dictionary = (m.estado.extra.get("logros", {}) as Dictionary).duplicate()
	lg["logro_de_prueba"] = 1
	m.estado.extra["logros"] = lg
	_check(Ambiente.avisos(m, Ambiente.senales(m)) == "logro", "al desbloquear un logro suena la campanilla")
	_check(Ambiente.avisos(m, Ambiente.senales(m)) == "", "la campanilla suena una sola vez")
	LiberarMotor.liberar(m)

	# Plebiscito: se convoca uno sobre una reforma constitucional en trámite.
	var p := AyudaV2.gobierno(datos, 36)
	var carta := {}
	for x in datos["cartas"]:
		if x["requisitos"]["ley"] == "reforma_constitucional" and String(x.get("categoria", "")) not in ["", "oposicion"]:
			carta = x
			break
	p.agenda.abrir(carta, 1.0, "", "simple", false)
	p.estado.cartas_ejecutadas[String(carta["id"])] = true
	p.estado.indicadores["capital"] = 60.0
	_check(bool(p.mod.plebiscito.convocar("reforma", String(carta["id"]))["ok"]), "se convoca un plebiscito")
	var s2 := Ambiente.senales(p)
	_check(bool(s2["plebiscito"]) and not bool(s2["crisis"]), "la campaña del plebiscito enciende su capa (%s)" % str(s2))
	_check(Musica.elegir("gobierno", "gobierno_3", s2) == "plebiscito", "en campaña de plebiscito suena su tema")
	LiberarMotor.liberar(p)


func _boton() -> void:
	var b := Button.new()
	Feedback.enganchar(b)
	_check(b.has_meta("_toque") and b.pressed.get_connections().size() == 1, "el botón queda con su toque genérico")
	Feedback.enganchar(b)
	_check(b.pressed.get_connections().size() == 1, "engancharlo dos veces no duplica el toque")
	var mudo := Button.new()
	mudo.set_meta("sin_sonido", true)
	Feedback.enganchar(mudo)
	_check(mudo.pressed.get_connections().is_empty(), "un botón «sin_sonido» queda en silencio")
	Feedback._toque_generico()  # no falla sin reproductores (headless)
	b.pressed.emit()  # el toque diferido corre al final del cuadro sin errores
	b.free()
	mudo.free()


func _costo(datos: Dictionary) -> void:
	# Tiempo por semana del motor solo y con la lectura de la música tras cada semana (lo que hace el refresco del día).
	var semanas := 40
	var t_solo := _semanas(datos, semanas, false)
	var t_con := _semanas(datos, semanas, true)
	var m := AyudaV2.gobierno(datos, 38)
	var t0 := Time.get_ticks_usec()
	for i in range(2000):
		Ambiente.senales(m)
	var lectura := float(Time.get_ticks_usec() - t0) / 2000.0
	LiberarMotor.liberar(m)
	print("tiempo por semana: motor %.3f ms, motor + lectura de la música %.3f ms; lectura sola %.1f us" % [t_solo, t_con, lectura])
	_check(lectura < 100.0, "leer las señales de la música cuesta %.1f us por refresco (meta: menos de 0,1 ms)" % lectura)
	# La comparación directa de las dos corridas depende de la carga de la máquina: se exige que la lectura sea menos del 5 % de una semana.
	_check(lectura / 1000.0 < 0.05 * t_solo, "la lectura de la música (%.1f us) pesa más del 5 %% de una semana del motor (%.3f ms)" % [lectura, t_solo])


func _semanas(datos: Dictionary, n: int, leer: bool) -> float:
	var m := AyudaV2.gobierno(datos, 39)
	var rng := RandomNumberGenerator.new()
	rng.seed = 39
	var total := 0
	for i in range(n):
		Bots.jugar_turno(m, "codicioso", rng)
		var t0 := Time.get_ticks_usec()
		m.terminar_turno()
		if leer:
			Ambiente.senales(m)
		total += Time.get_ticks_usec() - t0
		if m.estado.etapa != "gobierno":
			break
	LiberarMotor.liberar(m)
	return float(total) / float(n) / 1000.0
