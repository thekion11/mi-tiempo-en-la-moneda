class_name NombreRegion
extends RefCounted
## Mejora #252 (MEJORAS_PRUEBA_03DIC): una sola regla para escribir el nombre de una región en la interfaz.
## - largo(): donde hay espacio (fichas, listas, selectores, frases): «Región Metropolitana» para la de Santiago y el nombre
##   de data/regiones.json para las demás.
## - corto(): solo en chips, rieles y tarjetas estrechas: «RM», «Magallanes», «Arica». Los ids de data/ no cambian.

const LARGO_RM := "Región Metropolitana"
const CORTO_RM := "RM"
const TODO_EL_PAIS := "todo el país"


static func largo(nombre: String) -> String:
	if nombre.begins_with("Metropolitana") or nombre.begins_with("Región Metropolitana"):
		return LARGO_RM
	return nombre


static func corto(nombre: String) -> String:
	if nombre.begins_with("Metropolitana") or nombre.begins_with("Región Metropolitana"):
		return CORTO_RM
	return nombre.replace(" y la Antártica Chilena", "").replace(" y Parinacota", "")


static func de_id(regiones: Array, id: String, es_corto: bool = false) -> String:
	## Nombre de la región `id` según data/regiones.json (el id si no está). Sin región (una obra de carta jugada sin tocar una región,
	## 27-dic-2026) es «todo el país»: antes quedaba vacío y dejaba « · 26 semanas de obra» o «Buses nuevos en .».
	if id == "":
		return Idioma.t(TODO_EL_PAIS)
	for r in regiones:
		if String(r["id"]) == id:
			return corto(String(r["nombre"])) if es_corto else largo(String(r["nombre"]))
	return id
