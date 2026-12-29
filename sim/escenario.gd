class_name Escenario
extends RefCounted
## Escenarios del editor (docs/ESCENARIOS.md, docs/DECISIONES.md §FD, 22-dic-2026): un archivo JSON que solo trae lo que cambia sobre los
## datos del juego (partidos de la coalición, ministros y eventos propios, sim/escenario_eventos.gd). Se aplica una vez, antes de armar el motor, sobre una COPIA de los catálogos:
## `datos` nunca se toca, así que la huella de los datos no cambia y otra partida sin escenario sigue igual. El escenario completo viaja
## dentro del guardado (partido.escenario) y se vuelve a aplicar al reproducir o al restaurar una instantánea. Sin azar.
## Dos niveles de revisión: `errores(esc, datos)` aplica además la política del formato (data/escenarios/reglas.json: largos, textos,
## patrones, cantidad de partidos, siglas únicas) y es lo que usa la interfaz antes de jugar o importar; `aplicar` y `Partida.crear` solo
## exigen la seguridad (tipos, ids que existen, rangos y sumas que fija leyes.json), que no depende de reglas.json: cambiar esas reglas no
## cambia cómo se reproduce un guardado ya hecho. Un escenario que no pasa la seguridad no se aplica y Partida.crear lo quita del partido.

const RAIZ := ["formato", "version", "id", "titulo", "autor", "descripcion", "ficcion", "partidos", "ministros", "fuerza_regional", "inicio", "bancada_propia", "gabinete_sugerido", "eventos", "quitar_eventos_reales", "quitar_eventos", "mover_eventos", "calendario", "jugador", "rival", "historia_siguiente", "quitar_cartas", "conservar_cartas", "congreso", "sin_congreso", "economia", "cartas", "legitimidad", "cascara", "finales", "medidor"]  # medidor: EscenarioMedidor; cascara: EscenarioCascara; finales: EscenarioFinales; inicio, bancada y gabinete: InicioEscenario; eventos, quitar y mover: EscenarioEventos; calendario: EscenarioCalendario; jugador, rival e historia: EscenarioModos; quitar_cartas y conservar_cartas: EscenarioCartas; cartas: EscenarioCartasPropias; congreso y sin_congreso: EscenarioCamaras; economia: EscenarioEconomia; legitimidad: EscenarioLegitimidad
const NO_ESCENARIOS := ["reglas.json", "logros.json", "medidas.json"]  # archivos de data/escenarios/ que no son escenarios (reglas del formato, logros de escenario y dificultad medida con bots)
const SECCIONES_PARTIDOS := ["quitar", "cambiar", "agregar"]
const CAMPOS := ["nombre", "sigla", "alias_bloque", "color", "ideologia", "region_fuerte", "lider_nombre", "escanos_senado", "escanos_camara"]
const CAMPOS_NUEVO := ["id", "basado_en"]
## Lo que pide y rechaza un partido (épocas: cada bando trae los suyos; sin ellos copia los del partido en que se basa). Listas de ids
## sin repetir: categorías de las cartas o de los partidos del juego, y cargos de data/ministros.json (`ministerio`).
const LISTAS := ["categorias_pedidas", "categorias_rechazadas", "ministerios_pedidos"]
const CAMPOS_MINISTRO := ["alias", "partido"]
const TEXTOS := ["nombre", "alias_bloque", "lider_nombre"]
const RUTA_REGLAS := "res://data/escenarios/reglas.json"
const SIN_MILITANCIA := "independiente"  # el valor que ya usa data/ministros.json para los ministros sin partido
## Espacios de Unicode que, además de los caracteres de código 32 o menor, dejan un texto «en blanco» (en_blanco). La misma lista que
## tools/validar_escenarios.py › ESPACIOS: los de str.isspace de Python por encima de 32 (NEL, sin separación, ogham, los de U+2000 a
## U+200A, separadores de línea y párrafo, estrecho, matemático e ideográfico).
const ESPACIOS := "\u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000"

static var _reglas_disco: Dictionary = {}


