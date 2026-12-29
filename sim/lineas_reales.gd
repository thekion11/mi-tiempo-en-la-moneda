class_name LineasReales
extends RefCounted
## Líneas reales de Metro en construcción (leyes.json › lineas_reales; dueño, 26-dic-2026: «contemplar las fechas de las lineas reales en
## construcion y que se inaguren en base a las fechas», y 27-dic-2026: «Sí, prepáralo aparte»). Cada línea se inaugura UNA sola vez, cuando
## la fecha de la partida llega a su apertura, la haya impulsado el jugador o no. Su carta ya no abre una obra de 90 días: «Acelerar» adelanta
## la apertura `adelanto_dias` (nunca a una fecha ya pasada: abre al cerrar la semana) y «Obra» la deja en su fecha; la aprobación de la carta
## llega con la inauguración. Impulsada por ti y abierta en tu gobierno, es una obra tuya (ceremonia, aprobación, promesa cumplida, cuenta
## en tu puntaje); sin tu carta abre igual, con ceremonia si gobiernas, pero no es obra tuya; fuera del gobierno abre sin ceremonia.
## Estado en estado.extra › lineas_reales: {id: {jugada, adelanto, efectos, abierta}}; se rehace al reproducir el guardado. La Línea A no tiene trazado en el mapa: abre con su fecha, sin recorrido.

const CLAVE := "lineas_reales"
const _VACIO := {}
static var _dias_c: Dictionary = {}  # AAAA-MM-DD -> días (solo una caché: las fechas de los datos no cambian)
static var _proxima: Dictionary = {}  # id del estado -> [día de la próxima apertura, adelantos vistos] (solo una caché; no se guarda)
static var _vistas: Dictionary = {}  # id del estado -> obras terminadas ya revisadas por _heredadas (solo una caché; no se guarda)


static func _dias(iso: String) -> int:
	if not _dias_c.has(iso):
		_dias_c[iso] = EscenarioCalendario.dias(iso)
	return _dias_c[iso]


static func cfg(m: MotorTurno) -> Dictionary:
	## La sección leyes.json › lineas_reales ({} si los datos no la traen).
	return m.catalogo_leyes.get(CLAVE, _VACIO)


static func de_carta(m: MotorTurno, carta_id: String) -> Dictionary:
	## La línea real que mueve esta carta ({} si no es una).
	for l in cfg(m).get("lineas", []):
		if String(l["carta"]) == carta_id:
			return l
	return _VACIO


static func olvidar(e: EstadoSimulacion) -> void:
	## Suelta las cachés de una partida que se cierra (LiberarMotor) o que se restaura en el mismo estado.
	_vistas.erase(e.get_instance_id())
	_proxima.erase(e.get_instance_id())


static func _lee(m: MotorTurno) -> Dictionary:
	return m.estado.extra.get(CLAVE, _VACIO)  # sin crear la clave: una partida sin líneas abiertas no cambia de huella


static func _st(m: MotorTurno) -> Dictionary:
	if not m.estado.extra.has(CLAVE):
		m.estado.extra[CLAVE] = {}
	return m.estado.extra[CLAVE]


static func hoy(m: MotorTurno) -> int:
	## Último día de la semana en curso (la cabecera, Barras.fecha_iso, muestra el primero), en días desde el 1-ene-1970. La semana en que
	## cae el gobierno (crisis o fin del mandato, antes de seguir la carrera) se cuenta todavía con el reloj del gobierno.
	var e := m.estado
	var cal: Dictionary = m.catalogo_leyes["calendario"]
	var gob := e.etapa == "gobierno" or (not MotorTurno.ETAPAS_JUEGO.has(e.etapa) and e.etapa != "derrota_electoral")
	var base := String(cal["fecha_inicio_mandato"] if (gob or e.ciclo > 1) else cal["fecha_inicio_campana"])
	if e.etapa == "previa" and e.ciclo == 1:  # desde el ciclo 2 la etapa previa corta va en el reloj de la carrera (PreviaCiclos), como Barras
		base = m.mod.previa.fecha_inicio()
	var dias := (e.dia_actual - 1) if gob else (e.turno_actual - 1) * e.dias_por_turno
	return _dias(base) + dias + (e.dias_carrera if e.ciclo > 1 else 0) + e.dias_por_turno - 1


