class_name VozPerfiles
extends RefCounted
## Perfil de «voz escrita» de cada personaje (dueño, 15-dic-2026: «los diálogos son muy básicos y con solo una voz, ¿dónde quedan las
## personalidades y las voces de cada uno?»). Un perfil dice cómo habla alguien: registro (formal, semiformal, coloquial), trato
## (usted o tú), largo de frase, humor (seco, irónico, cálido, campechano), cómo se pone molesto (frío, explosivo, pasivo, irónico) y
## contento (efusivo, sobrio, agradecido), su oficio (metáforas de médico, profesor, ingeniero…), sus temas, su «casa» (el ministerio,
## la bancada, la redacción), su origen y sus aperturas y cierres propios.
## Sale de sus datos con el generador de data/voces_escritas.json › generador: estilo del ministro o grupo y temperamento, palabras del
## alias, el rasgo, el rol, el perfil o la bio, la edad del retrato y el riesgo de escándalo. Así cualquier personaje nuevo (autoridades
## regionales, jefes de instituciones, más ministros) tiene voz sin escribirla. Los más visibles tienen un perfil escrito a mano
## (voces_escritas.json › perfiles) que pisa lo generado. Se arma una vez por personaje y se guarda en memoria. Solo presentación.
## Los 100 ministros, 20 asesores y 42 figuras del entorno traen además su ficha de habla escrita en data («voz»: registro, humor, trato,
## profesión, origen y dos frases típicas; FichasPersonajes la copia a su ficha). Esa ficha manda sobre lo deducido de las palabras, y sus
## frases típicas salen de vez en cuando en sus líneas (muletilla: a lo más una cada MULETILLA_CADA apariciones, alternando las dos).

const RUTA := "res://data/voces_escritas.json"
const ARCHIVOS: Array[String] = ["res://data/ministros.json", "res://data/asesores.json", "res://data/elenco_ampliado.json", "res://data/regiones_voz.json",
	"res://data/figuras_entorno.json"]
const CAMPOS_TEXTO: Array[String] = ["alias", "nombre", "rasgo", "rol", "cargo", "cartera", "perfil", "bio", "comuna", "temperamento"]

static var _datos: Dictionary = {}
static var _indice: Dictionary = {}  # id -> datos del personaje (de los archivos de data/)
static var _indice_listo := false
static var _cache: Dictionary = {}  # id -> perfil ya armado
static var _vistas: Dictionary = {}  # id -> [líneas dichas, línea de su última frase típica, cuál de sus frases toca]

const MULETILLA_CADA := 4  # una frase típica, a lo más una vez cada tantas líneas del mismo personaje (y a más tardar a las CADA + 2)
const REGISTRO_FICHA := {"formal": "formal", "tecnico": "formal", "campechano": "semiformal", "coloquial": "coloquial"}  # ficha -> núcleos
const HUMOR_FICHA := {"seco": "seco", "serio": "seco", "ironico": "ironico", "calido": "calido", "picaro": "campechano"}  # ficha -> banco


static func datos() -> Dictionary:
	## data/voces_escritas.json ({} si falta).
	if _datos.is_empty() and FileAccess.file_exists(RUTA):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA))
		if d is Dictionary:
			_datos = d
	return _datos


static func usar(d: Dictionary) -> void:
	## Piezas en otro idioma (IdiomaDatos: copia traducida de voces_escritas.json; {} = el original). Los perfiles y las líneas ya
	## armados se olvidan para rearmarse con las piezas nuevas; el registro, el humor y el resto del perfil no cambian.
	_datos = d
	_cache.clear()
	VozEscrita.olvidar()


static func datos_de(id: String) -> Dictionary:
	## Datos de un personaje conocido por id (ministro, asesor, elenco ampliado, autoridad regional o «elenco:<rol>»); {} si no está.
	_preparar()
	return _indice.get(id, {})


static func registrar(d: Dictionary) -> void:
	## Suma al catálogo un personaje que no está en los archivos de data/ (p. ej. uno que agregue otro módulo con sus propios datos):
	## basta con su id y los campos que tenga (nombre, rol o cargo, grupo o temperamento, rasgo, retrato…). No pisa a uno conocido.
	_preparar()
	var id := String(d.get("id", ""))
	if id != "" and not _indice.has(id):
		_indice[id] = d
		_cache.erase(id)


