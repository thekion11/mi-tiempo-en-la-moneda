class_name CapasMapa
extends RefCounted
## Lo que el mapa del día muestra además de la aprobación (§FB, docs/MEJORAS_PRUEBA_03DIC.md #59, #33, #128, #130 y
## #132): obras con el ícono de su tipo, nieve en invierno, incendios de verano y la región de un evento regional. Solo
## presentación: lee el estado del motor, no lo cambia. Las cifras de aquí son de interfaz (meses, semanas a la vista).

const MESES_INVIERNO := [6, 7, 8]  # #130: junio a agosto
const MESES_VERANO := [12, 1, 2, 3]  # #132: diciembre a marzo, la temporada de incendios forestales
const SEMANAS_INCENDIO := 6  # cuántas semanas queda la llama en el mapa después del evento
const CENTRO_SUR := ["valparaiso", "biobio", "araucania"]  # incendio sin región: tres regiones de los grandes incendios recientes (Valparaíso 2024; Biobío y La Araucanía 2023)
## Palabras (sin tildes, en minúsculas) que ubican un evento en una región: el nombre de la región o una ciudad suya.
const LUGARES := {
	"arica": "arica", "parinacota": "arica", "tarapaca": "tarapaca", "iquique": "tarapaca", "antofagasta": "antofagasta",
	"calama": "antofagasta", "atacama": "atacama", "copiapo": "atacama", "coquimbo": "coquimbo", "la serena": "coquimbo",
	"valparaiso": "valparaiso", "vina del mar": "valparaiso", "rapa nui": "valparaiso", "isla de pascua": "valparaiso",
	"juan fernandez": "valparaiso", "metropolitana": "metropolitana", "santiago": "metropolitana", "o'higgins": "ohiggins",
	"rancagua": "ohiggins", "maule": "maule", "talca": "maule", "nuble": "nuble", "chillan": "nuble", "biobio": "biobio",
	"concepcion": "biobio", "araucania": "araucania", "temuco": "araucania", "los rios": "losrios", "valdivia": "losrios",
	"los lagos": "loslagos", "puerto montt": "loslagos", "chiloe": "loslagos", "aysen": "aysen", "coyhaique": "aysen",
	"magallanes": "magallanes", "punta arenas": "magallanes",
}
## Tipo de obra -> ícono (Icono.TIPOS), primero por palabras del nombre y si no por la categoría de la carta (#128).
const PALABRAS_OBRA := [
	["salud", ["hospital", "cesfam", "sapu", "clinica", "salud", "consultorio"]],
	["escuela", ["escuela", "liceo", "colegio", "jardin infantil", "universidad", "educa"]],  # i18n: no
	["train", ["metro", "tren", "ferro", "tranvia", "teleferico", "biotren", "efe ", "buses", "corredor", "transporte"]],  # i18n: no
	["home", ["vivienda", "barrio", "campamento", "habitacional"]],
	["bolt", ["energia", "electric", "solar", "hidrogeno", "transmision", "eolic"]],
]
## Vehículo que llega al mapa por familia de obra (FamiliaObra): el mismo criterio que el sonido de llegada de la ceremonia.
const LLEGADA := {"metro_viaducto": "tren", "metro_subterraneo": "tren", "tranvia": "tren", "tren_rapido": "tren", "tren": "tren",
	"terminal_buses": "bus", "corredor_buses": "bus", "buses_electricos": "bus"}
const POR_CATEGORIA := {"transportes": "train", "salud": "salud", "educacion": "escuela", "vivienda": "home", "energia": "bolt"}

static var _patron: RegEx


static func _normal(t: String) -> String:
	## Minúsculas sin tildes (ñ -> n), para buscar lugares y palabras.
	var r := t.to_lower()
	for par: Array in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"], ["ñ", "n"], ["’", "'"]]:
		r = r.replace(par[0], par[1])
	return r


static func region_de_evento(ev: Dictionary) -> String:
	## Región de un evento: su campo «region» si lo trae; si no, el primer lugar que nombra el título o la descripción.
	## Las votaciones del Congreso son leyes nacionales: no tienen región. "" si el evento es nacional.
	if String(ev.get("region", "")) != "":
		return String(ev["region"])
	if ev.get("votacion", null) != null:
		return ""
	if _patron == null:
		_patron = RegEx.create_from_string("\\b(%s)\\b" % "|".join(LUGARES.keys()))
	var m := _patron.search(_normal("%s %s" % [String(ev.get("titulo", "")), String(ev.get("descripcion", ""))]))
	return String(LUGARES[m.get_string(1)]) if m != null else ""


static func mes(iso: String) -> int:
	return int(iso.substr(5, 2)) if iso.length() >= 7 else 0


