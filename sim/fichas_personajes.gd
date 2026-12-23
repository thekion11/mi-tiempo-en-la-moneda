class_name FichasPersonajes
extends RefCounted
## Ficha base de cada personaje que trata con el jugador (dueño, 14-dic-2026: «los personajes, sobre todo los ministros, deben tener
## sentido y profundidad»). Escala 0 a 100: lealtad, ambición y competencia; ideología 0 (izquierda) a 100 (derecha) en el eje económico;
## un rasgo propio (leal, ambicioso, técnico, polémico, conciliador, filtrador). Los ministros la sacan de data/ministros.json (estilo,
## bono de ejecución, ahorro, riesgo de escándalo y perfil), los asesores de data/asesores.json y el elenco ampliado de
## data/elenco_ampliado.json si existe (lo escribe otro equipo: si falta, no hay elenco ampliado), y gobernadores y alcaldes de
## data/regiones_voz.json (su ánimo y relación los lleva VozRegional). Pesos en leyes.json › personajes_profundidad › ficha.
## Todo es determinista y de solo lectura: la ficha que cambia con la partida vive en ProfundidadPersonajes.

const RUTA_AMPLIADO := "res://data/elenco_ampliado.json"
const RUTA_LINEAS := "res://data/lineas_personajes.json"
const RUTA_ENTORNO := "res://data/figuras_entorno.json"

static var _ampliado: Array = []
static var _ampliado_leido := false
static var _ampliado_id: Dictionary = {}  # id -> primer personaje de ampliado() con ese id
static var _ampliado_id_de: Array = []  # lista (y su tamaño) con que se armó _ampliado_id
static var _ampliado_id_n := -1
static var _otros: Dictionary = {}  # id -> [personaje, cfg, ficha]: ficha de _otro, compartida entre motores mientras sean los mismos datos
static var _entorno: Dictionary = {}  # id -> figura de data/figuras_entorno.json
static var _entorno_leido := false
static var _lineas: Dictionary = {}
static var _lineas_es: Dictionary = {}  # el original en español (IdiomaDatos cambia _lineas por su copia traducida)
static var _cache_de: Variant = null  # catálogo de ministros con que se armó _cache (los datos no cambian en la partida)
static var _cache: Dictionary = {}
static var _cache_n := -1  # tamaño del catálogo con que se armó _cache


static func ampliado() -> Array:
	## Personajes de data/elenco_ampliado.json › personajes ([] si el archivo no existe o no trae la lista).
	if not _ampliado_leido:
		_ampliado_leido = true
		if FileAccess.file_exists(RUTA_AMPLIADO):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA_AMPLIADO))
			if d is Dictionary and d.get("personajes") is Array:
				for p in d["personajes"]:
					if p is Dictionary and String(p.get("id", "")) != "":
						_ampliado.append(p)
	return _ampliado


static func entorno() -> Dictionary:
	## Figuras de data/figuras_entorno.json por id: quien preside cada partido de la coalición («coalicion:<partido>»), la directiva de tu
	## partido («partido:<figura>»), las figuras de tu entorno («entorno:<vínculo>»), el rival de la campaña («campana:rival») y el equipo
	## por omisión de La Moneda («elenco:<rol>»). Tienen ficha, cara y líneas, pero no entran a los pases semanales (no están en ampliado()).
	if not _entorno_leido:
		_entorno_leido = true
		if FileAccess.file_exists(RUTA_ENTORNO):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA_ENTORNO))
			if d is Dictionary and d.get("personajes") is Array:
				for p in d["personajes"]:
					if p is Dictionary and String(p.get("id", "")) != "":
						_entorno[String(p["id"])] = p
	return _entorno


static func figura(m: MotorTurno, id: String) -> Dictionary:
	## Figura de entorno() con sus textos (rol, rasgo, bio, líneas) llenados con los partidos de la partida de `m` (NombresPartido);
	## {} si no existe. Para mostrar en español; la interfaz que traduce usa entorno() y llena después de traducir.
	return NombresPartido.figura(entorno().get(id, {}), m.coalicion.partidos)


static func lineas() -> Dictionary:
	## Bancos de líneas de diálogo (data/lineas_personajes.json); {} si falta. Solo presentación: no entra en la huella.
	if _lineas.is_empty() and FileAccess.file_exists(RUTA_LINEAS):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA_LINEAS))
		if d is Dictionary:
			_lineas = d
	return _lineas