static func conocidos() -> Array:
	## Ids de todos los personajes que tienen datos (para pruebas y para recorrer el catálogo).
	_preparar()
	return _indice.keys()


static func _preparar() -> void:
	if _indice_listo:
		return
	_indice_listo = true
	for ruta in ARCHIVOS:
		if FileAccess.file_exists(ruta):
			_recoger(JSON.parse_string(FileAccess.get_file_as_string(ruta)), "")
	for rol in Elenco.FICHAS:
		var f: Dictionary = Elenco.FICHAS[rol]
		var voz: Variant = _indice.get("elenco:" + String(rol), {}).get("voz", {})  # su ficha de habla (data/figuras_entorno.json), si la tiene
		_indice["elenco:" + String(rol)] = {"id": "elenco:" + String(rol), "nombre": f["nombre"], "cargo": f["cargo"], "grupo": "elenco", "rol_elenco": rol, "voz": voz}


static func _recoger(v: Variant, grupo: String) -> void:
	if v is Array:
		for x in v:
			if x is Dictionary and String(x.get("id", "")) != "":
				var d: Dictionary = x
				if not d.has("grupo") and grupo != "":
					d = d.duplicate()
					d["grupo"] = grupo
				_indice[String(d["id"])] = d
			else:
				_recoger(x, grupo)
	elif v is Dictionary:
		for k in v:
			if v[k] is Array or v[k] is Dictionary:
				_recoger(v[k], String(k))


static func perfil(id: String, d: Dictionary = {}) -> Dictionary:
	## Perfil de voz de `id`: el escrito a mano si existe, sobre el generado de sus datos (`d` o los de data/). Siempre trae todas las
	## claves (registro, trato, largo, humor, molesto, contento, oficio, temas, casa, origen, aperturas, cierres, resumen, a_mano).
	if d.is_empty() and _cache.has(id):
		return _cache[id]
	var base := d if not d.is_empty() else datos_de(id)
	var p := generar(id, base)
	var mano: Variant = datos().get("perfiles", {}).get(id)
	if mano is Dictionary:
		p.merge(mano, true)
		p["a_mano"] = true
		var v: Variant = base.get("voz")
		if v is Dictionary and not (mano as Dictionary).has("muletillas"):  # el trato escrito a mano manda también en sus frases típicas
			p["muletillas"] = muletillas_de(id, String(p["trato"]), (v as Dictionary).get("muletillas", []))
	if d.is_empty():
		_cache[id] = p
	return p


static func _familia(d: Dictionary, g: Dictionary) -> String:
	var fams: Dictionary = g.get("familias", {})
	var est := String(d.get("estilo", ""))
	if fams.has(est):
		return est
	var por: Dictionary = g.get("familia_por_grupo", {})
	for k in [String(d.get("temperamento", "")), String(d.get("grupo", ""))]:
		if por.has(k):
			return String(por[k])
	return "negociador"


static func _texto(d: Dictionary) -> String:
	var t := ""
	for k in CAMPOS_TEXTO:
		var v: Variant = d.get(k)
		if v is String:
			t += " " + String(v)
	return t.to_lower() + " "