static func incendios(motor: MotorTurno, iso: String) -> Array:
	## Regiones con un incendio reciente (eventos con «incendio» en su id, hace SEMANAS_INCENDIO o menos), solo en verano.
	var res: Array = []
	if not MESES_VERANO.has(mes(iso)):
		return res
	var ahora := motor.eventos.semana_abs()
	var oc: Dictionary = motor.estado.eventos_ocurridos
	for id: String in oc.keys():
		if not id.contains("incendio") or EscenarioEventos.de_escenario(id) or ahora - int(oc[id]) > SEMANAS_INCENDIO:  # ids de escenario: no
			continue
		var reg := ""
		for evt in motor.catalogo_eventos:
			if String(evt["id"]) == id:
				reg = region_de_evento(evt)
		for r in ([reg] if reg != "" else CENTRO_SUR):
			if not res.has(r):
				res.append(r)
	return res


static func tipo_obra(obra: Dictionary, motor: MotorTurno) -> String:
	## Ícono de la obra: por su nombre (hospital, liceo, tren…) o por la categoría de la carta que la abrió; si no, edificio.
	var n := _normal(String(obra.get("nombre", ""))) + " "
	for par: Array in PALABRAS_OBRA:
		for p: String in par[1]:
			if n.contains(p):
				return String(par[0])
	if obra.has("propuesta"):  # las propuestas del Comité son líneas de Metro, trenes, tranvías y corredores
		return "train"
	var carta: Dictionary = motor._cartas_por_id.get(String(obra.get("carta_id", "")), {})
	return String(POR_CATEGORIA.get(String(carta.get("categoria", "")), "building"))


static func aplicar(mapa: MapaChile, motor: MotorTurno, iso: String) -> void:
	## Refresco del mapa del día: aprobación, obras (cuántas y de qué tipo), propuestas, fiesta, invierno e incendios.
	var est := motor.estado
	var obras: Dictionary = {}
	var tipos: Dictionary = {}
	for o in est.obras_en_curso:
		var r := String(o["region"])
		obras[r] = int(obras.get(r, 0)) + 1
		if not tipos.has(r):  # la primera obra de la región (la más antigua) da el ícono
			tipos[r] = tipo_obra(o, motor)
	var props: Dictionary = {}
	for pid in est.propuestas_abiertas:
		props[String(motor.catalogo_propuestas[pid].get("region", ""))] = true
	mapa.obra_tipo = tipos
	mapa.obra_avance = ObrasVista.avance_por_region(est)  # ronda 12: el marcador muestra cuánto lleva la obra
	mapa.obra_hito = ObrasVista.hitos_por_region(motor)
	mapa.invierno = MESES_INVIERNO.has(mes(iso))
	mapa.actualizar(est.aprobacion_regional, obras, props)
	Ambiente.fiesta(mapa, motor, Feriados.fiesta_semana(iso))  # feriados en el mapa vivo (#112)
	if mapa._decor != null:
		(mapa._decor as MapaDecor).incendios = incendios(motor, iso)
		(mapa._decor as MapaDecor).barcos = barcos_carga(motor)
		(mapa._decor as MapaDecor).llegadas = llegadas_transporte(motor)


static func pulsar(mapa: MapaChile, region: String) -> void:
	## La región de un evento regional late unos segundos sobre el mapa (#59).
	if region != "" and mapa._decor != null:
		(mapa._decor as MapaDecor).pulsar(region)



static func barcos_carga(motor: MotorTurno) -> int:
	## Ítem 61: cuántos barcos cargados zarpan (0 a 3) según cuánto crece la economía sobre lo normal (solo presentación).
	if motor.economia == null or not motor.economia.tiene("crecimiento"):
		return 0
	var sobre := motor.economia.valor("crecimiento") - motor.economia.media("crecimiento")
	return 0 if motor.economia.valor("crecimiento") <= 0.0 else clampi(1 + int(floor(sobre / 1.0)), 1, 3)


static func llegadas_transporte(motor: MotorTurno) -> Array:
	## Ítem 61: [región, "bus" o "tren"] de las obras terminadas al cerrar la semana anterior cuya familia trae un vehículo (la misma
	## tabla que el sonido de llegada de la ceremonia): un corredor, terminal o flota de buses trae un bus; un Metro, tranvía o tren, un
	## tren. Teleférico, ascensor, barcaza, ciclovía, puentes y el resto no traen ninguno.
	var res: Array = []
	var vistas: Dictionary = {}
	for o in ObrasVista.inauguradas(motor):
		var r := String(o.get("region", ""))
		var v := String(LLEGADA.get(FamiliaObra.para_mostrar(o, motor), ""))
		if r != "" and v != "" and not vistas.has(r):
			vistas[r] = true
			res.append([r, v])
	return res
