class_name IdiomaDatos
extends RefCounted
## Capa paralela de traducción de los textos de data/ (cartas, eventos, elenco, finales…): `data/i18n/<idioma>/*.json`.
## Cada archivo dice de qué JSON de data/ sale («archivo»), dónde está la lista («lista», "" = la raíz), qué campo la
## identifica («clave», "" = las claves son rutas desde la raíz) y los textos por id y campo («textos»; un campo puede
## ser una ruta con puntos, p. ej. "opciones.0.texto"). Al cargarse, cada texto en español se registra junto a su
## traducción en una Translation de Godot: las etiquetas que muestran ese texto tal cual se traducen solas y el resto
## usa tr(texto). Lo que no está traducido se ve en español. Nunca toca los datos cargados por Datos: la huella, el
## guardado y la simulación no cambian con el idioma.

const RAIZ := "res://data/i18n/"
const RAIZ_DATOS := "res://data/"

static var _cargados: Dictionary = {}  # idioma -> Translation registrada
static var _presentacion: Dictionary = {}  # idioma -> {archivo: copia traducida} de los textos que sim/ arma con plantillas
static var _datos: Dictionary = {}  # los datos de la partida (Main), para las plantillas de las cartas generadas
## Rutas cuya traducción también queda con un contexto (Idioma.en_contexto): el mismo texto en español se traduce distinto en otro
## lugar y la traducción sin contexto es una sola. «Técnico» como tono de la cadena nacional es «Technical»; como perfil, «Technocrat».
const CONTEXTOS := {"leyes.json": {"cadena_debates.cadena.tonos.": "tono_cadena"}}
static var _plantillas: Dictionary = {}  # idioma -> plantillas de todas sus capas, sumadas (unir_plantillas)
static var _huecos: Dictionary = {}  # idioma -> TraduccionPlantillas (textos que sim/ arma llenando {marcas})
static var _frases: Dictionary = {}  # idioma -> FrasesSim (frases que sim/ arma con cifras: plebiscito, hitos, caja fiscal, opciones de época)
static var _ID := RegEx.create_from_string("^[A-Za-z0-9_\\-]+$")  # ids que sirven de paso «@id» en una ruta estable


static func cargar(idioma: String) -> void:
	## Registra la traducción de los datos del idioma (una sola vez por idioma y arranque) y pone en uso los textos de
	## presentación traducidos (o los originales, con "es").
	_poner_presentacion(idioma)
	if _cargados.has(idioma) or not DirAccess.dir_exists_absolute(RAIZ + idioma):
		return
	var tr := Translation.new()
	tr.locale = idioma
	var huecos := TraduccionPlantillas.new()
	huecos.locale = idioma
	_huecos[idioma] = huecos
	TextosSim.agregar_a(huecos, idioma)  # frases que sim/ arma con nombres y cifras (game/textos_sim.gd): antes que las plantillas de data/
	var plantillas: Dictionary = {}
	for nombre in DirAccess.get_files_at(RAIZ + idioma):
		if not nombre.ends_with(".json") or nombre.begins_with("_"):
			continue
		var capa: Variant = Datos.leer_json(RAIZ + idioma + "/" + nombre)
		if not capa is Dictionary:
			continue
		if capa.has("plantillas"):
			unir_plantillas(plantillas, capa["plantillas"])  # varias capas pueden traer plantillas: se suman, no se pisan
		if capa.has("archivo"):
			registrar(tr, capa)
			if String(capa["archivo"]) in PRESENTACION:
				_presentacion.get_or_add(idioma, {})[String(capa["archivo"])] = copia_traducida(capa)
	_cargados[idioma] = tr
	_plantillas[idioma] = plantillas
	_registrar_plantillas(tr, plantillas)
	TranslationServer.add_translation(tr)
	_poner_capas(idioma)
	var arbol := Engine.get_main_loop() as SceneTree
	if arbol != null and not arbol.root.tree_exiting.is_connected(soltar):  # al cerrar, antes de que Godot libere los scripts
		arbol.root.tree_exiting.connect(soltar)
	_poner_presentacion(idioma)


static func exacta(texto: String) -> String:
	## La traducción de un texto de datos tal cual, en el idioma actual, sin plantillas ("" si no está o si el idioma es el español).
	var tr: Translation = _cargados.get(Idioma.actual)
	return "" if tr == null else String(tr.get_message(StringName(texto)))


