class_name TextosMundo
extends RefCounted
## §R10 (evaluación del 22-dic-2026, «Mundo y países: 55/100» y «Acuerdos comerciales: 66/100»): ficha escrita de los países
## más relevantes para Chile (vínculo, temas y tono diplomático) y qué gana y qué cede Chile con cada acuerdo comercial.
## Textos en data/textos_mundo.json (fuera de la huella; inglés en data/i18n/en/textos_mundo.json). Solo presentación.

const RUTA := "res://data/textos_mundo.json"

static var _datos: Dictionary = {}


static func datos() -> Dictionary:
	if _datos.is_empty():
		var d: Variant = Datos.leer_json(RUTA) if FileAccess.file_exists(RUTA) else null
		_datos = d if d is Dictionary else {"paises": {}, "acuerdos": {}}
	return _datos


static func pais(iso: String) -> Dictionary:
	return (datos().get("paises", {}) as Dictionary).get(iso, {})


static func acuerdo(id: String) -> Dictionary:
	return (datos().get("acuerdos", {}) as Dictionary).get(id, {})


static func agregar_pais(cuerpo: Control, iso: String) -> void:
	## Vínculo con Chile, temas y tono de la ficha del país (nada si el país no tiene ficha escrita).
	var f := pais(iso)
	if f.is_empty():
		return
	cuerpo.add_child(Tema.etiqueta(Idioma.t(String(f["vinculo"])), 12, Tema.TEXTO, false, 600))
	cuerpo.add_child(Tema.etiqueta(Idioma.t("Temas: %s") % Idioma.t(String(f["temas"])), 11, Tema.TEXTO_SUAVE, false, 600))
	cuerpo.add_child(Tema.etiqueta(Idioma.t("Tono: %s") % Idioma.t(String(f["tono"])), 11, Tema.TEXTO_SUAVE, false, 600))


static func linea_acuerdo(id: String) -> String:
	## «Chile gana: … Cede: …» o "" si el acuerdo no tiene texto.
	var a := acuerdo(id)
	if a.is_empty():
		return ""
	return Idioma.t("Chile gana: %s Cede: %s") % [Idioma.t(String(a["gana"])), Idioma.t(String(a["cede"]))]