static func generar(id: String, d: Dictionary) -> Dictionary:
	## Perfil armado solo desde los datos (sin el escrito a mano). Determinista: el mismo id y los mismos datos dan el mismo perfil.
	var g: Dictionary = datos().get("generador", {})
	var fam := _familia(d, g)
	var f: Dictionary = g.get("familias", {}).get(fam, {})
	var p := {"id": id, "familia": fam, "registro": String(f.get("registro", "semiformal")), "trato": "usted", "largo": String(f.get("largo", "medio")),
		"humor": String(f.get("humor", "seco")), "molesto": String(f.get("molesto", "pasivo")), "contento": String(f.get("contento", "sobrio")),
		"oficio": "", "origen": "", "a_mano": false, "muletillas": []}
	var t := _texto(d)
	var fijado := {}
	for par in g.get("claves", []):
		if t.contains(String(par[0])):
			for k in par[1]:
				if not fijado.has(k):
					p[k] = par[1][k]
					fijado[k] = true
	var ret: Variant = d.get("retrato", {})
	var edad := int(ret.get("edad", 0)) if ret is Dictionary and (ret.get("edad") is float or ret.get("edad") is int) else 0
	if edad > 0 and edad < 35 and not fijado.has("registro"):
		p["registro"] = "coloquial"
	if edad >= 65 and not fijado.has("largo"):
		p["largo"] = "largo"
	if float(d.get("riesgo_escandalo", 0.0)) >= 0.12 and not fijado.has("humor"):
		p["humor"] = "ironico"
		p["molesto"] = "ironico"
	for par in g.get("oficios", []):
		if t.contains(String(par[0])):
			p["oficio"] = String(par[1])
			break
	for par in g.get("origenes", []):
		if t.contains(String(par[0])):
			p["origen"] = String(par[1])
			break
	if d.get("voz") is Dictionary and not (d["voz"] as Dictionary).is_empty():
		_ficha(p, d["voz"], g)
	var slot := String(d.get("ministerio", ""))
	var grupo := String(d.get("grupo", ""))
	p["temas"] = g.get("temas_ministerio", {}).get(slot, g.get("temas_grupo", {}).get(grupo, [Idioma.t("lo nuestro"), Idioma.t("la pega de todos los días")]))
	p["casa"] = String(g.get("casa_ministerio", {}).get(slot, g.get("casa_grupo", {}).get(grupo, Idioma.t("mi equipo"))))
	var h := Huella.fnv32("voz:" + id)
	p["aperturas"] = _dos(f.get("aperturas", []), h)
	p["cierres"] = _dos(f.get("cierres", []), h >> 7)
	if p["registro"] == "coloquial":
		var voc: Array = g.get("vocativo", [])
		if not voc.is_empty():
			(p["aperturas"] as Array).append(voc[(h >> 13) % voc.size()])
	p["resumen"] = resumen(p)
	return p


static func _ficha(p: Dictionary, v: Dictionary, g: Dictionary) -> void:
	## La ficha de habla escrita en los datos pisa lo deducido de las palabras: registro, humor, trato, oficio (de su profesión), origen y
	## sus dos frases típicas. Un valor que el generador no conoce deja lo deducido.
	p["registro"] = String(REGISTRO_FICHA.get(String(v.get("registro", "")), p["registro"]))
	p["humor"] = String(HUMOR_FICHA.get(String(v.get("humor", "")), p["humor"]))
	if String(v.get("trato", "")) in ["tu", "usted"]:
		p["trato"] = String(v["trato"])
	var prof := " " + String(v.get("profesion", "")).to_lower() + " "
	for par in (g.get("oficios_profesion", []) as Array) + (g.get("oficios", []) as Array):
		if prof.strip_edges() != "" and prof.contains(String(par[0])):
			p["oficio"] = String(par[1])
			break
	if String(v.get("origen", "")) != "":
		p["origen"] = String(v["origen"])
	p["muletillas"] = muletillas_de(String(p.get("id", "")), String(p["trato"]), v.get("muletillas", []), g)


static func muletillas_de(id: String, trato: String, lista: Variant, g: Dictionary = {}) -> Array:
	## Las frases típicas de la ficha, ajustadas (voces_escritas.json › generador): la que trata al jugador con género pasa a su forma
	## neutra (muletillas_neutras; «Presidente» se queda); se quita la que pide el otro trato (muletillas_trato: «Con todo respeto.» no va
	## con quien tutea) y la que no es de su contexto (muletillas_quien: solo los ids que empiezan así). A quien tutea, la que perdería pasa
	## a su forma con tú si muletillas_tu la tiene («Te lo digo con cariño.»): así el mentor no se queda sin frases.
	if g.is_empty():
		g = datos().get("generador", {})
	var neutras := {}
	for par in g.get("muletillas_neutras", []):
		neutras[String(par[0])] = String(par[1])
	var otro: Array = (g.get("muletillas_trato", {}) as Dictionary).get("usted" if trato == "tu" else "tu", [])
	var quien: Dictionary = g.get("muletillas_quien", {})
	var con_tu := {}
	if trato == "tu":
		for par in g.get("muletillas_tu", []):
			con_tu[String(par[0])] = String(par[1])
	var out: Array = []
	for x in (lista if lista is Array else []):
		if not x is String or x == "":
			continue
		if otro.has(x) or (quien.has(x) and not (quien[x] as Array).any(func(pre: Variant) -> bool: return id.begins_with(String(pre)))):
			if con_tu.has(x):
				out.append(con_tu[x])
			continue
		out.append(String(neutras.get(x, x)))
	return out