static func apertura(m: MotorTurno, l: Dictionary) -> int:
	## Día efectivo de apertura: el oficial menos el adelanto de la carta, si se jugó.
	var s: Dictionary = _lee(m).get(String(l["id"]), _VACIO)
	return _dias(String(l["apertura"])) - int(s.get("adelanto", 0))


static func jugar(m: MotorTurno, carta: Dictionary, efectos_final: Array, region: String) -> bool:
	## La carta de una línea real: anota el impulso en vez de abrir una obra. false si la carta no es de una línea real.
	## La aprobación llega con la inauguración si la línea abre dentro de este mandato; si abre después (L8 y la Línea A en el primer
	## gobierno), llega al anunciarla, como antes, y la promesa de campaña se da por cumplida: así la carta no es una trampa.
	var l := de_carta(m, String(carta["id"]))
	if l.is_empty():
		return false
	var st := _st(m)
	var id := String(l["id"])
	var s: Dictionary = st.get(id, {})
	var e := m.estado
	var ahora := hoy(m)
	var inicio := ahora - e.dias_por_turno + 1
	var oficial := _dias(String(l["apertura"]))
	var acelera := String(carta.get("meta", _VACIO).get("modo", "")) == "acelerar"
	region = String(l.get("region", "")) if String(l.get("region", "")) != "" else region  # la región de la línea manda, no la tocada en el mapa
	s["jugada"] = e.turno_actual
	s["adelanto"] = clampi(oficial - inicio, 0, int(cfg(m)["adelanto_dias"])) if acelera else 0  # nunca a una fecha ya pasada
	s["region"] = region
	var fin_mandato := ahora + (m.turnos_mandato() - e.turno_actual) * e.dias_por_turno
	var ya := s.has("abierta") or oficial - int(s["adelanto"]) > fin_mandato
	s["efectos"] = [] if ya else efectos_final.duplicate(true)
	st[id] = s
	if ya:  # abierta ya o después de este gobierno: la aprobación y la promesa ahora, sin otra ceremonia
		for ef in efectos_final:
			m.fx.aplicar_efecto(ef, 1.0, region)
		m.fx.marcar_cumplida(String(carta["id"]))
	e.registrar_accion("linea_real_impulsada", {"linea": id, "nombre": String(l["nombre"]), "apertura": EscenarioCalendario.iso(apertura(m, l))}, true)
	return true


static func revisar(m: MotorTurno) -> void:
	## Al cerrar la semana: inaugura las líneas cuya apertura cae en ella o ya pasó. Cada una, una sola vez.
	var c := cfg(m)
	if c.is_empty():
		return
	var ahora := hoy(m)
	_heredadas(m, c, ahora)
	var k := m.estado.get_instance_id()
	var firma := _lee(m).hash()
	var px: Array = _proxima.get(k, [])
	if not px.is_empty() and int(px[1]) == firma and (int(px[0]) < 0 or ahora < int(px[0])):
		return  # casi todas las semanas: nada abre todavía
	for l in c["lineas"]:
		var id := String(l["id"])
		if (_lee(m).get(id, _VACIO) as Dictionary).has("abierta") or apertura(m, l) > ahora:
			continue
		var st := _st(m)
		var s: Dictionary = st.get(id, {})
		s["abierta"] = EscenarioCalendario.iso(mini(apertura(m, l), ahora))
		st[id] = s
		m.estado.cartas_ejecutadas[String(l["carta"])] = true  # abierta, su carta ya no se reparte
		if m.estado.etapa == "gobierno" and s.has("jugada"):
			_inaugurar(m, l, s)
			continue
		if m.estado.etapa == "gobierno":
			m.fx.marcar_cumplida(String(l["carta"]))  # prometiste la línea y abrió en tu gobierno: promesa cumplida (la carta ya no se juega)
		# sin impulso tuyo la línea abre igual (ceremonia si gobiernas, ObrasVista.inauguradas), pero no es obra tuya ni trae aprobación
		m.estado.registrar_accion("linea_real_abierta", {"linea": id, "nombre": String(l["nombre"]), "impulsada": s.has("jugada"), "region": String(l["region"])}, true)
	var prox := -1  # -1: ya no queda ninguna por abrir
	for l in c["lineas"]:
		if not (_lee(m).get(String(l["id"]), _VACIO) as Dictionary).has("abierta"):
			prox = apertura(m, l) if prox < 0 else mini(prox, apertura(m, l))
	_proxima[k] = [prox, _lee(m).hash()]


