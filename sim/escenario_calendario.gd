class_name EscenarioCalendario
extends RefCounted
## Calendario propio de un escenario (§FD, motor de épocas: «Propuesta para lo que sigue», punto 1; docs/ESCENARIOS.md y docs/EPOCAS.md).
## Campo opcional de la raíz: `"calendario": {"inicio_mandato": "1990-03-11"}`. Escenario.aplicar lo aplica sobre la COPIA de las leyes
## (la huella no cambia y el escenario viaja en el guardado, así que el replay es el mismo): el mandato empieza ese día y las demás
## fechas del calendario y de la etapa previa se corren los mismos días (campaña, vueltas, inscripción). Así la cabecera, los hitos, el
## gráfico del mandato y el mes de los eventos de temporada (DirectorEventos.mes_actual) siguen la época. La duración del mandato no
## cambia (hemiciclo.duracion_mandato_dias; los hechos de mandatos más largos ya vienen comprimidos, EpocaEventos).
## Con un calendario corrido se apagan, en la copia, las secciones que nombran el Chile de hoy: elecciones regionales y municipales de
## mitad de mandato (gobernadores electos desde 2021; intermedias.elecciones vacía y sin repetir), elecciones de los países vecinos
## (fechas reales de 2026 a 2029) y cumbres del continente (membresías de 1994, 1996 y 2012). La Ley de Presupuestos y el plebiscito
## siguen: sus años salen del inicio del mandato. Sin desplazamiento (la fecha del juego), las leyes no cambian.
## Fechas con DesafioSemanal.dias_civiles y fecha_civil (calendario gregoriano, cualquier año; sin el reloj ni la zona horaria).
## `fin_mandato` (opcional, R2-epocas_cascara, 23-dic-2026): el último día del gobierno. En la copia, hemiciclo.duracion_mandato_dias pasa a
## las semanas enteras entre los dos días (hacia arriba), así cada gobierno de época dura lo que duró (Epoca.a_escenario pone un mínimo de
## semanas y, con un final histórico evitable, el fin constitucional). Sin él, el mandato del juego (1.460 días).
## Seguridad: objeto con solo `inicio_mandato` (y `fin_mandato`, una fecha que existe y posterior al inicio), una fecha AAAA-MM-DD que existe, desde el año 1001 (ANIO_MIN) y no posterior al inicio del
## mandato del juego. Política (reglas.json): año desde `anio_min_calendario` (1541, el primer gobierno de las épocas).

const CAMPO := "calendario"
const CLAVES := ["inicio_mandato", "fin_mandato"]
const PATRON := "^[0-9]{4}-[0-9]{2}-[0-9]{2}$"
const ANIO_MIN := 1001  # seguridad: el primer año aceptado (el mensaje dice el mismo; tools/validar_escenarios.py usa el mismo)
const SECCIONES_FECHAS := ["calendario", "etapa_previa"]  # secciones de leyes.json con fechas «fecha_…» que se corren
## Revisión de 0.10.0: antes de 2020 la Cámara se llamaba «Cámara de Diputados» (data/instituciones.json, «camara»: desde 2020 la
## institución usa «Cámara de Diputadas y Diputados»). Una época que empieza antes muestra el nombre de entonces (solo el nombre).
const CAMARA_NOMBRE_DESDE := "2020-01-01"
const CAMARA_NOMBRE_ANTES := "Cámara de Diputados"


static func hay(e: Dictionary) -> bool:
	## true si el escenario trae un calendario propio.
	return e.get(CAMPO) is Dictionary and not (e[CAMPO] as Dictionary).is_empty()


static func otro_tiempo(esc: Variant) -> bool:
	## ¿La partida empieza en otra fecha que la del juego? Los sistemas con textos de hoy (indultos §IN, cartas §VC) no aparecen ahí.
	return esc is Dictionary and hay(esc)


static func forma_valida(e: Dictionary) -> bool:
	## Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
	return not e.has(CAMPO) or e[CAMPO] is Dictionary


static func dias(iso: String) -> int:
	## Días desde el 1-ene-1970 de una fecha AAAA-MM-DD (negativos antes de 1970).
	var p := iso.split("-")
	return DesafioSemanal.dias_civiles(int(p[0]), int(p[1]), int(p[2]))


static func iso(n: int) -> String:
	## Fecha AAAA-MM-DD del día `n` desde el 1-ene-1970.
	var f := DesafioSemanal.fecha_civil(n)
	return "%04d-%02d-%02d" % [f.x, f.y, f.z]


static func fecha_valida(v: Variant) -> bool:
	## ¿Es una fecha AAAA-MM-DD que existe? (el 30 de febrero no: al ida y vuelta cambia).
	return v is String and Escenario._calza(PATRON, String(v)) and iso(dias(String(v))) == String(v)


static func correr(fecha: String, n: int) -> String:
	## La fecha `n` días después (o antes, con `n` negativo).
	return iso(dias(fecha) + n)