static func reglas(datos: Dictionary = {}) -> Dictionary:
	## Límites del formato (data/escenarios/reglas.json): los de `datos` si Datos.cargar_todo los trajo; si no, los del disco (una vez).
	var r: Variant = datos.get("escenario_reglas")
	if r is Dictionary and not (r as Dictionary).is_empty():
		return r
	if _reglas_disco.is_empty():
		var leido: Variant = Datos.leer_json(RUTA_REGLAS)
		_reglas_disco = leido if leido is Dictionary else {}
	return _reglas_disco


static func hay(esc: Variant) -> bool:
	## true si `esc` es un escenario no vacío (un partido sin escenario guarda {} o nada).
	return esc is Dictionary and not (esc as Dictionary).is_empty()


static func _s(v: Variant) -> String:
	## Texto de un valor que viene del usuario: "" si no es texto (String(x) con un número o una lista corta la función en Godot 4).
	return v if v is String else ""


static func en_blanco(s: String) -> bool:
	## true si el texto no tiene nada visible: vacío o solo caracteres de código 32 o menor y espacios de Unicode (ESPACIOS). Misma regla en
	## Python (validar_escenarios._en_blanco): strip_edges de Godot solo quita los de código 32 o menor y str.strip de Python, más.
	for i in range(s.length()):
		if s.unicode_at(i) > 32 and not ESPACIOS.contains(s[i]):
			return false
	return true


static func _entero(v: Variant) -> bool:
	return (v is int) or ((v is float) and is_finite(float(v)) and float(v) == floorf(float(v)))


static func _texto_ok(t: Variant, maximo: int, obligatorio: bool, r: Dictionary, politica := true) -> String:
	## "" si el texto sirve; si no, el motivo. Sin enlaces, etiquetas, marcas ni caracteres de control o invisibles (se muestra tal cual).
	## Sin `politica` solo exige que sea texto (la seguridad no depende de reglas.json).
	if t == null and not obligatorio:
		return ""
	if not (t is String):
		return "debe ser texto"
	if not politica:
		return ""
	var s: String = t
	if en_blanco(s):
		return "no puede quedar vacío" if obligatorio else ""
	if s.length() > maximo:
		return "tiene más de %d caracteres" % maximo
	var bajo := s.to_lower()
	for p in r.get("prohibido_en_textos", []):
		if bajo.contains(String(p)):
			return "no puede llevar «%s»" % String(p)
	for i in range(s.length()):
		var u := s.unicode_at(i)
		if u < 32 or (r.get("caracteres_invisibles", []) as Array).any(func(par: Array) -> bool: return u >= int(par[0]) and u <= int(par[1])):
			return "tiene un carácter no permitido"
	return ""


static func _calza(patron: String, valor: String) -> bool:
	## El patrón debe cubrir el valor entero (el «$» de RegEx deja pasar un salto de línea al final).
	var re := RegEx.new()
	if re.compile(patron) != OK:
		return false
	var m := re.search(valor)
	return m != null and m.get_start() == 0 and m.get_end() == valor.length()


static func forma_valida(esc: Variant) -> bool:
	## Revisión estructural sin los catálogos (la usa ValidarGuardado): objeto, formato y versión conocidos, solo claves conocidas y tamaño.
	if not hay(esc):
		return false
	var r := reglas()
	var e: Dictionary = esc
	if _s(e.get("formato")) != _s(r.get("formato")) or not _entero(e.get("version")) or int(e["version"]) != int(r.get("version", 0)):
		return false
	for k in e.keys():
		if not (String(k) in RAIZ):
			return false
	if e.has("partidos") and not (e["partidos"] is Dictionary):
		return false
	if e.has("ministros") and not (e["ministros"] is Dictionary):
		return false
	if e.has(EscenarioCongreso.CAMPO) and not (e[EscenarioCongreso.CAMPO] is Dictionary):
		return false
	if not InicioEscenario.forma_valida(e) or not EscenarioEventos.forma_valida(e) or not EscenarioCalendario.forma_valida(e) or not EscenarioModos.forma_valida(e) \
			or not EscenarioCartas.forma_valida(e) or not EscenarioCartasPropias.forma_valida(e) or not EscenarioCamaras.forma_valida(e) \
			or not EscenarioEconomia.forma_valida(e) or not EscenarioLegitimidad.forma_valida(e) or not EscenarioCascara.forma_valida(e) or not EscenarioFinales.forma_valida(e) or not EscenarioMedidor.forma_valida(e):
		return false
	return JSON.stringify(e).length() <= int(r.get("max_bytes", 0))


