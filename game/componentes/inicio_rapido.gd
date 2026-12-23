class_name InicioRapido
extends RefCounted
## R2-interfaz (23-dic-2026, evaluación de la interfaz: «Tutorial e incorporación» 58): «Saltar al gobierno». Para quien quiere gobernar en el
## minuto 2, una partida con un partido por defecto que empieza el 11 de marzo de 2026, en la semana 1 de gobierno, con el gabinete por
## confirmar (relleno automático). Usa solo lo que ya existe: el escenario de muestra «Chile 2025 tal cual» con «inicio»: «gobierno»
## (InicioEscenario, §FD) y el mismo partido de la partida rápida. La partida normal (afiliación, previa y campaña) no cambia.
## Solo presentación: el escenario viaja en el partido, así que el guardado y el replay son los de siempre.

const ESCENARIO := "res://data/escenarios/chile_2025.json"


static func partido_defecto(datos: Dictionary) -> Dictionary:
	## El partido de la partida rápida sin configuración previa: Movimiento Cívico Austral, de centro, con base en la Metropolitana.
	var resp: Array[Dictionary] = []
	for q in datos["ideologia"]["preguntas"]:
		resp.append(q["opciones"][1])
	var base := GeneradorPartido.construir_partido_afiliado("propio", {}, Idioma.t("Movimiento Cívico Austral"), Idioma.t("MCA"), "metropolitana", resp, datos["ideologia"], datos["leyes"]["afiliacion"])
	GeneradorPartido.aplicar_habilidad(base, String(datos["leyes"]["habilidades"]["defecto"]), String(datos["leyes"]["habilidades"]["colores"][0]), datos["leyes"]["habilidades"])
	return base


static func escenario() -> Dictionary:
	## «Chile 2025 tal cual» empezando en el gobierno; vacío si el archivo no está (entonces la partida empieza como siempre).
	var e: Variant = Datos.leer_json(ESCENARIO)
	if not (e is Dictionary):
		return {}
	var esc: Dictionary = (e as Dictionary).duplicate(true)
	esc["inicio"] = "gobierno"
	return esc


static func partido(datos: Dictionary) -> Dictionary:
	## Partido listo para Main._iniciar_campana(…, true): sin afiliación, test, semana del partido ni campaña.
	var p := partido_defecto(datos)
	var esc := escenario()
	if not esc.is_empty():
		p["escenario"] = esc
	return p