static func errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void:
	## Errores del campo `calendario` (ver la cabecera: seguridad siempre; política con `politica`).
	if not e.has(CAMPO):
		return
	var c: Variant = e[CAMPO]
	if not (c is Dictionary):
		out.append("«calendario» debe ser un objeto.")
		return
	for k in (c as Dictionary).keys():
		if not (String(k) in CLAVES):
			out.append("«calendario»: campo desconocido «%s»." % String(k))
	var hoy := String(datos["leyes"]["calendario"]["fecha_inicio_mandato"])
	var minimo := maxi(int(r.get("anio_min_calendario", 0)) if politica else 0, ANIO_MIN)
	var f: Variant = (c as Dictionary).get("inicio_mandato")
	if not fecha_valida(f) or int(String(f).left(4)) < minimo or String(f) > hoy:
		out.append("«calendario.inicio_mandato» va como AAAA-MM-DD: una fecha que exista, desde el año %d y no después del %s." % [minimo, hoy])
	if (c as Dictionary).has("fin_mandato"):
		var fin: Variant = c["fin_mandato"]
		if not fecha_valida(fin) or not fecha_valida(f) or dias(String(fin)) <= dias(String(f)):
			out.append("«calendario.fin_mandato» va como AAAA-MM-DD: una fecha que exista y posterior al inicio del mandato.")
		elif politica and (dias(String(fin)) - dias(String(f)) > int(r.get("max_dias_mandato", 0))):
			out.append("«calendario.fin_mandato»: el mandato dura a lo más %d días." % int(r.get("max_dias_mandato", 0)))


static func dias_mandato(e: Dictionary, leyes_juego: Dictionary) -> int:
	## Días del mandato con el calendario del escenario: semanas enteras hasta `fin_mandato` (hacia arriba) o los del juego.
	var h: Dictionary = leyes_juego["hemiciclo"]
	var c: Variant = e.get(CAMPO)
	if not (c is Dictionary) or not fecha_valida((c as Dictionary).get("fin_mandato")) or not fecha_valida((c as Dictionary).get("inicio_mandato")):
		return int(h["duracion_mandato_dias"])
	var dpt := maxi(1, int(h["dias_por_turno"]))
	var n := maxi(1, dias(String(c["fin_mandato"])) - dias(String(c["inicio_mandato"])))
	return ((n + dpt - 1) / dpt) * dpt


static func datos_con(datos: Dictionary, e: Dictionary) -> Dictionary:
	## `datos` con las leyes del calendario del escenario (copia de primer nivel), para medir días y semanas contra su mandato; `datos`
	## tal cual sin un calendario válido.
	if not hay(e):
		return datos
	var out: Array[String] = []
	errores(e, datos, {}, out, false)
	if not out.is_empty():
		return datos
	var d := datos.duplicate()
	d["leyes"] = leyes(datos["leyes"], e)
	return d


static func leyes(leyes_juego: Dictionary, e: Dictionary) -> Dictionary:
	## Leyes con el calendario del escenario (supone el escenario ya validado): copia de primer nivel con las secciones que cambian copiadas.
	## Sin desplazamiento, las mismas leyes (el mismo objeto).
	var cal: Dictionary = leyes_juego["calendario"]
	var n := dias(String(e[CAMPO]["inicio_mandato"])) - dias(String(cal["fecha_inicio_mandato"]))
	var dm := dias_mandato(e, leyes_juego)
	var l := leyes_juego.duplicate()
	if dm != int(leyes_juego["hemiciclo"]["duracion_mandato_dias"]):
		var hc: Dictionary = (leyes_juego["hemiciclo"] as Dictionary).duplicate()
		hc["duracion_mandato_dias"] = dm  # duración real del gobierno de la época
		l["hemiciclo"] = hc
	if n == 0:
		return l if dm != int(leyes_juego["hemiciclo"]["duracion_mandato_dias"]) else leyes_juego
	for sec in SECCIONES_FECHAS:
		if not (l.get(sec) is Dictionary):
			continue
		var s: Dictionary = (l[sec] as Dictionary).duplicate()
		for k in s.keys():
			if String(k).begins_with("fecha_") and fecha_valida(s[k]):
				s[k] = correr(String(s[k]), n)
		l[sec] = s
	if String(e[CAMPO]["inicio_mandato"]) < CAMARA_NOMBRE_DESDE and l.get("congreso") is Dictionary and l["congreso"].get("nombres") is Dictionary:
		var co: Dictionary = (l["congreso"] as Dictionary).duplicate()
		var nom: Dictionary = (co["nombres"] as Dictionary).duplicate()
		nom["camara"] = CAMARA_NOMBRE_ANTES  # el nombre de la época (las leyes de los datos no se tocan: copia)
		co["nombres"] = nom
		l["congreso"] = co
	if l.get("intermedias") is Dictionary:
		var im: Dictionary = (l["intermedias"] as Dictionary).duplicate()
		im["elecciones"] = []  # gobernadores regionales electos desde 2021: sin elecciones de mitad de mandato de hoy
		im["repetir_cada_gobierno"] = false
		l["intermedias"] = im
	if l.get("elecciones_vecinas") is Dictionary:
		var ve: Dictionary = (l["elecciones_vecinas"] as Dictionary).duplicate()
		ve["lista"] = []  # fechas reales de 2026 a 2029
		l["elecciones_vecinas"] = ve
	if l.get("exterior") is Dictionary:
		var ex: Dictionary = (l["exterior"] as Dictionary).duplicate()
		ex["cumbres"] = []  # APEC, Alianza del Pacífico y Mercosur con las membresías de hoy
		l["exterior"] = ex
	return l
