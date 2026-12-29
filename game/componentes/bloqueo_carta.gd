class_name BloqueoCarta
extends RefCounted
## Estado de disponibilidad de una carta: "" si está disponible o el motivo de bloqueo (gabinete, año, evento, fiscal_min, meta).

const NOMBRES := {"politica": "Política", "educacion": "Educación", "energia": "Energía", "medioambiente": "Medio ambiente",
	"descentralizacion": "Descentralización", "economia": "Economía", "comite": "Comité", "transportes": "Transportes",
	"estado": "Estado", "oposicion": "Oposición"}


static func nombre_cat(cat: String) -> String:
	return Idioma.t(String(NOMBRES.get(cat, cat.capitalize())))


static func motivo(motor: MotorTurno, carta: Dictionary) -> String:
	## Texto del bloqueo; la regla vive en motor.gabinete.bloqueo (sim), aquí solo se redacta.
	var b := motor.gabinete.bloqueo(carta)
	if b.is_empty():
		return ""
	var v: Variant = b["valor"]
	match String(b["codigo"]):
		"gabinete": return Idioma.t("Falta un ministro de %s en el gabinete") % nombre_cat(String(v))
		"etapa": return Idioma.t("Solo disponible en %s") % (Idioma.t("la oposición") if String(v) == "oposicion" else Idioma.t("el gobierno"))
		"anio_desde": return Idioma.t("Disponible desde el año %d de gobierno") % int(v)
		"anio_hasta": return Idioma.t("Solo existía hasta el año %d de gobierno") % int(v)
		"evento": return Idioma.t("Se activa con un evento (%s)") % String(v)
		"fiscal": return Idioma.t("Requiere caja fiscal de %d o más") % roundi(float(v))
		_:
			var meta: Dictionary = motor.movimientos.metas.get(String(v), {})
			return Idioma.t("Se desbloquea con la meta «%s»") % String(meta.get("nombre", v))


static func bloqueadas(motor: MotorTurno, maximo: int = -1) -> Array[Dictionary]:
	## Cartas del catálogo que hoy no están disponibles, con su motivo (las primeras `maximo`; -1 = todas).
	## gabinete.disponible es la misma regla que bloqueo sin armar diccionarios: solo se redacta el motivo de las bloqueadas.
	var res: Array[Dictionary] = []
	motor.gabinete.abrir_contexto()
	for c in motor.catalogo_cartas:
		if maximo >= 0 and res.size() >= maximo:
			break
		if motor.gabinete.disponible(c) or motor.estado.cartas_ejecutadas.has(String(c["id"])):
			continue
		var mot := motivo(motor, c)
		if mot != "":
			res.append({"carta": c, "motivo": mot})
	motor.gabinete.cerrar_contexto()
	return res
