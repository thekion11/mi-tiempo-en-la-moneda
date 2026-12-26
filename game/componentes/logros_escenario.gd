class_name LogrosEscenario
extends RefCounted
## Logros de escenario (docs/ESCENARIOS.md, §FD; dueño, 22-dic-2026: «logros de escenario aparte»). Una partida con escenario no suma a la
## colección normal (Coleccion: finales, logros del gobierno, logros para rejugar y, por su gancho, Steam; ni al contador anónimo de
## Estadisticas): suma solo a esta lista corta, definida en data/escenarios/logros.json (fuera de la huella) y guardada aparte en
## user://logros_escenario.json. Se revisa al abrir el gabinete tras ganar (o al empezar en el gobierno) y en la pantalla de fin.
## Las partidas «con trucos» no suman. Solo presentación: no toca la simulación ni el guardado.

const RUTA_CATALOGO := "res://data/escenarios/logros.json"
const ARCHIVO := "logros_escenario.json"

static var prefijo := "user://"  # solo lo cambian las pruebas, para no tocar los logros reales
static var _catalogo: Array = []


static func ruta() -> String:
	return prefijo + ARCHIVO


static func catalogo() -> Array:
	## Logros de data/escenarios/logros.json ([{id, nombre, texto, condicion}]); vacío si falta o está dañado.
	if _catalogo.is_empty():
		var d: Variant = Datos.leer_json(RUTA_CATALOGO) if FileAccess.file_exists(RUTA_CATALOGO) else null
		_catalogo = (d as Dictionary).get("catalogo", []) if d is Dictionary else []
	return _catalogo


static func con_escenario(motor: MotorTurno) -> bool:
	## true si la partida se juega con un escenario del editor (entonces no suma a la colección normal).
	return motor != null and Escenario.hay(motor.estado.partido.get("escenario"))


static func cargar() -> Dictionary:
	## {id: fecha} de los logros de escenario ya alcanzados; vacío si no hay archivo o está dañado.
	if not FileAccess.file_exists(ruta()):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta()))
	return (d as Dictionary).get("logros", {}) if d is Dictionary and (d as Dictionary).get("logros") is Dictionary else {}


static func cumple(motor: MotorTurno, c: Dictionary) -> bool:
	## ¿La partida cumple la condición `c` del catálogo, ahora?
	var e := motor.estado
	var esc: Dictionary = e.partido.get("escenario", {})
	if bool(c.get("celebra", false)) and EscenarioLegitimidad.hay(esc):
		return false  # R1-dictadura: un gobierno medido por legitimidad (el régimen militar) no da logros que celebran
	if c.has("escenarios") and not (EpocaModos.de_epoca(esc) and (c["escenarios"] as Array).has(String(esc.get("id", "")))):
		return false  # R25: logro de una época, solo en sus gobiernos (y en uno real del índice, no una copia con el mismo id)
	if c.has("inicio") and String(esc.get("inicio", "campana")) != String(c["inicio"]):
		return false
	if c.has("modo") and not (c["modo"] if c["modo"] is Array else [c["modo"]]).any(func(m: Variant) -> bool: return _en_modo(esc, String(m))):
		return false  # «modo» puede ser una lista: basta uno
	match String(c.get("tipo", "")):
		"gana_eleccion":
			return e.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "eleccion_presidencial" and bool(a["detalle"].get("electo", false)))
		"fin_mandato":
			if e.etapa != "fin_mandato":
				return false
			var aprob := float(e.resultado_final.get("aprobacion", e.ind("aprobacion")))
			if c.has("aprobacion_min_ley") and aprob < _de_leyes(motor.catalogo_leyes, c["aprobacion_min_ley"]):
				return false
			return not c.has("aprobacion_min") or aprob >= float(c["aprobacion_min"])
		"final_evitado":  # R25: evitó ese final histórico (EscenarioFinales)
			return (e.extra.get(EscenarioFinales.EXTRA, []) as Array).has(String(c.get("final", "")))
		"epoca":
			return String(esc.get("id", "")).begins_with(String(c.get("prefijo", ""))) and EpocaModos.de_epoca(esc)  # un gobierno real del índice, no una copia ni un id inventado
	return false


static func _en_modo(esc: Dictionary, modo: String) -> bool:
	## Modos de época (EscenarioModos): «jugar_como» si el escenario trae `jugador`; «enfrentar» si trae `rival`. Solo en un escenario de
	## las épocas (EpocaModos.de_epoca, como «Viaje en el tiempo»): uno de la comunidad con esos campos no da «Cambiaste la historia» ni
	## «Mejor que el original».
	## «figura» (EpocaFiguras): un `jugador` con `cargo`, una figura que no fue la gobernante; «jugar_como» es solo el gobernante (sin cargo).
	if not EpocaModos.de_epoca(esc):
		return false
	var figura := EscenarioModos.cargo_en(esc) != ""
	match modo:
		EpocaModos.JUGAR_COMO:
			return not EscenarioModos.jugador(esc).is_empty() and not figura
		EpocaModos.ENFRENTAR:
			return not EscenarioModos.rival(esc).is_empty()
		EpocaFiguras.MODO:
			return figura
	return false


static func _de_leyes(leyes: Dictionary, ruta: Variant) -> float:
	## Umbral que fija una regla del juego (data/leyes.json), por su ruta [sección, …, clave]; INF si no existe (el logro no se da).
	var v: Variant = leyes
	for k in (ruta if ruta is Array else []):
		v = (v as Dictionary).get(String(k)) if v is Dictionary else null
	return float(v) if v is float or v is int else INF


static func revisar(motor: MotorTurno, fecha: String = "") -> Array[String]:
	## Suma los logros de escenario que la partida cumple; devuelve los nuevos (idempotente). Nada sin escenario o con trucos.
	var nuevos: Array[String] = []
	if not con_escenario(motor) or motor.mod.trucos.con_trucos():
		return nuevos
	var hechos := cargar()
	for l in catalogo():
		var id := String(l["id"])
		if not hechos.has(id) and cumple(motor, l.get("condicion", {})):
			hechos[id] = fecha if fecha != "" else Time.get_date_string_from_system()
			nuevos.append(id)
	if not nuevos.is_empty():
		var f := FileAccess.open(ruta(), FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"logros": hechos}))
	return nuevos


static func filas() -> Array:
	## Para la colección: [{id, titulo, texto, logrado}], los alcanzados primero, en el orden del catálogo.
	var hechos := cargar()
	var res: Array = []
	for l in catalogo():
		res.append({"id": String(l["id"]), "titulo": l["nombre"], "texto": l["texto"], "logrado": hechos.has(String(l["id"]))})
	return res.filter(func(x: Dictionary) -> bool: return x["logrado"]) + res.filter(func(x: Dictionary) -> bool: return not x["logrado"])


static func texto_nuevos(ids: Array) -> String:
	## «Nuevo logro de escenario: …» ("" si no hay nuevos).
	if ids.is_empty():
		return ""
	var nombres: Array[String] = []
	for l in catalogo():
		if ids.has(String(l["id"])):
			nombres.append("«%s»" % Idioma.t(String(l["nombre"])))
	return (Idioma.t("Nuevo logro de escenario: ") if nombres.size() == 1 else Idioma.t("Nuevos logros de escenario: ")) + ", ".join(nombres)