static func errores(esc: Variant, datos: Dictionary, politica := true) -> Array[String]:
	## Lista de errores en español (vacía si el escenario se puede jugar). Revisa forma, textos, ids, sumas de escaños y partidos finales.
	## `politica` false: solo la seguridad, sin reglas.json (lo que usan aplicar y Partida.crear; ver la cabecera).
	var out: Array[String] = []
	if not (esc is Dictionary):
		out.append("El escenario no es un objeto JSON.")
		return out
	var r := reglas(datos)
	var e: Dictionary = esc
	if politica and JSON.stringify(e).length() > int(r.get("max_bytes", 0)):
		out.append("El escenario pesa más de %d bytes." % int(r.get("max_bytes", 0)))
	if _s(e.get("formato")) != _s(r.get("formato")):
		out.append("No es un escenario de Mis Años en La Moneda (campo «formato»).")
	if not _entero(e.get("version")) or int(e.get("version", 0)) != int(r.get("version", 0)):
		out.append("Versión de escenario desconocida (se espera la %d)." % int(r.get("version", 0)))
	for k in e.keys():
		if not (String(k) in RAIZ):
			out.append("Campo desconocido: «%s»." % String(k))
	if not (e.get("id") is String) or (politica and not _calza(_s(r.get("patron_id")), _s(e.get("id")))):
		out.append("El id debe ir en minúsculas, sin espacios ni tildes (3 a 31 caracteres).")
	for par in [["titulo", "max_titulo", true], ["autor", "max_autor", false], ["descripcion", "max_descripcion", false]]:
		var m := _texto_ok(e.get(par[0]), int(r.get(par[1], 0)), par[2], r, politica)
		if m != "":
			out.append("El %s %s." % [String(par[0]).replace("titulo", "título").replace("descripcion", "descripción"), m])
	if e.has("ficcion") and not (e["ficcion"] is bool):
		out.append("«ficcion» debe ser verdadero o falso.")
	if not out.is_empty():
		return out
	_errores_partidos(e.get("partidos", {}), EscenarioCamaras.datos_con(datos, e), r, out, politica)  # escaños contra el Congreso del escenario
	if out.is_empty():
		_errores_finales(e, datos, r, out, politica)
	var dcal := EscenarioCalendario.datos_con(datos, e)  # días y semanas contra el mandato del escenario (calendario.fin_mandato)
	EscenarioEventos.errores(e, dcal, r, out, politica)  # eventos propios del escenario y eventos del juego que quita (épocas)
	EscenarioCalendario.errores(e, datos, r, out, politica)  # calendario de la época
	EscenarioCartasPropias.errores(e, datos, r, out, politica)  # cartas propias y, con ellas, las del juego que quita o conserva y el piso del mazo
	EscenarioCamaras.errores(e, datos, out)  # Congreso de la época: tamaño de las cámaras o sin Congreso
	EscenarioEconomia.errores(e, datos, r, out, politica)  # economía de la época (indicadores iniciales, informe y contexto)
	EscenarioLegitimidad.errores(e, dcal, r, out, politica)  # legitimidad en vez de aprobación (régimen militar): presiones y epílogo
	EscenarioCascara.errores(e, datos, r, out, politica)  # cáscara de época: ministerios, territorio, sistemas ocultos y elenco
	EscenarioFinales.errores(e, dcal, r, out, politica)  # finales históricos evitables (golpe, guerra civil, renuncia, plebiscito)
	EscenarioRamas.errores(e, dcal, out)  # ramas de los eventos: opciones con «cadena» y sus eventos «cadena»
	EscenarioMedidor.errores(e, dcal, r, out, politica)  # medidor de la época (polarización, rotativa, guerra, plebiscito)
	return out