static func _poner_capas(idioma: String) -> void:
	## FrasesSim y TraduccionPlantillas de un idioma entran siempre juntas y en este orden, FrasesSim primero (después de la exacta): sus
	## frases son más precisas, y las plantillas de datos solo deben ver lo que FrasesSim no reconoce. soltar() las saca juntas, en el mismo
	## orden. Ninguna otra parte las agrega ni las quita.
	var frases := FrasesSim.new()
	frases.locale = idioma
	_frases[idioma] = frases
	TranslationServer.add_translation(frases)
	TranslationServer.add_translation(_huecos[idioma])


static func soltar() -> void:
	## Saca del servidor de traducciones las que tienen script (si quedan registradas al cerrar, Godot aborta al salir): por idioma,
	## FrasesSim y luego TraduccionPlantillas, juntas (ver _poner_capas); después la exacta.
	var idiomas: Array = _frases.keys()
	for idioma in _huecos.keys():
		if idioma not in idiomas:
			idiomas.append(idioma)
	for idioma in idiomas:
		if _frases.has(idioma):
			TranslationServer.remove_translation(_frases[idioma])
		if _huecos.has(idioma):
			TranslationServer.remove_translation(_huecos[idioma])
	_frases.clear()
	_huecos.clear()
	for idioma in _cargados.keys():
		TranslationServer.remove_translation(_cargados[idioma])
	_cargados.clear()
	_plantillas.clear()


## Textos de solo presentación que sim/ arma con plantillas ({ref}, {tema}, {n}…) desde su propia copia en memoria: la
## traducción tiene que entrar antes de llenar la plantilla, así que se cambia esa copia (no la huella: ninguno de estos
## archivos entra en Datos.huella, y nada de la simulación lee su contenido).
const PRESENTACION: Array[String] = ["prensa.json", "desenlaces.json", "lineas_personajes.json", "voces_escritas.json"]


static func _poner_presentacion(idioma: String) -> void:
	var copias: Dictionary = _presentacion.get(idioma, {})
	TextosPrensa._datos = copias.get("prensa.json", {})  # {} = se vuelve a leer el original
	Desenlaces._textos = copias.get("desenlaces.json", {})
	FichasPersonajes._lineas = copias.get("lineas_personajes.json", {})
	VozPerfiles.usar(copias.get("voces_escritas.json", {}))  # piezas de la voz escrita en el idioma (perfiles y líneas se rearman)


static func copia_traducida(capa: Dictionary) -> Variant:
	## El JSON original de la capa con sus textos reemplazados por la traducción (solo capas por ruta, sin «clave»).
	var origen: Variant = Datos.leer_json(RAIZ_DATOS + String(capa["archivo"]))
	var textos: Dictionary = capa.get("textos", {})
	for ruta in textos:
		var pasos := String(ruta).split(".")
		var padre: Variant = _en_ruta(origen, ".".join(pasos.slice(0, pasos.size() - 1)))
		var ultimo := pasos[pasos.size() - 1]
		if padre is Dictionary and (padre as Dictionary).get(ultimo) is String:
			padre[ultimo] = String(textos[ruta])
		elif padre is Array and ultimo.is_valid_int() and int(ultimo) < (padre as Array).size():
			padre[int(ultimo)] = String(textos[ruta])
	return origen


static func registrar(tr: Translation, capa: Dictionary) -> int:
	## Agrega a `tr` los pares español -> traducción de una capa; devuelve cuántos encontró en el JSON original.
	var origen: Variant = Datos.leer_json(RAIZ_DATOS + String(capa["archivo"]))
	if origen == null:
		return 0
	var textos: Dictionary = capa.get("textos", {})
	var clave := String(capa.get("clave", ""))
	var n := 0
	if clave == "":
		var cache := {}  # índices por id de las listas ya recorridas (rutas estables de las épocas)
		var ctx: Dictionary = CONTEXTOS.get(String(capa["archivo"]), {})
		for ruta in textos:
			var o: Variant = _en_ruta(origen, String(ruta), cache)
			n += _par(tr, o, textos[ruta])
			for pre in ctx:  # el mismo español con otra traducción según dónde se muestra («Técnico»: tono o perfil)
				if String(ruta).begins_with(String(pre)) and o is String and String(textos[ruta]) != "":
					tr.add_message(String(o), String(textos[ruta]), StringName(ctx[pre]))
		return n
	var lista: Variant = _en_ruta(origen, String(capa.get("lista", "")))
	if not lista is Array:
		return 0
	for item in lista:
		if item is Dictionary and textos.has(str(item.get(clave, ""))):
			var campos: Dictionary = textos[str(item[clave])]
			for campo in campos:
				n += _par(tr, _en_ruta(item, String(campo)), campos[campo])
	return n


