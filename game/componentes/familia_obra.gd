class_name FamiliaObra
extends RefCounted
## Familia de cada obra para su inauguración (dueño, 23-dic-2026: «cuando un proyecto se inagura debemos ir a romper el liston o ver
## en una cinematica el proyecto a detalle, sobretodo el trasnporte publico»). Clasifica la obra (Metro, tren, hospital, escuela,
## tarjeta de pago…) para que la ceremonia muestre su maqueta, el botón que corresponde («Cortar la cinta», «Tocar la campana») y su
## texto, y para elegir si lleva cinemática. Textos y reglas en data/inauguraciones.json (fuera de Datos.cargar_todo y de la huella,
## como empresas_perfil.json; inglés en data/i18n/en/inauguraciones.json). Solo presentación: nunca cambia el motor.
## Orden: obras del Comité por propuesta y variante (la «M» usa la de su base) → primera familia cuyo «si» calza con el nombre sin su
## «no» → sector de la carta → «generica». Los proyectos SECTRA solo caen en familias con «para_sectra» (si no, «ruta»).

const RUTA := "res://data/inauguraciones.json"
const MAX_LINEA := 30  # letras del nombre de la obra cuando hace de {linea}
const VENTANA_APURADA := 26  # semanas en que «apurar las obras» todavía se nota en la inauguración
const ANIO_HISTORICO := 2010  # antes de este año la partida está en una época histórica: sin Metro moderno ni buses eléctricos
## En épocas históricas solo estas familias conservan su maqueta propia; el resto va con la genérica (docs §6).
const DE_EPOCA: Array[String] = ["tren", "puente", "puerto", "escuela", "hospital"]
const QUITAR_LINEA: Array[String] = ["nueva", "nuevo", "construccion", "concesion"]

static var _datos: Dictionary = {}
static var _por_id: Dictionary = {}  # id de familia -> familia
static var _cache: Dictionary = {}  # «id de obra|nombre|primer tramo» -> id de familia


static func datos() -> Dictionary:
	if _datos.is_empty():
		var d: Variant = Datos.leer_json(RUTA) if FileAccess.file_exists(RUTA) else null
		_datos = d if d is Dictionary else {"familias": [], "remates": {}, "por_propuesta": {}, "orden_remates": []}
		_por_id = {}
		for f in _datos.get("familias", []):
			_por_id[String(f["id"])] = f
	return _datos


static func familia(fid: String) -> Dictionary:
	datos()
	return _por_id.get(fid, _por_id.get("generica", {}))


static func ids() -> Array[String]:
	var res: Array[String] = []
	for f in datos().get("familias", []):
		res.append(String(f["id"]))
	return res


static func normalizar(t: String) -> String:
	## Minúsculas y sin tildes (ñ queda como n): así se escriben los «si» y «no» del archivo.
	var s := t.to_lower()
	for par in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"], ["ñ", "n"], ["à", "a"], ["è", "e"]]:
		s = s.replace(par[0], par[1])
	return s


static func _alfanum(c: String) -> bool:
	return c != "" and (c.to_lower() != c.to_upper() or c.is_valid_int())


static func calza(nombre_norm: String, patron: String) -> bool:
	## El patrón empieza una palabra del nombre; con «$» al final, además la termina.
	var entera := patron.ends_with("$")
	var p := patron.trim_suffix("$")
	if p == "":
		return false
	var i := nombre_norm.find(p)
	while i >= 0:
		var antes := nombre_norm.substr(i - 1, 1) if i > 0 else ""
		var despues := nombre_norm.substr(i + p.length(), 1)
		if not _alfanum(antes) and (not entera or not _alfanum(despues)):
			return true
		i = nombre_norm.find(p, i + 1)
	return false