static func lineas_es() -> Dictionary:
	## Los mismos bancos de líneas en español, sin la copia traducida: para los textos que entran al estado (la «ref» de un hecho en
	## el registro y la prensa), que no pueden cambiar con el idioma (tests/test_i18n.gd). La interfaz los traduce al mostrarlos.
	if _lineas_es.is_empty() and FileAccess.file_exists(RUTA_LINEAS):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA_LINEAS))
		if d is Dictionary:
			_lineas_es = d
	return _lineas_es


static func eje(valor: Variant) -> Dictionary:
	## Ideología como {eco, inst} en −1..1: acepta un diccionario {eco, inst}, un número 0..100 (eje económico) o uno en −1..1.
	if valor is Dictionary:
		return {"eco": clampf(float(valor.get("eco", 0.0)), -1.0, 1.0), "inst": clampf(float(valor.get("inst", 0.0)), -1.0, 1.0)}
	if valor is float or valor is int:
		var x := float(valor)
		return {"eco": clampf(x / 100.0 * 2.0 - 1.0 if absf(x) > 1.0 else x, -1.0, 1.0), "inst": 0.0}
	return {"eco": 0.0, "inst": 0.0}


static func a_cien(eco: float) -> float:
	## Eje económico −1..1 en la escala 0 (izquierda) a 100 (derecha) de la ficha.
	return clampf((eco + 1.0) / 2.0 * 100.0, 0.0, 100.0)


static func _de_ampliado(id: String) -> Dictionary:
	var a := ampliado()
	if not is_same(a, _ampliado_id_de) or a.size() != _ampliado_id_n:  # índice por id (el primero con ese id, como el recorrido en orden que reemplaza), rehecho si cambia la lista
		_ampliado_id = {}
		_ampliado_id_de = a
		_ampliado_id_n = a.size()
		for p in a:
			if not _ampliado_id.has(String(p["id"])):
				_ampliado_id[String(p["id"])] = p
	return _ampliado_id.get(id, {})


static func base(m: MotorTurno, id: String) -> Dictionary:
	## Ficha base de un personaje: {id, tipo (ministro|asesor|otro), nombre, cargo, grupo, categoria, rasgo, lealtad, ambicion, competencia,
	## ideologia, perfil, voz}. `voz` es el perfil de habla de los datos (registro, humor, origen, profesion, muletillas, trato; {} si no
	## trae). La lealtad base aún no incluye la afinidad con tu ideología (eso lo suma ProfundidadPersonajes). {} si no existe.
	if not is_same(_cache_de, m.catalogo_ministros) or _cache_n != m.catalogo_ministros.size():  # una figura del elenco nombrada ministra
		_cache_de = m.catalogo_ministros  # entra al catálogo: su ficha pasa a ser la de ministro (igual al reproducir y al restaurar)
		_cache_n = m.catalogo_ministros.size()
		_cache = {}
	var c: Variant = _cache.get(id)
	if c != null:
		return c
	var cfg: Dictionary = m.catalogo_leyes.get("personajes_profundidad", {}).get("ficha", {})
	var res := {}
	if cfg.is_empty():
		return res
	if m.catalogo_ministros.has(id):
		res = _ministro(m.catalogo_ministros[id], cfg)
	elif m.equipo.asesores.has(id):
		res = _asesor(m.equipo.asesores[id], cfg)
	else:
		var p := _de_ampliado(id)
		if p.is_empty():
			p = entorno().get(id, {})
		if not p.is_empty():
			var o: Variant = _otros.get(id)  # la ficha de _otro solo depende del personaje y de cfg: la reutiliza cada motor nuevo
			if o != null and is_same(o[0], p) and is_same(o[1], cfg):
				if (o[2] as Dictionary).has("partido"):
					return NombresPartido.figura(o[2], m.coalicion.partidos)
				_cache[id] = o[2]
				return o[2]
			res = _otro(p, cfg)
			res["id"] = id
			_otros[id] = [p, cfg, res]
			if res.has("partido"):  # quien preside un partido: {sigla} y {partido} con el catálogo de ESTA partida (no va a _cache)
				return NombresPartido.figura(res, m.coalicion.partidos)
			_cache[id] = res
			return res
		else:
			res = _autoridad(m, m.mod.voz.autoridad(id), cfg)
	if not res.is_empty():
		res["id"] = id
		_cache[id] = res
	return res