static func _par(tr: Translation, original: Variant, traduccion: Variant) -> int:
	if not original is String or not traduccion is String or String(traduccion).is_empty() or String(original).is_empty():
		return 0
	tr.add_message(String(original), String(traduccion))
	if (String(original).contains("{") or String(original).contains("%s") or String(original).contains("$")) and _huecos.has(tr.locale):
		(_huecos[tr.locale] as TraduccionPlantillas).agregar(String(original), String(traduccion))
	return 1


static func _en_ruta(raiz: Variant, ruta: String, cache: Dictionary = {}) -> Variant:
	## Valor en una ruta con puntos ("opciones.0.texto"); null si no existe. Un paso «@id» elige el elemento de una lista por su id
	## (rutas estables de las épocas, tools/i18n_epocas.py): «gobiernos.@gob_x.eventos.@ev_y.opciones.0.texto».
	var v: Variant = raiz
	if ruta == "":
		return v
	var hecho := ""
	var pasos := ruta.split(".")
	for n in pasos.size():
		var paso := pasos[n]
		if v is Dictionary and not (v as Dictionary).has(paso) and (v as Dictionary).has(".".join(pasos.slice(n))):
			return (v as Dictionary)[".".join(pasos.slice(n))]  # §R24: claves con puntos («textos.inicio.titulo» de carrera_liceo.json)
		if v is Array and paso.begins_with("@"):
			if not cache.has(hecho):
				cache[hecho] = claves_lista(v)
			var i: int = (cache[hecho] as Dictionary).get(paso.substr(1), -1)
			if i < 0:
				return null
			v = (v as Array)[i]
		elif v is Dictionary:
			v = (v as Dictionary).get(paso)
		elif v is Array and paso.is_valid_int() and int(paso) < (v as Array).size():
			v = (v as Array)[int(paso)]
		else:
			return null
		hecho += "." + paso
	return v


static func claves_lista(lista: Array) -> Dictionary:
	## id estable -> índice (misma regla que tools/i18n_epocas.py › claves_lista): el «id» del elemento, o el de su «carta»,
	## «evento» o «medidor» (o «evento» si es un texto). Un id repetido suma el primer gobierno del elemento («frente+gob_x»); si
	## aun así se repite, ese elemento solo se alcanza por índice.
	var base: Array[String] = []
	for e in lista:
		base.append(_clave_elemento(e))
	var largas: Array[String] = []
	for i in lista.size():
		var b := base[i]
		if b != "" and base.count(b) > 1 and lista[i] is Dictionary:
			var gs: Variant = (lista[i] as Dictionary).get("gobiernos")
			b += "+" + (str(gs[0]) if gs is Array and not (gs as Array).is_empty() else "")
		largas.append(b)
	var out := {}
	for i in largas.size():
		if largas[i] != "" and largas.count(largas[i]) == 1:
			out[largas[i]] = i
	return out


static func _clave_elemento(e: Variant) -> String:
	if not e is Dictionary:
		return ""
	for k in ["id", "carta", "evento", "medidor"]:
		var v: Variant = (e as Dictionary).get(k)
		if v is Dictionary:
			v = (v as Dictionary).get("id")
		if v is String and _ID.search(String(v)) != null:
			return String(v)
	return ""


static func al_cargar_datos(datos: Dictionary) -> void:
	## Main entrega los datos al cargarlos: las cartas generadas de proyectos reales se traducen por plantilla.
	_datos = datos
	for idioma in _cargados:
		_registrar_plantillas(_cargados[idioma], _plantillas.get(idioma, {}))  # las de todas las capas, ya sumadas al cargar


static func unir_plantillas(a: Dictionary, b: Dictionary) -> void:
	## Suma a `a` las plantillas de otra capa: un grupo que ya existe («prefijos») se completa; lo nuevo se agrega.
	for k in b:
		if a.get(k) is Dictionary and b[k] is Dictionary:
			(a[k] as Dictionary).merge(b[k])
		else:
			a[k] = b[k].duplicate(true) if b[k] is Dictionary or b[k] is Array else b[k]


static func _registrar_plantillas(tr: Translation, plantillas: Dictionary) -> void:
	## Títulos de las cartas generadas (tools/generar_cartas.py): «Inaugurar: <obra>» -> «Inaugurate: <obra>». El nombre propio
	## de la obra queda en español; solo se traduce la parte que pone la plantilla.
	var prefijos: Dictionary = plantillas.get("prefijos", {})
	if prefijos.is_empty() or _datos.is_empty():
		return
	for c in _datos.get("cartas", []):
		var t := String(c.get("titulo", ""))
		for p in prefijos:
			if t.begins_with(String(p)) and String(tr.get_message(t)).is_empty():
				tr.add_message(t, String(prefijos[p]) + t.substr(String(p).length()))
				break
