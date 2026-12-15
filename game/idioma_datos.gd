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
static var _datos: Dictionary = {}  # los datos de la partida (Main), para las plantillas de las cartas generadas


static func cargar(idioma: String) -> void:
	## Registra la traducción de los datos del idioma (una sola vez por idioma y arranque).
	if _cargados.has(idioma) or not DirAccess.dir_exists_absolute(RAIZ + idioma):
		return
	var tr := Translation.new()
	tr.locale = idioma
	var plantillas: Dictionary = {}
	for nombre in DirAccess.get_files_at(RAIZ + idioma):
		if not nombre.ends_with(".json") or nombre.begins_with("_"):
			continue
		var capa: Variant = Datos.leer_json(RAIZ + idioma + "/" + nombre)
		if not capa is Dictionary:
			continue
		if capa.has("plantillas"):
			plantillas = capa["plantillas"]
		if capa.has("archivo"):
			registrar(tr, capa)
	_cargados[idioma] = tr
	_registrar_plantillas(tr, plantillas)
	TranslationServer.add_translation(tr)


static func registrar(tr: Translation, capa: Dictionary) -> int:
	## Agrega a `tr` los pares español -> traducción de una capa; devuelve cuántos encontró en el JSON original.
	var origen: Variant = Datos.leer_json(RAIZ_DATOS + String(capa["archivo"]))
	if origen == null:
		return 0
	var textos: Dictionary = capa.get("textos", {})
	var clave := String(capa.get("clave", ""))
	var n := 0
	if clave == "":
		for ruta in textos:
			n += _par(tr, _en_ruta(origen, String(ruta)), textos[ruta])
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
	return 1


static func _en_ruta(raiz: Variant, ruta: String) -> Variant:
	## Valor en una ruta con puntos ("opciones.0.texto"); null si no existe.
	var v: Variant = raiz
	if ruta == "":
		return v
	for paso in ruta.split("."):
		if v is Dictionary:
			v = (v as Dictionary).get(paso)
		elif v is Array and paso.is_valid_int() and int(paso) < (v as Array).size():
			v = (v as Array)[int(paso)]
		else:
			return null
	return v


static func al_cargar_datos(datos: Dictionary) -> void:
	## Main entrega los datos al cargarlos: las cartas generadas de proyectos reales se traducen por plantilla.
	_datos = datos
	for idioma in _cargados:
		var capa: Variant = Datos.leer_json(RAIZ + idioma + "/plantillas.json")
		if capa is Dictionary:
			_registrar_plantillas(_cargados[idioma], capa.get("plantillas", {}))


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
