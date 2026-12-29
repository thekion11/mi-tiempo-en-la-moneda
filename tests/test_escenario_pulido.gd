extends SceneTree
## Pulido del editor de escenarios (§FD): (1) la bancada fija de un escenario que empieza en el gobierno vale para el arranque y en la
## elección siguiente su mitad del Senado que no se vota se conserva (EleccionParlamentaria.calcular con `fijo`); (4) cada error que
## arma sim/ (Escenario, EscenarioCongreso, InicioEscenario, EscenarioEventos) tiene plantilla en ErroresEscenario y traducción en
## en.po, y en inglés sale traducido; (5) instantánea a media partida con fuerza por región y con inicio en el gobierno: restaurar y
## seguir da lo mismo que la partida sin cortar.

const FUENTES := ["res://sim/escenario.gd", "res://sim/escenario_congreso.gd", "res://sim/inicio_escenario.gd", "res://sim/escenario_eventos.gd", "res://sim/escenario_calendario.gd", "res://sim/escenario_modos.gd", "res://sim/escenario_cartas.gd", "res://sim/escenario_cartas_propias.gd", "res://sim/escenario_camaras.gd", "res://sim/escenario_economia.gd", "res://sim/escenario_cascara.gd", "res://sim/escenario_finales.gd",
	"res://sim/escenario_medidor.gd", "res://sim/escenario_legitimidad.gd", "res://sim/escenario_ramas.gd", "res://sim/escenario_ruta.gd", "res://sim/escenario_apoyo.gd"]  # 29-dic-2026: medidor, legitimidad, ramas, ruta y apoyo
## Plantillas que no salen tal cual de sim/: la variante de otra con su pieza final vacía («%s lleva «titulo» y «descripcion»%s.» sin efectos).
const VARIANTES := ["%s lleva «titulo» y «descripcion»."]
## Plantillas cuya traducción al inglés se escribe igual (solo cambia lo que va en las marcas).
const IGUALES := ["%s: «%s» %s.", "«medidor.%s» %s.", "«medidor.lectura.%s» %s.", "%s: «texto» %s.", "«legitimidad.%s» %s."]

var fallos := 0
var _datos: Dictionary = {}


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _muestra(id: String) -> Dictionary:
	return Datos.leer_json("res://data/escenarios/%s.json" % id)


func _con(base: Dictionary, campos: Dictionary) -> Dictionary:
	var e := base.duplicate(true)
	e.merge(campos, true)
	return e


func _partido(datos: Dictionary, esc: Variant) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = esc
	return partido