static func _originales(datos: Dictionary) -> Dictionary:
	var ids := {}
	for p in datos.get("coalicion", []):
		ids[String(p["id"])] = p
	return ids


static func _errores_campos(c: Variant, quien: String, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool, extra: Array = []) -> void:
	## Campos de un partido cambiado o agregado.
	if not (c is Dictionary):
		out.append("%s: debe ser un objeto." % quien)
		return
	var regiones := {}
	for reg in datos.get("regiones", []):
		regiones[String(reg["id"])] = true
	var hc: Dictionary = datos["leyes"]["hemiciclo"]
	for k in (c as Dictionary).keys():
		var campo := String(k)
		var v: Variant = c[k]
		if not (campo in CAMPOS) and not (campo in extra) and not (campo in LISTAS):
			out.append("%s: campo desconocido «%s»." % [quien, campo])
		elif campo in LISTAS:
			var validos := ids_lista(datos, campo)
			if not (v is Array) or (v as Array).any(func(x: Variant) -> bool: return not (x is String) or not validos.has(x) or (v as Array).count(x) > 1):
				out.append("%s: «%s» lleva ids del juego sin repetir." % [quien, campo])
		elif campo in TEXTOS:
			var m := _texto_ok(v, int(r.get("max_alias" if campo == "lider_nombre" else "max_nombre", 0)), true, r, politica)
			if m != "":
				out.append("%s: «%s» %s." % [quien, campo, m])
		elif campo == "sigla" and (not (v is String) or (politica and not _calza(_s(r.get("patron_sigla")), _s(v)))):
			out.append("%s: la sigla va en mayúsculas, de 2 a %d letras o números." % [quien, int(r.get("max_sigla", 0))])
		elif campo == "color" and (not (v is String) or (politica and not _calza(_s(r.get("patron_color")), _s(v)))):
			out.append("%s: el color va como #RRGGBB." % quien)
		elif campo == "region_fuerte" and not regiones.has(_s(v)):
			out.append("%s: región desconocida." % quien)
		elif campo == "ideologia":
			if not (v is Dictionary):
				out.append("%s: la ideología lleva «eco» e «inst»." % quien)
			else:
				for eje in (v as Dictionary).keys():
					var x: Variant = v[eje]
					if not (String(eje) in ["eco", "inst"]) or not ((x is int) or (x is float)) or not is_finite(float(x)) or absf(float(x)) > 1.0:
						out.append("%s: la ideología va entre -1 y 1 en «eco» e «inst»." % quien)
						break
		elif campo in ["escanos_senado", "escanos_camara"]:
			var tope := int(hc["total_senadores" if campo == "escanos_senado" else "total_diputados"])
			if not _entero(v) or int(v) < 0 or int(v) > tope:
				out.append("%s: «%s» va de 0 a %d." % [quien, campo, tope])


static func ids_lista(datos: Dictionary, campo: String) -> Dictionary:
	## Ids válidos para una de LISTAS: ministerios (cargos) de data/ministros.json, o categorías de las cartas y de los partidos del juego.
	var ids := {}
	if campo == "ministerios_pedidos":
		for m in datos.get("ministros", []):
			ids[String(m.get("ministerio", m["id"]))] = true
		return ids
	for c in datos.get("cartas", []):
		ids[String(c.get("categoria", ""))] = true
	for p in datos.get("coalicion", []):
		for k in ["categorias_pedidas", "categorias_rechazadas"]:
			for x in p.get(k, []):
				ids[String(x)] = true
	ids.erase("")
	return ids


