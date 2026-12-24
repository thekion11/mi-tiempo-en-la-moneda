class_name Musica
extends RefCounted
## Música ambiente (dirección visual v4): una pista en bucle por etapa (campaña, gobierno, oposición) y una de
## tensión durante las votaciones del Congreso. Las pistas se funden entre sí en ~1,5 s con dos reproductores.
## Pistas sintetizadas por tools/audio/generar_musica.py y generar_musica_2.py (sin muestras de terceros). Respeta
## Ajustes › Música y Sonido; en headless no hace nada.
## Más música (13-dic-2026): gobierno y oposición rotan entre variantes, la etapa previa tiene pista propia y hay dos
## capas como la de tensión: Fiestas Patrias (fiestas) y caja fiscal en zona crítica (crisis_fiscal).
## Fondo Audiovisual, punto 5 (15-dic-2026): tema de inicio (menú y configuración), variante de campaña, capa de crisis activa (sala de
## crisis, crisis de gabinete, cuenta regresiva o aprobación bajo el umbral) y capa de campaña de plebiscito (tools/audio/generar_musica_3.py;
## provisorias hasta tener compositor). Ambiente decide las capas leyendo el motor; aquí solo se elige y se funde, nunca se toca la simulación.

const VOLUMEN := -17.0  # dB: debajo de los efectos (-6 dB)
const FUNDIDO := 1.5
const PISTAS := {"campana": "musica_campana", "gobierno": "musica_gobierno", "oposicion": "musica_oposicion", "tension": "musica_tension",
	"eleccion": "musica_eleccion", "fin": "musica_fin",  # eleccion y fin: ítem 201 (noche electoral y pantalla final)
	"gobierno_2": "musica_gobierno_2", "gobierno_3": "musica_gobierno_3", "oposicion_2": "musica_oposicion_2",
	"previa": "musica_previa", "fiestas": "musica_fiestas", "crisis_fiscal": "musica_crisis_fiscal",
	"inicio": "musica_inicio", "campana_2": "musica_campana_2", "crisis": "musica_crisis", "plebiscito": "musica_plebiscito",
	"gobierno_4": "musica_gobierno_4", "campana_3": "musica_campana_3", "oposicion_3": "musica_oposicion_3"}  # §R11: tools/audio/generar_musica_4.py
const VARIANTES := {"gobierno": ["gobierno", "gobierno_2", "gobierno_3", "gobierno_4"], "oposicion": ["oposicion", "oposicion_2", "oposicion_3"], "campana": ["campana", "campana_2", "campana_3"]}
const ROTACION := 150.0  # s: la etapa pasa a su siguiente variante en el primer llamado a etapa() tras este tiempo sonando
const CAPAS := ["tension", "crisis", "fiestas", "plebiscito", "crisis_fiscal"]  # se ponen encima de la etapa; por prioridad, la primera manda
const SIN_CAPAS := ["eleccion", "fin", "inicio"]  # la noche electoral, el final y el menú no ceden a ninguna capa salvo la tensión de una votación
const REALCE := 2.0  # dB: ítem 64, la banda sonora sube 2 dB en la semana de la elección (sobre el volumen que eligió el usuario)

static var _a: AudioStreamPlayer
static var _b: AudioStreamPlayer
static var _actual: String = ""  # pista que suena
static var _base: String = ""  # pista de la etapa (vuelve aquí al terminar la tensión)
static var _tension: int = 0  # capas de tensión abiertas (votaciones encadenadas)
static var _fiestas := false  # Fiestas Patrias en curso
static var _crisis := false  # caja fiscal en zona crítica
static var _crisis_activa := false  # crisis en curso (sala de crisis, gabinete, cuenta regresiva, aprobación bajo el umbral)
static var _plebiscito := false  # campaña de un plebiscito o consulta en curso
static var _familia: String = ""  # etapa pedida («gobierno», «oposicion», …) de la que sale la variante en _base
static var _variante: int = 0  # índice dentro de VARIANTES[_familia]; avanza solo, no se reinicia al volver a la etapa
static var _desde_ms: int = 0  # cuándo empezó a sonar la variante actual (para ROTACION)
static var _streams: Dictionary = {}
static var _fundido: Tween  # fundido en curso: se corta si llega otro cambio, para que no peleen dos tweens por el volumen
static var realzada := false  # semana de la elección (ítem 64)
static var atenuada := false  # foco perdido (llamada entrante, cortina de notificaciones): la música baja y vuelve al recuperarlo
const BUS := "Musica"
const ATENUACION := -14.0  # dB sobre el bus de la música mientras la app no tiene el foco