static func muletilla(p: Dictionary, h: int) -> Dictionary:
	## Cuenta una línea nueva de `p` y dice si le toca una de sus frases típicas: {texto (en el idioma de la interfaz), al_inicio}, o {} si
	## no toca. Nunca antes de MULETILLA_CADA líneas desde la anterior; desde ahí, según `h`, y a más tardar dos líneas después. Alterna
	## sus frases. La primera puede salir en su primera o segunda línea. Va al inicio si está en generador › muletillas_al_inicio. La cuenta
	## de la frase (cuál toca y desde cuándo) solo avanza con muletilla_dicha, cuando la frase quedó de verdad en la línea.
	var l: Array = p.get("muletillas", [])
	var id := String(p.get("id", ""))
	if l.is_empty() or id == "":
		return {}
	var v: Array = _vistas.get_or_add(id, [0, -MULETILLA_CADA, 0])
	v[0] = int(v[0]) + 1
	var hueco := int(v[0]) - int(v[1])
	if hueco < MULETILLA_CADA or (hueco < MULETILLA_CADA + 2 and h % 2 == 1):
		return {}
	var frase := String(l[int(v[2]) % l.size()])
	var al_inicio := (datos().get("generador", {}).get("muletillas_al_inicio", []) as Array).has(frase)
	if not al_inicio:  # la forma neutra de una frase de inicio también va al inicio
		for par in datos().get("generador", {}).get("muletillas_neutras", []):
			if String(par[1]) == frase and (datos().get("generador", {}).get("muletillas_al_inicio", []) as Array).has(String(par[0])):
				al_inicio = true
	return {"texto": Idioma.t(frase), "al_inicio": al_inicio}


static func muletilla_dicha(p: Dictionary) -> void:
	## La frase típica que dio muletilla() quedó en la línea: cuenta desde aquí y la próxima vez toca la otra.
	var v: Variant = _vistas.get(String(p.get("id", "")))
	if v is Array:
		v[1] = v[0]
		v[2] = int(v[2]) + 1


static func olvidar_vistas() -> void:
	## Vacía la cuenta de líneas por personaje (pruebas, partida nueva, cambio de idioma).
	_vistas.clear()


static func _dos(lista: Array, h: int) -> Array:
	## Dos piezas distintas de la lista según el hash (o las que haya).
	if lista.size() <= 2:
		return lista.duplicate()
	var a := h % lista.size()
	var b := (a + 1 + (h >> 4) % (lista.size() - 1)) % lista.size()
	return [lista[a], lista[b]]


const NOMBRE_REGISTRO := {"formal": "habla formal", "semiformal": "habla cercana pero cuidada", "coloquial": "habla coloquial"}
const NOMBRE_LARGO := {"corto": "frases cortas", "medio": "frases medianas", "largo": "se extiende"}
const NOMBRE_HUMOR := {"seco": "humor seco", "ironico": "ironía", "calido": "calidez", "campechano": "humor de barrio", "ninguno": "sin humor"}
const NOMBRE_MOLESTO := {"frio": "se enfría", "explosivo": "explota", "pasivo": "suelta indirectas", "ironico": "responde con ironía"}


static func resumen(p: Dictionary) -> String:
	## Descripción corta del perfil para la ficha: «Habla formal, frases medianas, humor seco; si se molesta, se enfría» (sin marcar género).
	var r := Idioma.t("%s, %s, %s; si se molesta, %s") % [Idioma.t(String(NOMBRE_REGISTRO.get(p["registro"], p["registro"]))),
		Idioma.t(String(NOMBRE_LARGO.get(p["largo"], p["largo"]))), Idioma.t(String(NOMBRE_HUMOR.get(p["humor"], p["humor"]))),
		Idioma.t(String(NOMBRE_MOLESTO.get(p["molesto"], p["molesto"])))]
	if String(p.get("trato", "usted")) == "tu":
		r += Idioma.t("; tutea")
	return r.left(1).to_upper() + r.substr(1)