static func por_nombre(nombre: String, sectores: Array = [], sectra := false) -> String:
	## Familia de una obra por su nombre y los sectores de su carta (sin caché).
	var n := normalizar(nombre)
	var fams: Array = datos().get("familias", [])
	for f in fams:
		if sectra and not bool(f.get("para_sectra", false)):
			continue
		var si := false
		for p in f.get("si", []):
			if calza(n, String(p)):
				si = true
				break
		if not si:
			continue
		var no := false
		for p in f.get("no", []):
			if calza(n, String(p)):
				no = true
				break
		if not no:
			return String(f["id"])
	for f in fams:
		if sectra and not bool(f.get("para_sectra", false)):
			continue
		for s in sectores:
			if (f.get("sectores", []) as Array).has(String(s)):
				return String(f["id"])
	return "ruta" if sectra else "generica"


static func sectores_carta(carta: Dictionary) -> Array:
	## Sector del proyecto real (meta.sector) y la categoría de la carta, en ese orden.
	var res: Array = []
	var meta: Variant = carta.get("meta")
	if meta is Dictionary and String((meta as Dictionary).get("sector", "")) != "":
		res.append(String(meta["sector"]))
	if String(carta.get("categoria", "")) != "":
		res.append(String(carta["categoria"]))
	return res


static func de_propuesta(prop: String, variante: String) -> String:
	## Familia de una obra del Comité por su propuesta y variante ("" si la propuesta no está en la tabla).
	var tabla: Dictionary = datos().get("por_propuesta", {})
	if not tabla.has(prop):
		return ""
	var por_var: Dictionary = tabla[prop]
	return String(por_var.get(variante, por_var.get("A", "")))


static func _base_m(motor: MotorTurno, prop: String) -> String:
	## Variante base de un trazado propio («M»): la que el jugador modificó, según su decisión guardada.
	if motor == null:
		return "A"
	for i in range(motor.estado.entradas.size() - 1, -1, -1):
		var en: Dictionary = motor.estado.entradas[i]
		if String(en.get("tipo", "")) == "aprobar_propuesta" and String(en.get("prop", "")) == prop:
			var c: Variant = en.get("custom", {})
			if c is Dictionary and String((c as Dictionary).get("base", "")) != "":
				return String(c["base"])
	return "A"


static func de(obra: Dictionary, motor: MotorTurno = null) -> String:
	## Familia de la obra (con caché por obra).
	var tramo := bool(obra.get("primer_tramo", false))
	var clave := "%s|%s|%s" % [String(obra.get("id", "")), String(obra.get("nombre", "")), tramo]
	if _cache.has(clave):
		return _cache[clave]
	var fid := ""
	var prop := String(obra.get("propuesta", ""))
	if prop != "":
		var v := String(obra.get("variante", "A"))
		fid = de_propuesta(prop, _base_m(motor, prop) if v == "M" else v)
	if fid == "":
		var sectores: Array = []
		var cid := String(obra.get("carta_id", ""))
		if cid != "" and motor != null:
			sectores = sectores_carta(motor._cartas_por_id.get(cid, {}))
		fid = por_nombre(String(obra.get("nombre", "")), sectores, String(obra.get("sectra", "")) != "")
	if tramo and fid == "tren_rapido":
		fid = "tren"  # el primer tramo del tren rápido no llega al mar: esa ceremonia queda para cuando se completa
	_cache[clave] = fid
	return fid


static func historico(motor: MotorTurno) -> bool:
	## Partida en una época anterior a la nuestra (escenario de época o fecha del calendario antigua).
	if motor == null:
		return false
	var esc: Variant = motor.estado.partido.get("escenario")
	if esc is Dictionary and (esc as Dictionary).has("calendario"):
		return true
	var iso := Hitos.inicio_semana(motor)
	return iso.length() >= 4 and iso.left(4).is_valid_int() and int(iso.left(4)) < ANIO_HISTORICO


static func para_mostrar(obra: Dictionary, motor: MotorTurno) -> String:
	## La familia que se muestra: en épocas históricas, la genérica salvo las familias que ya existían.
	var fid := de(obra, motor)
	if historico(motor) and fid == "tren_rapido":
		return "tren"  # el tren sí existía: no cae en la obra genérica
	if historico(motor) and not DE_EPOCA.has(fid):
		return "generica"
	return fid