static func iniciar(raiz: Node) -> void:
	if DisplayServer.get_name() == "headless" or (_a != null and is_instance_valid(_a)):
		return
	if AudioServer.get_bus_index(BUS) < 0:  # bus propio: atenuar la música no toca los efectos de sonido
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")  # nombre interno del bus, no se traduce
	for i in range(2):
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		p.volume_db = -80.0
		raiz.add_child(p)
		if i == 0:
			_a = p
		else:
			_b = p


static func pausar(on: bool) -> void:
	## App en segundo plano: la música se detiene en su lugar y sigue desde ahí al volver.
	for p in [_a, _b]:
		if p != null and is_instance_valid(p):
			p.stream_paused = on


static func atenuar(on: bool) -> void:
	## Foco perdido sin pasar a segundo plano (una llamada que se superpone, la cortina de notificaciones, el asistente):
	## la música baja 14 dB en su bus y vuelve al recuperar el foco. Los efectos no cambian.
	atenuada = on
	var i := AudioServer.get_bus_index(BUS)
	if i >= 0:
		var base := AjustesEscritorio.db(AjustesEscritorio.musica)  # el volumen elegido en Ajustes (Windows y Android, #203)
		AudioServer.set_bus_volume_db(i, base + (ATENUACION if on else 0.0))


static func _activa() -> bool:
	return _a != null and is_instance_valid(_a) and Ajustes.musica and Ajustes.sonido


static func _stream(pista: String) -> AudioStream:
	if not _streams.has(pista):
		var ruta := "res://game/audio/%s.ogg" % String(PISTAS.get(pista, ""))
		var s: AudioStream = load(ruta) if ResourceLoader.exists(ruta) else null
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		_streams[pista] = s
	return _streams[pista]


static func etapa(nombre: String, semana_eleccion: bool = false) -> void:
	## Pista de la etapa: «inicio», «previa», «campana», «gobierno», «oposicion», «eleccion» o «fin» (cualquier otra, gobierno; ver pista_de_etapa).
	## Gobierno, oposición y campaña rotan entre sus variantes: si la actual ya sonó ROTACION s, este llamado pasa a la siguiente.
	## semana_eleccion (ítem 64): la pista suena REALCE dB más alta mientras dure esa semana.
	var familia := pista_de_etapa(nombre)
	if familia == "inicio":  # de vuelta al menú: las capas de la partida anterior no se arrastran a la siguiente
		_crisis_activa = false
		_plebiscito = false
		_fiestas = false
		_crisis = false
	var ahora := Time.get_ticks_msec()
	if familia != _familia:
		_familia = familia
		_desde_ms = ahora
	elif VARIANTES.has(familia) and ahora - _desde_ms >= int(ROTACION * 1000.0):
		_variante += 1
		_desde_ms = ahora
	_base = variante(familia, _variante)
	realce(semana_eleccion)
	_poner(_elegida())


static func variante(familia: String, indice: int) -> String:
	## La pista de la familia para un índice (circular); las etapas sin variantes devuelven su propia pista.
	var lista: Array = VARIANTES.get(familia, [familia])
	return String(lista[posmod(indice, lista.size())])


static func _elegida() -> String:
	return elegir(_familia, _base, {"tension": _tension > 0, "crisis": _crisis_activa, "fiestas": _fiestas, "plebiscito": _plebiscito, "crisis_fiscal": _crisis})


static func elegir(familia: String, base: String, capas: Dictionary) -> String:
	## Lo que debe sonar (función pura, sin estado): la tensión de una votación manda siempre; la noche electoral, el final y el menú
	## no ceden a otras capas; si no, la primera capa encendida según CAPAS (crisis, fiestas, plebiscito, crisis fiscal) o la etapa.
	if bool(capas.get("tension", false)):
		return "tension"
	if not SIN_CAPAS.has(familia):
		for c in CAPAS:
			if bool(capas.get(c, false)):
				return c
	return base