static func _heredadas(m: MotorTurno, c: Dictionary, ahora: int) -> void:
	## Obras de una línea real abiertas por su carta antes de este cambio (un estado restaurado, un escenario con obras): la que sigue en
	## curso pasa a ser un impulso (su aprobación llega con la inauguración) y la ya terminada cuenta como su inauguración. Nunca dos.
	var e := m.estado
	var k := e.get_instance_id()
	var primera := not _vistas.has(k)  # las obras en curso de una línea real solo pueden venir de un estado restaurado: se miran al empezar
	var desde := int(_vistas.get(k, 0))  # las obras terminadas se revisan una vez: solo las nuevas
	_vistas[k] = e.obras_terminadas.size()
	if not primera and desde >= e.obras_terminadas.size():
		return
	for l in c["lineas"]:
		var cid := String(l["carta"])
		var id := String(l["id"])
		for i in range(e.obras_en_curso.size() - 1 if primera else -1, -1, -1):
			var o: Dictionary = e.obras_en_curso[i]
			if String(o["carta_id"]) == cid:
				e.obras_en_curso.remove_at(i)
				var st := _st(m)
				if not (st.get(id, _VACIO) as Dictionary).has("jugada"):
					st[id] = {"jugada": e.turno_actual, "adelanto": 0, "efectos": o["efectos_final"], "region": String(o["region"])}
		if not (_lee(m).get(id, _VACIO) as Dictionary).has("abierta"):
			for o in e.obras_terminadas.slice(desde):
				if String(o["carta_id"]) == cid and String(o.get("linea_real", "")) == "":
					var st := _st(m)
					var s: Dictionary = st.get(id, {})
					s["abierta"] = EscenarioCalendario.iso(ahora)
					st[id] = s
					e.cartas_ejecutadas[cid] = true
					break


static func _inaugurar(m: MotorTurno, l: Dictionary, s: Dictionary) -> void:
	## Impulsada por ti y abierta en tu gobierno: una obra tuya terminada esta semana (ceremonia, registro, conteo de obras y aprobación).
	var e := m.estado
	var region := String(l.get("region", "")) if String(l.get("region", "")) != "" else String(s.get("region", ""))  # también en partidas guardadas con otra
	var dias := maxi(1, e.turno_actual - int(s.get("jugada", e.turno_actual)) + 1) * e.dias_por_turno  # desde que la impulsaste
	var obra := {"id": "linea_real_%s" % String(l["id"]), "nombre": String(l["nombre"]), "carta_id": String(l["carta"]),
			"region": region, "dias_totales": dias, "dias_avanzados": dias, "fase": 5, "retrasos": 0,
			"efectos_final": s.get("efectos", []), "linea_real": String(l["id"])}
	e.obras_terminadas.append(obra)
	for ef in obra["efectos_final"]:
		m.fx.aplicar_efecto(ef, 1.0, region)
	m.fx.marcar_cumplida(String(l["carta"]))
	e.registrar_accion("obra_terminada", {"obra": obra["id"], "nombre": obra["nombre"], "retrasos": 0, "linea_real": String(l["id"])}, true)


static func aperturas(m: MotorTurno) -> Dictionary:
	## {id: fecha AAAA-MM-DD} con la que el mapa abre cada línea en esta partida: la de su inauguración o la efectiva.
	var r := {}
	if m == null:
		return r
	var st := _lee(m)
	for l in cfg(m).get("lineas", []):
		var s: Dictionary = st.get(String(l["id"]), _VACIO)
		r[String(l["id"])] = String(s.get("abierta", EscenarioCalendario.iso(apertura(m, l))))
	return r


static func pendientes(m: MotorTurno) -> Array[Dictionary]:
	## Líneas reales que impulsaste y aún no abren: [{linea, nombre, apertura AAAA-MM-DD}], la más próxima primero (Obras en curso).
	var r: Array[Dictionary] = []
	if m == null:
		return r
	var st := _lee(m)
	for l in cfg(m).get("lineas", []):
		var s: Dictionary = st.get(String(l["id"]), _VACIO)
		if s.has("jugada") and not s.has("abierta"):
			r.append({"linea": String(l["id"]), "nombre": String(l["nombre"]), "apertura": EscenarioCalendario.iso(apertura(m, l))})
	r.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["apertura"]) < String(b["apertura"]))
	return r