static func cinematica(fid: String) -> bool:
	return bool(familia(fid).get("cinematica", false))


static func boton(fid: String) -> String:
	return Idioma.t(String(familia(fid).get("boton", "Cortar la cinta")))


static func nombre(fid: String) -> String:
	return Idioma.t(String(familia(fid).get("nombre", "")))


static func sobria(motor: MotorTurno, fid: String) -> bool:
	## Sin confeti, fanfarria ni chistes: gobierno en crisis, escenarios medidos por legitimidad (dictadura) o familia sobria.
	if bool(familia(fid).get("sobria", false)):
		return true
	if motor == null:
		return false
	return motor.estado.etapa == "crisis" or motor.estado.semanas_en_crisis > 0 or FinLegitimidad.aplica(motor)


static func llenar(plantilla: String, valores: Dictionary) -> String:
	## Reemplaza {marca} por su valor en una sola pasada: un nombre escrito por el jugador con llaves o «%» queda tal cual (nunca se usa
	## como formato) y una marca desconocida se deja escrita.
	var res := ""
	var i := 0
	while i < plantilla.length():
		var c := plantilla[i]
		if c == "{":
			var j := plantilla.find("}", i + 1)
			if j > i:
				var k := plantilla.substr(i + 1, j - i - 1)
				if valores.has(k):
					res += String(valores[k])
					i = j + 1
					continue
		res += c
		i += 1
	return res


static func nombre_linea(o: Dictionary) -> String:
	## Nombre corto de la obra para {linea}: sin paréntesis ni «Nueva», «Construcción» o «Concesión», hasta MAX_LINEA letras.
	if String(o.get("linea_real", "")) != "":  # Metro real: «Línea 7» traducido (el nombre largo va en español en los datos)
		return Idioma.t("Línea %s") % String(o["linea_real"]).trim_prefix("L")
	var t := String(o.get("nombre", ""))
	var limpio := ""
	var hondo := 0
	for i in range(t.length()):
		var c := t[i]
		if c == "(":
			hondo += 1
		elif c == ")":
			hondo = maxi(0, hondo - 1)
		elif hondo == 0:
			limpio += c
	var palabras: Array[String] = []
	for p in limpio.split(" ", false):
		if not QUITAR_LINEA.has(normalizar(p)):
			palabras.append(p)
	var res := " ".join(palabras).strip_edges().trim_suffix(":").trim_suffix(",").strip_edges()
	if res.length() > MAX_LINEA:
		res = res.left(MAX_LINEA - 1).strip_edges() + "…"
	return res if res != "" else t.left(MAX_LINEA)


static func linea_de(obra: Dictionary, motor: MotorTurno) -> Dictionary:
	## La línea del jugador que construyó esta obra del Comité ({} si no es una).
	if motor == null or String(obra.get("linea", "")) == "":
		return {}
	for ln in motor.estado.lineas_jugador:
		if String(ln.get("id", "")) == String(obra["linea"]):
			return ln
	return {}


static func valores(obra: Dictionary, motor: MotorTurno) -> Dictionary:
	## Valores de los marcadores: {linea, primera, ultima, estaciones_n, region, semanas, retrasos} y «con_estaciones».
	var ln := linea_de(obra, motor)
	var linea := nombre_linea(obra)
	var est: Array = []
	if not ln.is_empty():
		linea = String(ln["nombre"]) if bool(ln.get("nombre_propio", false)) else Idioma.t("Línea %s") % String(ln["id"])
		est = obra.get("estaciones", ln.get("nombres_estaciones", []))  # de una ampliación, las que suma
	var ret := int(obra.get("retrasos", 0))
	var semanas := ObrasVista.semanas_de_obra(motor, obra) if motor != null else ceili(float(obra.get("dias_totales", 0)) / 7.0) + ret
	var reg := String(obra.get("region", ""))
	return {"linea": linea, "primera": String(est[0]) if est.size() > 0 else "", "ultima": String(est[est.size() - 1]) if est.size() > 0 else "",
		"estaciones_n": str(est.size()), "region": NombreRegion.de_id(motor.regiones.catalogo, reg, true) if motor != null else reg,
		"semanas": Tema.cuantos(semanas, "semana", "semanas"), "retrasos": Tema.cuantos(ret, "semana", "semanas"),
		"con_estaciones": est.size() >= 2, "estaciones": est.duplicate(), "n_retrasos": ret}