static func pista_de_etapa(etapa_juego: String) -> String:
	## Familia de pista para una etapa del motor (EstadoSimulacion.etapa o las de la interfaz): las que no tienen pista propia suenan a gobierno
	## (la caída del gobierno por crisis suena a final).
	if etapa_juego in ["derrota_electoral", "fin_mandato", "crisis"]:
		return "fin"
	return etapa_juego if PISTAS.has(etapa_juego) and not CAPAS.has(etapa_juego) else "gobierno"


static func es_semana_eleccion(estado: EstadoSimulacion, semanas_campana: int) -> bool:
	## La última semana de campaña (o de la segunda vuelta) y el paso a las urnas que le sigue (EstadoSimulacion.eleccion_pendiente).
	return estado.etapa == "campana" and estado.turno_actual >= semanas_campana + (estado.semanas_balotaje if estado.ronda_electoral == 2 else 0)


static func volumen() -> float:
	return VOLUMEN + (REALCE if realzada else 0.0)


static func realce(on: bool) -> void:
	## Sube o baja la pista en curso REALCE dB en 1 s. No toca el bus: el volumen de Ajustes y la atenuación sin foco siguen igual.
	if on == realzada:
		return
	realzada = on
	if _actual == "" or not _activa():
		return
	for p in [_a, _b]:
		if p.playing and p.volume_db > -30.0:  # solo la que suena (la que sale en un fundido va hacia -60)
			p.create_tween().tween_property(p, "volume_db", volumen(), 1.0).set_trans(Tween.TRANS_SINE)


static func tension(on: bool) -> void:
	## Votación en pantalla: la pista se funde a la de tensión y vuelve a la de la etapa al cerrarse.
	_tension = maxi(0, _tension + (1 if on else -1))
	_poner(_elegida())


static func fiestas(on: bool) -> void:
	## Semana de Fiestas Patrias: suena el aire de cueca sobre la etapa (no sobre la elección ni el final). Se puede llamar
	## cada semana con el mismo valor: no es un contador como tension(), solo encendido o apagado.
	_fiestas = on
	_poner(_elegida())


static func crisis_fiscal(on: bool) -> void:
	## Caja fiscal en zona crítica: pista inquieta sobre la etapa hasta que se apague. Las fiestas y las votaciones mandan
	## sobre ella mientras duran. Igual que fiestas(): encendido o apagado, sin contador.
	_crisis = on
	_poner(_elegida())


static func crisis(on: bool) -> void:
	## Crisis en curso: tema de crisis sobre la etapa (manda sobre fiestas, plebiscito y crisis fiscal). Encendido o apagado, sin contador.
	if on != _crisis_activa:
		_crisis_activa = on
		_poner(_elegida())


static func plebiscito(on: bool) -> void:
	## Campaña de un plebiscito o consulta: su tema sobre la etapa hasta que se vote. Encendido o apagado, sin contador.
	if on != _plebiscito:
		_plebiscito = on
		_poner(_elegida())


static func al_cambiar_ajuste() -> void:
	if not _activa():
		_detener()
		return
	_actual = ""
	_poner(_elegida())


static func _poner(pista: String) -> void:
	if not _activa() or pista == "" or pista == _actual:
		return
	var s := _stream(pista)
	if s == null:
		return
	_actual = pista
	var sale := _a if _a.playing else _b
	var entra := _b if sale == _a else _a
	entra.stream = s
	if _fundido != null and _fundido.is_valid():
		_fundido.kill()
	entra.volume_db = -40.0
	entra.play()
	var tw := entra.create_tween().set_parallel(true)
	_fundido = tw
	tw.tween_property(entra, "volume_db", volumen(), FUNDIDO).set_trans(Tween.TRANS_SINE)
	if sale.playing and sale != entra:
		tw.tween_property(sale, "volume_db", -60.0, FUNDIDO).set_trans(Tween.TRANS_SINE)
		tw.chain().tween_callback(sale.stop)


static func _detener() -> void:
	_actual = ""
	for p in [_a, _b]:
		if p != null and is_instance_valid(p):
			p.stop()