static func _ministro(mi: Dictionary, cfg: Dictionary) -> Dictionary:
	var est := String(mi.get("estilo", ""))
	var riesgo := float(mi.get("riesgo_escandalo", 0.0))
	var comp := float(cfg["competencia_base"]) + float(cfg["competencia_por_bono"]) * float(mi.get("bono_ejecucion", 0.0)) \
			+ float(cfg["competencia_por_ahorro"]) * float(mi.get("reduccion_costo_pa", 0.0)) + float(cfg["competencia_por_riesgo"]) * riesgo
	var amb := float(cfg["ambicion_base"]) + float(cfg["ambicion_por_riesgo"]) * riesgo + float(cfg["ambicion_por_estilo"].get(est, 0.0))
	var rasgo := String(cfg["rasgo_por_estilo"].get(est, "conciliador"))
	if riesgo >= float(cfg["riesgo_filtrador"]):
		rasgo = "filtrador"
	elif riesgo <= float(cfg["riesgo_leal"]) and est != "politico":
		rasgo = "leal"
	var pf := eje(mi.get("perfil", {}))
	return {"tipo": "ministro", "nombre": String(mi.get("alias", "")), "cargo": String(mi.get("cartera", "")), "grupo": "gabinete",
		"categoria": String(mi.get("categoria_afin", "")), "rasgo": rasgo, "lealtad": clampf(float(cfg["lealtad_base"]) + float(cfg["lealtad_por_estilo"].get(est, 0.0)), 0.0, 100.0),
		"ambicion": clampf(amb, 0.0, 100.0), "competencia": clampf(comp, 0.0, 100.0), "ideologia": a_cien(float(pf["eco"])), "perfil": pf,
		"partido": String(mi.get("partido", "")), "voz": mi.get("voz", {})}


static func _asesor(a: Dictionary, cfg: Dictionary) -> Dictionary:
	var c: Dictionary = cfg["asesor"]
	var rasgos: Array = c["rasgos"]
	var pf := eje(a.get("ideologia", {}))
	var cat := String(a.get("efecto_positivo", {}).get("categoria", ""))
	return {"tipo": "asesor", "nombre": String(a.get("nombre", "")), "cargo": "Asesoría presidencial", "grupo": "asesores", "categoria": cat,
		"rasgo": String(rasgos[Huella.fnv32(String(a.get("id", ""))) % rasgos.size()]), "lealtad": float(c["lealtad"]), "ambicion": float(c["ambicion"]),
		"competencia": float(c["competencia"]), "ideologia": a_cien(float(pf["eco"])), "perfil": pf, "voz": a.get("voz", {})}


static func _otro(p: Dictionary, cfg: Dictionary) -> Dictionary:
	var c: Dictionary = cfg["otro"]
	var pf := eje(p.get("ideologia", 0.0))
	var leal := clampf(float(p.get("lealtad", c["lealtad"])), 0.0, 100.0)
	var amb := clampf(float(p.get("ambicion", c["ambicion"])), 0.0, 100.0)
	var comp := clampf(float(p.get("competencia", c["competencia"])), 0.0, 100.0)
	var texto := String(p.get("rasgo", ""))
	var res := {"tipo": "otro", "nombre": String(p.get("nombre", p["id"])), "cargo": String(p.get("rol", "")), "grupo": String(p.get("grupo", "")),
		"categoria": "", "rasgo": rasgo_de(texto, leal, amb, comp, cfg), "rasgo_texto": texto, "lealtad": leal, "ambicion": amb, "competencia": comp,
		"ideologia": a_cien(float(pf["eco"])), "perfil": pf, "agenda": p.get("agenda", []), "lineas": p.get("lineas", {}), "voz": p.get("voz", {})}
	if String(p.get("partido", "")) != "":  # figuras_entorno «coalicion:<id>»: sus textos traen {sigla} y {partido} (NombresPartido)
		res["partido"] = String(p["partido"])
		res["bio"] = String(p.get("bio", ""))
	return res


static func _autoridad(m: MotorTurno, f: Dictionary, cfg: Dictionary) -> Dictionary:
	## Gobernadores y alcaldes de data/regiones_voz.json (sin elenco): su ficha de datos y la ideología de su partido.
	if f.is_empty() or not f.has("lealtad"):
		return {}
	var pa: Dictionary = m.coalicion.partidos.get(String(f.get("partido", "")), {})
	var pf := eje(pa.get("ideologia", 0.0))
	var es_gob := String(f["id"]).begins_with("gob_")
	return {"tipo": "otro", "nombre": String(f["nombre"]), "cargo": "Gobernación regional" if es_gob else "Alcaldía de " + String(f.get("comuna", "")),
		"grupo": "gobernadores" if es_gob else "alcaldes", "categoria": "", "rasgo": rasgo_de(String(f.get("rasgo", "")), float(f["lealtad"]), float(f["ambicion"]), float(f["competencia"]), cfg),
		"rasgo_texto": "", "lealtad": float(f["lealtad"]), "ambicion": float(f["ambicion"]), "competencia": float(f["competencia"]), "ideologia": a_cien(float(pf["eco"])),
		"perfil": pf, "agenda": [], "lineas": {}}