func _foto(m: MotorTurno) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _jugar(m: MotorTurno, semilla: int, semanas: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	for _s in range(semanas):
		if m.estado.resultado_final.size() > 0:
			return
		if m.gabinete.pendiente_confirmar():
			m.elegir_gabinete(m.estado.gabinete.duplicate())
		Bots.jugar_turno(m, "codicioso", rng)
		if m.estado.eleccion_pendiente(int(m.catalogo_leyes["hemiciclo"]["semanas_campana"])):
			Bots.elegir(m, _datos, "codicioso", rng)  # la elección de la 1ª vuelta (y la segunda, si toca)
		else:
			m.terminar_turno()


# --- (1) bancada fija y la elección siguiente ---

func _bancada_fija(datos: Dictionary) -> void:
	var ce: Dictionary = EleccionParlamentaria.con_distritos(datos["leyes"]["congreso_electo"], datos["leyes"])
	var total := int(datos["leyes"]["hemiciclo"]["total_senadores"])
	var no_votan := 0
	for id in ce["senadores_por_region"]:
		if not (ce["renovacion_senado"]["par"] as Array).has(id):
			no_votan += int(ce["senadores_por_region"][id])
	var filas: Array = []
	for r in datos["regiones"]:
		filas.append({"id": String(r["id"]), "voto": 30.0})
	var fijo := {"senadores": 10, "diputados": 20, "por_region": {}, "grupo": "impar", "heredado": 0, "fijo": true}
	var con_fijo := EleccionParlamentaria.calcular(filas, ce, 2, 4, total, fijo)
	var esperado := roundi(10.0 * float(no_votan) / float(total))
	_check(int(con_fijo["heredado"]) == esperado, "la mitad del Senado que no se vota conserva la parte de la bancada fija (%d, esperado %d)" % [int(con_fijo["heredado"]), esperado])
	var votados := 0
	for id in con_fijo["por_region"]:
		votados += int(con_fijo["por_region"][id]["senadores"])
	_check(int(con_fijo["senadores"]) == votados + esperado, "senadores = los elegidos + los que conserva la bancada fija")
	var sin_fijo := fijo.duplicate()
	sin_fijo.erase("fijo")
	var normal := EleccionParlamentaria.calcular(filas, ce, 2, 4, total, sin_fijo)
	_check(int(normal["heredado"]) == roundi(4.0 * float(ce["senado_heredado_fraccion"]) * float(no_votan) / float(total)), "sin «fijo» se usa la afiliación como siempre")
	_check(not con_fijo.has("fijo") and not (con_fijo["por_region"] as Dictionary).is_empty(), "después de la elección el Congreso es uno normal (con regiones, sin «fijo»)")
	# en la partida: escenario con bancada fija, ciclo 2
	var esc := _con(_muestra("chile_2025"), {"inicio": "gobierno", "bancada_propia": {"senadores": 6, "diputados": 6}})
	var m := Partida.crear(datos, 5, _partido(datos, esc))
	_check(bool(m.estado.extra["congreso"].get("fijo", false)), "la bancada del escenario queda marcada como fija al empezar")
	m.estado.ciclo = 2
	var f2: Array = []
	for id in m.estado.aprobacion_regional.keys():
		f2.append({"id": String(id), "voto": float(m.estado.aprobacion_regional[id])})
	var cong := m.mandato.elegir_congreso(f2)
	_check(int(cong["heredado"]) == roundi(6.0 * float(no_votan) / float(total)) and not cong.has("fijo"), "en la elección del ciclo 2 la bancada fija conserva su parte del Senado y luego es normal (%s)" % str(cong.get("heredado")))
	m.cerrar()


# --- (4) errores traducibles ---

func _plantillas_de_sim() -> Array[String]:
	var out: Array[String] = []
	var rx := RegEx.create_from_string("append\\(\"((?:[^\"\\\\]|\\\\.)*)\"")
	for f in FUENTES:
		for m in rx.search_all(FileAccess.get_file_as_string(f)):
			if not out.has(m.get_string(1)):
				out.append(m.get_string(1))
	return out


func _traducciones() -> void:
	var de_sim := _plantillas_de_sim()
	_check(de_sim.size() >= 60, "se leyeron los mensajes de sim/ (%d)" % de_sim.size())
	var faltan := de_sim.filter(func(p: String) -> bool: return not ErroresEscenario.PLANTILLAS.has(p))
	_check(faltan.is_empty(), "cada mensaje de sim/ tiene plantilla en ErroresEscenario: faltan %s" % str(faltan))
	var sobran := ErroresEscenario.PLANTILLAS.filter(func(p: String) -> bool: return not de_sim.has(p) and not VARIANTES.has(p))
	_check(sobran.is_empty(), "ErroresEscenario no guarda plantillas que sim/ ya no usa: %s" % str(sobran))
	var src := FileAccess.get_file_as_string(FUENTES[0]) + FileAccess.get_file_as_string(FUENTES[3])
	for pz in ErroresEscenario.PIEZAS:
		_check(src.contains("\"%s\"" % pz) or pz in ["título", "descripción", "autor", "senadores", "diputados"], "la pieza «%s» sigue en sim/" % pz)
	_check(ErroresEscenario.texto("El título no puede quedar vacío.") == "El título no puede quedar vacío.", "en español el mensaje queda tal cual")
	Idioma.aplicar("en")
	var po := FileAccess.get_file_as_string("res://game/i18n/en.po")
	var sin_traduccion: Array[String] = []
	for p in ErroresEscenario.PLANTILLAS + ErroresEscenario.PIEZAS:
		if not po.contains("msgid \"%s\"\n" % p.c_escape()) or (TranslationServer.translate(p) == p and not IGUALES.has(p)):
			sin_traduccion.append(p)
	_check(sin_traduccion.is_empty(), "todas las plantillas y piezas tienen traducción en en.po: %s" % str(sin_traduccion))
	var casos := {
		"El título no puede quedar vacío.": "The title cannot be empty.",
		"Partido «liga_laica»: «nombre» tiene más de 40 caracteres.": "Party «liga_laica»: «nombre» has more than 40 characters.",
		"Partido «liga_laica»: «escanos_camara» va de 0 a 155.": "Party «liga_laica»: «escanos_camara» goes from 0 to 155.",
		"Los partidos suman 52 senadores y el Senado tiene 50.": "The parties add up to 52 senators and the Senate has 50.",
		"Tu bancada (6 diputados) y los partidos (152) pasan de 155.": "Your caucus (6 deputies) and the parties (152) go over 155.",
		"«bancada_propia.senadores» va de 0 a 50.": "«bancada_propia.senadores» goes from 0 to 50.",
		"«fuerza_regional» en «maule»: la fuerza de «liga_laica» va de 0 a 100.": "«fuerza_regional» in «maule»: the strength of «liga_laica» goes from 0 to 100.",
		"Evento «esc_x»: el texto de una opción no puede llevar «http».": "Event «esc_x»: the text of an option cannot contain «http».",
		"Evento 3: debe ser un objeto.": "Event 3: must be an object.",
		"Algo que sim/ no dice.": "Algo que sim/ no dice.",
	}
	for es in casos:
		_check(ErroresEscenario.texto(es) == String(casos[es]), "en inglés «%s» → «%s» (sale «%s»)" % [es, casos[es], ErroresEscenario.texto(es)])
	# errores reales de un escenario roto: ninguno queda en español
	var roto := _con(_muestra("chile_2025"), {"titulo": "", "inicio": "gobierno", "bancada_propia": {"senadores": 60, "diputados": 6, "otro": 1}})
	roto["partidos"] = {"cambiar": {"liga_laica": {"escanos_senado": 60, "color": "rojo"}}}
	var datos := Datos.cargar_todo()
	var errs := Escenario.errores(roto, datos)
	errs.append_array(Escenario.errores(_con(roto, {"titulo": "Bien"}), datos))
	for e in errs:
		var t := ErroresEscenario.texto(e)
		_check(t != e, "el error «%s» sale en inglés (%s)" % [e, t])
	Idioma.aplicar("es")


# --- (5) instantánea a media partida ---

func _gemelos(datos: Dictionary, esc: Dictionary, semilla: int, antes: int, despues: int, nombre: String) -> void:
	_check(Escenario.errores(esc, datos).is_empty(), "%s: escenario válido %s" % [nombre, str(Escenario.errores(esc, datos))])
	var a := Partida.crear(datos, semilla, _partido(datos, esc))
	_jugar(a, semilla, antes)
	var texto := Instantanea.tomar(a, "h", "s")
	var b := Instantanea.restaurar(datos, int(a.estado.semilla), Instantanea.leer(texto))
	_check(b != null and _foto(b) == _foto(a), "%s: la instantánea a media partida restaura lo mismo (semana %d, %s)" % [nombre, a.estado.turno_actual, a.estado.etapa])
	if b == null:
		a.cerrar()
		return
	_jugar(a, semilla + 1, despues)
	_jugar(b, semilla + 1, despues)
	print("  %s: semana %d de %s tras cortar en la %d" % [nombre, a.estado.turno_actual, a.estado.etapa, antes + 1])
	_check(_foto(b) == _foto(a), "%s: seguir desde la instantánea da la misma partida que sin cortar (%s, semana %d)" % [nombre, a.estado.etapa, a.estado.turno_actual])
	var g: Dictionary = JSON.parse_string(JSON.stringify(b.estado.exportar_guardado("h")))
	var r := Partida.reproducir(datos, g)
	_check(r != null and _foto(r) == _foto(a), "%s: el guardado de la partida restaurada se reproduce igual" % nombre)
	for m in [a, b, r]:
		if m != null:
			(m as MotorTurno).cerrar()


func _instantaneas(datos: Dictionary) -> void:
	var regiones := _muestra("regiones_primero")
	regiones.erase("bancada_propia")  # R2-editor: la muestra trae bancada fija; aquí los escaños salen de la fuerza por región
	regiones.erase("inicio")
	if not EscenarioCongreso.hay(regiones):
		var cat: Array = Escenario.aplicar(datos, regiones)["coalicion"]
		var fz := {}
		for i in datos["regiones"].size():
			var r: Dictionary = datos["regiones"][i]
			fz[String(r["id"])] = {String(cat[i % cat.size()]["id"]): 60, String(cat[(i + 3) % cat.size()]["id"]): 25}
		regiones["fuerza_regional"] = fz
	_gemelos(datos, regiones, 21, 6, 14, "fuerza por región desde la campaña")  # cruza la elección de la 1ª vuelta
	_gemelos(datos, _con(regiones, {"inicio": "gobierno"}), 22, 5, 8, "fuerza por región desde el gobierno")
	_gemelos(datos, _con(_muestra("chile_2025"), {"inicio": "gobierno"}), 23, 4, 8, "inicio en el gobierno")
	_gemelos(datos, _con(_muestra("chile_2025"), {"inicio": "gobierno", "bancada_propia": {"senadores": 6, "diputados": 6}}), 24, 4, 8, "inicio en el gobierno con bancada fija")


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_datos = datos
	_bancada_fija(datos)
	_traducciones()
	_instantaneas(datos)
	if fallos > 0:
		print("test_escenario_pulido: %d fallos" % fallos)
		quit(1)
		return
	print("test_escenario_pulido OK")
	quit(0)