static func texto_toma(toma: Dictionary, vals: Dictionary) -> String:
	## Texto de una toma de la cinemática, traducido y con sus marcadores; sin estaciones usa «sin_estaciones» cuando lo trae.
	var t := String(toma.get("texto", ""))
	if not bool(vals.get("con_estaciones", false)) and toma.has("sin_estaciones"):
		t = String(toma["sin_estaciones"])
	return llenar(Idioma.t(t), vals)


static func corto(fid: String, vals: Dictionary) -> String:
	## El texto corto de la ceremonia, traducido y con sus marcadores.
	return llenar(Idioma.t(String(familia(fid).get("corto", ""))), vals)


static func remate(obra: Dictionary, motor: MotorTurno, es_sobria: bool) -> String:
	## Un solo remate, el primero que corresponde en este orden: sobria, primer_tramo, apurada, promesa, retraso, a_tiempo.
	var r: Dictionary = datos().get("remates", {})
	var vals := valores(obra, motor)
	var cual := ""
	if es_sobria:
		cual = "sobria"
	elif bool(obra.get("primer_tramo", false)):  # primer tramo de una obra larga del Comité (leyes.json › obras › tramos; ObrasVista.inauguradas)
		cual = "primer_tramo"
	elif _apurada(motor):
		cual = "apurada"
	elif _promesa(obra, motor):
		cual = "promesa"
	elif int(vals["n_retrasos"]) >= 4:
		cual = "retraso"
	elif int(vals["n_retrasos"]) == 0:
		cual = "a_tiempo"
	return llenar(Idioma.t(String(r.get(cual, ""))), vals) if cual != "" else ""


static func _apurada(motor: MotorTurno) -> bool:
	if motor == null:
		return false
	var e := motor.estado
	for i in range(e.registro_acciones.size() - 1, -1, -1):
		var a: Dictionary = e.registro_acciones[i]
		if int(a.get("turno", 0)) < e.turno_actual - VENTANA_APURADA:
			break
		if String(a.get("tipo", "")) == "carta" and String((a.get("detalle", {}) as Dictionary).get("id", "")) == "dil_obras_apuradas":
			return true
	return false


static func _promesa(obra: Dictionary, motor: MotorTurno) -> bool:
	var cid := String(obra.get("carta_id", ""))
	if motor == null or cid == "":
		return false
	for pr in motor.estado.promesas_campana:
		if String(pr.get("carta_id", "")) == cid:
			return true
	return false


static func completa(obra: Dictionary, motor: MotorTurno) -> bool:
	## Cinemática completa la primera vez que la familia se inaugura en la partida y siempre en las obras del Comité; corta en las demás.
	if String(obra.get("propuesta", "")) != "" or motor == null:
		return true
	var fid := para_mostrar(obra, motor)
	for o in motor.estado.obras_terminadas:
		if String(o.get("id", "")) == String(obra.get("id", "")):
			return true
		if para_mostrar(o, motor) == fid:
			return false
	return true


static func elegir_cinematica(lista: Array, motor: MotorTurno) -> int:
	## Índice de la única obra de la semana que lleva cinemática: la de más días totales entre las de familia con cinemática (-1 si ninguna).
	var mejor := -1
	var dias := -1
	for i in range(lista.size()):
		var o: Dictionary = lista[i]
		if cinematica(para_mostrar(o, motor)) and int(o.get("dias_totales", 0)) > dias:
			dias = int(o.get("dias_totales", 0))
			mejor = i
	return mejor