static func rasgo_de(texto: String, leal: float, amb: float, comp: float, cfg: Dictionary) -> String:
	## Rasgo de juego de un personaje del elenco ampliado: el id si ya es uno («leal»…); si no, por palabras de su descripción
	## (ficha › rasgo_claves, en ese orden) y, sin coincidencias, por sus valores (muy leal, muy ambicioso, muy competente; si no, conciliador).
	if (cfg["rasgos"] as Array).has(texto):
		return texto
	var t := texto.to_lower()
	var claves: Dictionary = cfg["rasgo_claves"]
	for r in claves:
		for pal in claves[r]:
			if t.contains(String(pal)):
				return String(r)
	var v: Dictionary = cfg["rasgo_por_valores"]
	if leal >= float(v["leal_min"]):
		return "leal"
	if amb >= float(v["ambicioso_min"]):
		return "ambicioso"
	if comp >= float(v["tecnico_min"]):
		return "tecnico"
	return String(cfg["otro"]["rasgo"])


static func afinidad(perfil: Dictionary, partido: Dictionary, distancia_max: float) -> float:
	## 1 = piensa como tu partido; 0 = a la distancia máxima o más (ejes eco/inst).
	var d := Vector2(float(perfil["eco"]) - float(partido.get("eje_eco", 0.0)), float(perfil["inst"]) - float(partido.get("eje_inst", 0.0))).length()
	return clampf(1.0 - d / distancia_max, 0.0, 1.0)


static func aliados(a: Dictionary, b: Dictionary, distancia: float) -> bool:
	## ¿Son aliados dos personajes? Piensan parecido (perfil a menos de `distancia`).
	return Vector2(float(a["perfil"]["eco"]) - float(b["perfil"]["eco"]), float(a["perfil"]["inst"]) - float(b["perfil"]["inst"])).length() < distancia


static var _agendas: Dictionary = {}
static var _agendas_listas := false


static func agendas() -> Dictionary:
	## Índice invertido de las agendas del elenco ampliado: {clave (categoría o id de carta): [[id del personaje, ±1], …]} (ver
	## postura_agenda); se arma una vez. Al leer una carta se consultan solo su id y su categoría, no todo el elenco.
	if not _agendas_listas:
		_agendas_listas = true
		for p in ampliado():
			var vistas := {}
			for x in p.get("agenda", []):
				var par := _clave_agenda(x)
				if String(par[0]) == "" or vistas.has(par[0]):
					continue  # como en postura_agenda, vale la primera mención de cada clave
				vistas[par[0]] = true
				if not _agendas.has(par[0]):
					_agendas[par[0]] = []
				_agendas[par[0]].append([String(p["id"]), int(par[1])])
	return _agendas


static func _clave_agenda(x: Variant) -> Array:
	var clave := ""
	var signo := 1
	if x is String:
		clave = x
		if clave.begins_with("-") or clave.begins_with("contra:"):
			signo = -1
			clave = clave.trim_prefix("-").trim_prefix("contra:")
	elif x is Dictionary:
		clave = String(x.get("categoria", x.get("carta", x.get("tema", ""))))
		signo = -1 if String(x.get("postura", "a_favor")) in ["en_contra", "contra", "rechaza"] else 1
	return [clave, signo]


static func postura_agenda(agenda: Variant, carta: Dictionary) -> int:
	## +1 si la carta va con la agenda del personaje, −1 si va en contra, 0 si no le toca. Acepta textos («salud», «carta_id»,
	## «-seguridad» o «contra:seguridad» para lo que rechaza) y diccionarios {categoria|carta|tema, postura: a_favor|en_contra}.
	if not agenda is Array:
		return 0
	var cat := String(carta.get("categoria", ""))
	var cid := String(carta.get("id", ""))
	for x in agenda:
		var par := _clave_agenda(x)
		if String(par[0]) != "" and (par[0] == cat or par[0] == cid):
			return int(par[1])
	return 0