static func _errores_partidos(ps: Variant, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void:
	if not (ps is Dictionary):
		out.append("«partidos» debe ser un objeto.")
		return
	var orig := _originales(datos)
	for k in (ps as Dictionary).keys():
		if not (String(k) in SECCIONES_PARTIDOS):
			out.append("«partidos»: sección desconocida «%s»." % String(k))
	var quitar: Variant = ps.get("quitar", [])
	var quitados := {}
	if not (quitar is Array):
		out.append("«partidos.quitar» debe ser una lista de ids.")
	else:
		for q in quitar:
			if not (q is String) or not orig.has(String(q)) or quitados.has(String(q)):
				out.append("No se puede quitar «%s»: no existe o está repetido." % str(q))
			else:
				quitados[String(q)] = true
	var cambiar: Variant = ps.get("cambiar", {})
	if not (cambiar is Dictionary):
		out.append("«partidos.cambiar» debe ser un objeto.")
	else:
		for id in (cambiar as Dictionary).keys():
			if not orig.has(String(id)) or quitados.has(String(id)):
				out.append("No se puede cambiar «%s»: no existe o se quitó." % String(id))
			else:
				_errores_campos(cambiar[id], "Partido «%s»" % String(id), datos, r, out, politica)
	var agregar: Variant = ps.get("agregar", [])
	if not (agregar is Array):
		out.append("«partidos.agregar» debe ser una lista.")
		return
	var nuevos := {}
	for a in agregar:
		if not (a is Dictionary):
			out.append("Cada partido agregado debe ser un objeto.")
			continue
		var id := _s(a.get("id"))
		if id == "" or (politica and not _calza(_s(r.get("patron_id")), id)) or orig.has(id) or nuevos.has(id) or id == SIN_MILITANCIA:
			out.append("Partido agregado con id no válido o repetido: «%s»." % id)
		if not orig.has(_s(a.get("basado_en"))):
			out.append("El partido «%s» debe basarse en un partido existente («basado_en»)." % id)
		if not (a.get("nombre") is String) or not (a.get("sigla") is String):
			out.append("El partido «%s» necesita nombre y sigla." % id)
		_errores_campos(a, "Partido «%s»" % id, datos, r, out, politica, CAMPOS_NUEVO)
		nuevos[id] = true


static func _errores_finales(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void:
	## Lo que solo se ve con el catálogo ya armado: cantidad de partidos, siglas y nombres únicos, sumas de escaños y ministros.
	var final := _catalogo(datos, e)
	if final.is_empty() or (politica and (final.size() < int(r.get("min_partidos", 0)) or final.size() > int(r.get("max_partidos", 0)))):
		out.append("El escenario debe tener entre %d y %d partidos (tiene %d)." % [int(r.get("min_partidos", 0)), int(r.get("max_partidos", 0)), final.size()])
	var siglas := {}
	var nombres := {}
	var sen := 0
	var cam := 0
	for p in final:
		var s := String(p.get("sigla", "")).to_upper()
		var n := String(p.get("nombre", "")).to_lower()
		if politica and siglas.has(s):
			out.append("La sigla «%s» está repetida." % s)
		if politica and nombres.has(n):
			out.append("El nombre «%s» está repetido." % String(p.get("nombre", "")))
		siglas[s] = true
		nombres[n] = true
		sen += int(p.get("escanos_senado", 0))
		cam += int(p.get("escanos_camara", 0))
	out.append_array(EscenarioCongreso.errores(e, final, datos, politica))
	var dt := EscenarioCamaras.datos_con(datos, e)  # sumas y bancada contra el Congreso del escenario (el de hoy sin `congreso`)
	var hc: Dictionary = dt["leyes"]["hemiciclo"]
	if sen > int(hc["total_senadores"]):
		out.append("Los partidos suman %d senadores y el Senado tiene %d." % [sen, int(hc["total_senadores"])])
	if cam > int(hc["total_diputados"]):
		out.append("Los partidos suman %d diputados y la Cámara tiene %d." % [cam, int(hc["total_diputados"])])
	InicioEscenario.errores(e, dt, final, out)  # inicio en el gobierno, bancada propia y gabinete sugerido (Fase 4)
	EscenarioModos.errores(e, final, r, out, politica)  # modos de época: jugar como, rival real e historia siguiente
	var mins: Variant = e.get("ministros", {})
	if not (mins is Dictionary):
		out.append("«ministros» debe ser un objeto.")
		return
	var ids_min := {}
	for m in datos.get("ministros", []):
		ids_min[String(m["id"])] = true
	var ids_final := {}
	for p in final:
		ids_final[String(p["id"])] = true
	for mid in (mins as Dictionary).keys():
		var c: Variant = mins[mid]
		if not ids_min.has(String(mid)) or not (c is Dictionary):
			out.append("Ministro desconocido: «%s»." % String(mid))
			continue
		for k in (c as Dictionary).keys():
			if not (String(k) in CAMPOS_MINISTRO):
				out.append("Ministro «%s»: campo desconocido «%s»." % [String(mid), String(k)])
		if c.has("alias"):
			var msg := _texto_ok(c["alias"], int(r.get("max_alias", 0)), true, r, politica)
			if msg != "":
				out.append("Ministro «%s»: el alias %s." % [String(mid), msg])
		if c.has("partido") and not ids_final.has(_s(c["partido"])) and _s(c["partido"]) != SIN_MILITANCIA:
			out.append("Ministro «%s»: el partido «%s» no está en el escenario." % [String(mid), str(c["partido"])])


static func _poner(p: Dictionary, c: Dictionary, temas: Dictionary) -> void:
	## Copia en el partido `p` los campos permitidos de `c` (ya validados). `temas`: los de las cartas de gobierno (EscenarioCartas.temas).
	for k in c.keys():
		var campo := String(k)
		if campo == "ideologia":
			var ide: Dictionary = (p.get("ideologia", {}) as Dictionary).duplicate()
			for eje in (c[k] as Dictionary).keys():
				ide[String(eje)] = float(c[k][eje])
			p["ideologia"] = ide
		elif campo == "lider_nombre":
			var lider: Dictionary = (p.get("lider", {}) as Dictionary).duplicate(true)
			lider["nombre"] = String(c[k])
			p["lider"] = lider
		elif campo in ["escanos_senado", "escanos_camara"]:
			p[campo] = int(c[k])
		elif campo in LISTAS:
			p[campo] = (c[k] as Array).map(func(x: Variant) -> String: return String(x))
			if campo == "categorias_pedidas" and not (c[k] as Array).is_empty() and p.get("peticion") is Dictionary:
				var con_cartas: Array = (c[k] as Array).filter(func(x: Variant) -> bool: return temas.has(String(x)))  # temas con cartas de gobierno
				p["peticion"] = (p["peticion"] as Dictionary).merged({"categoria_carta": String((con_cartas if not con_cartas.is_empty() else c[k]).front())}, true)
		elif campo in CAMPOS:
			p[campo] = String(c[k])


static func catalogo_partidos(datos: Dictionary, e: Dictionary) -> Array:
	## Partidos de la partida con el escenario `e` aplicado (copia; `datos` no cambia). Supone el escenario ya validado. Lo usa el editor
	## (game/pantallas/pantalla_editor_escenario.gd) para mostrar cómo queda el Congreso.
	return _catalogo(datos, e)


static func _catalogo(datos: Dictionary, e: Dictionary) -> Array:
	## Catálogo de coalición con el escenario aplicado (copia profunda; `datos` no cambia). Supone el escenario ya validado.
	var ps: Dictionary = e.get("partidos", {})
	var quitar: Array = ps.get("quitar", [])
	var cambiar: Dictionary = ps.get("cambiar", {})
	var orig := _originales(datos)
	var temas := EscenarioCartas.temas(datos, e)
	var final: Array = []
	for p in datos.get("coalicion", []):
		var id := String(p["id"])
		if id in quitar:
			continue
		var q: Dictionary = (p as Dictionary).duplicate(true)
		if cambiar.has(id):
			_poner(q, cambiar[id], temas)
		final.append(q)
	for a in ps.get("agregar", []):
		var base: Dictionary = orig[String(a["basado_en"])]
		var q: Dictionary = base.duplicate(true)
		q["escanos_senado"] = 0  # un partido nuevo parte sin escaños salvo que el escenario se los dé
		q["escanos_camara"] = 0
		var id := String(a["id"])
		q["id"] = id
		q["basado_en"] = String(a["basado_en"])
		var lider: Dictionary = (q.get("lider", {}) as Dictionary).duplicate(true)
		lider["id"] = "jb_" + id
		q["lider"] = lider
		var c: Dictionary = (a as Dictionary).duplicate()
		c.erase("id")
		c.erase("basado_en")
		_poner(q, c, temas)
		final.append(q)
	EscenarioBloques.marcar(final, e)  # bloques que votan unidos (sim/escenario_bloques.gd)
	if EscenarioCongreso.hay(e):  # Congreso «elegido»: los escaños salen de la fuerza por región (sim/escenario_congreso.gd)
		EscenarioCongreso.aplicar(datos, final, e[EscenarioCongreso.CAMPO], e)
	return final


static func aplicar(datos: Dictionary, esc: Variant) -> Dictionary:
	## Datos con el escenario aplicado: copia de primer nivel de `datos` con coalición, ministros, voces regionales, eventos y cartas copiados y cambiados.
	## Sin escenario, o con uno que no pasa la seguridad de `errores`, devuelve `datos` tal cual (la partida no cambia y no se cae).
	if not hay(esc):
		return datos
	if not errores(esc, datos, false).is_empty():
		push_warning("Escenario con errores: se juega con los datos del juego")
		return datos
	var e: Dictionary = esc
	var d := datos.duplicate()
	d["coalicion"] = _catalogo(datos, e)
	if EscenarioEventos.hay(e):
		d["eventos"] = EscenarioEventos.catalogo(datos, e)  # eventos del escenario al final; sin ellos, el mismo catálogo (índice compartido)
	if EscenarioCartas.hay(e):
		var cc := EscenarioCartas.armar(datos, e)  # copia de la lista de cartas sin las quitadas y con las propias, con sus propios índices
		d["cartas"] = cc[0]
		d["indices_cartas"] = cc[1]
	if EscenarioCalendario.hay(e):
		d["leyes"] = EscenarioCalendario.leyes(datos["leyes"], e)  # fechas de la época sobre una copia de las leyes
	if EscenarioEconomia.hay(e):
		d["leyes"] = EscenarioEconomia.leyes(d["leyes"], e)  # economía de la época sobre una copia de las leyes
	d["leyes"] = EscenarioModos.leyes(d["leyes"], e, d["coalicion"])  # el rival real del escenario como rival de la campaña (sin rival, las mismas leyes)
	d["leyes"] = EscenarioCamaras.leyes(d["leyes"], e)  # Congreso de la época (tamaño o sin Congreso) sobre una copia de las leyes
	var quitados := {}
	for q in (e.get("partidos", {}) as Dictionary).get("quitar", []):
		quitados[String(q)] = true
	var mins: Dictionary = e.get("ministros", {})
	if not quitados.is_empty() or not mins.is_empty():
		var lista: Array = (datos.get("ministros", []) as Array).duplicate(true)
		for m in lista:
			if quitados.has(String(m.get("partido", ""))):
				m["partido"] = SIN_MILITANCIA  # su partido no existe en el escenario: pasa a independiente
			var c: Dictionary = mins.get(String(m["id"]), {})
			for k in c.keys():
				m[String(k)] = String(c[k])
		d["ministros"] = lista
	if not quitados.is_empty() and datos.get("regiones_voz") is Dictionary:
		var voz: Dictionary = (datos["regiones_voz"] as Dictionary).duplicate(true)
		for grupo in ["gobernadores", "alcaldes"]:
			for autoridad in voz.get(grupo, []):
				if autoridad is Dictionary and quitados.has(String(autoridad.get("partido", ""))):
					autoridad.erase("partido")  # como los alcaldes sin partido de los datos
		d["regiones_voz"] = voz
	EscenarioCascara.aplicar(d, datos, e)  # cáscara de época sobre la copia: ministros, gabinete, regiones fuera y elenco
	return d
