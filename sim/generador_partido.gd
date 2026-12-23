class_name GeneradorPartido
extends RefCounted
## Test ideológico -> partido propio. Fórmulas de la Enmienda de Cierre, sección 2.


static func calcular_ejes(respuestas: Array) -> Vector2:
	## Ejes ideológicos (económico, institucional) a partir de las respuestas del test.
	var eco: float = 0.0
	var inst: float = 0.0
	for resp in respuestas:
		eco += float(resp.get("delta_eco", 0.0))
		inst += float(resp.get("delta_inst", 0.0))
	return Vector2(clampf(eco, -1.0, 1.0), clampf(inst, -1.0, 1.0))


static func perfil_para(eco: float, inst: float, catalogo: Dictionary) -> String:
	## Perfil 2D mostrado en vivo en la franja crema. Primer perfil que calza; si ninguno, arquetipo por eje económico.
	for p in catalogo.get("perfiles", []):
		if eco >= float(p["eco_min"]) and eco <= float(p["eco_max"]) \
				and inst >= float(p["inst_min"]) and inst <= float(p["inst_max"]):
			return String(p["nombre"])
	return arquetipo_para(eco, catalogo)


static func arquetipo_para(eco: float, catalogo: Dictionary) -> String:
	## Arquetipo de partido (texto del catálogo de ideología) para un eje económico dado.
	var nombre := "Coalición Reformista"
	for arq in catalogo.get("arquetipos", []):
		if eco >= float(arq["eco_min"]) and eco <= float(arq["eco_max"]):
			nombre = String(arq["nombre"])
			break
	return nombre


static var _escanos: Dictionary = {}


static func escanos_para(eco: float, inst: float) -> int:
	## Escaños propios según la distancia al centro; los números viven en data/ideologia.json › escanos.
	if _escanos.is_empty():
		_escanos = Datos.leer_json("res://data/ideologia.json")["escanos"]
	return clampi(roundi(float(_escanos["base"]) - float(_escanos["pendiente"]) * sqrt(eco * eco + inst * inst)), int(_escanos["min"]), int(_escanos["max"]))


static func construir_partido_afiliado(afiliacion: String, base: Dictionary, nombre: String, sigla: String, region_bastion: String,
		respuestas: Array[Dictionary], catalogo_ideologia: Dictionary, cfg: Dictionary, tope_senado: int = 0) -> Dictionary:
	## Partido según la afiliación (PR-01): propio, independiente o existente (base = partido de data/coalicion.json). Todo número viene de cfg (leyes.json "afiliacion").
	## `tope_senado` (> 0): los escaños propios no pasan del Senado de la partida (un escenario con un Senado de la época, §FD).
	var op: Dictionary = cfg["opciones"][afiliacion]
	var p := construir_partido(nombre, sigla, region_bastion, respuestas, catalogo_ideologia)
	if afiliacion == "existente":
		var ide: Dictionary = base["ideologia"]
		var peso := float(op["peso_postura"])
		var ejes := calcular_ejes(respuestas)
		p["eje_eco"] = clampf(float(ide["eco"]) + peso * ejes.x, -1.0, 1.0)
		p["eje_inst"] = clampf(float(ide["inst"]) + peso * ejes.y, -1.0, 1.0)
		p["arquetipo"] = arquetipo_para(p["eje_eco"], catalogo_ideologia)
		p["perfil"] = perfil_para(p["eje_eco"], p["eje_inst"], catalogo_ideologia)
		p["escanos_propios"] = escanos_existente(base, op, tope_senado)
		p["partido_base"] = String(base["id"])
	elif op.has("escanos_fijos"):  # bug 3 y punto 102 (decisiones del usuario del 4-dic-2026): partido recién fundado e independiente parten sin escaños propios
		p["escanos_propios"] = maxi(0, int(op["escanos_fijos"]))
	var ind: Dictionary = p["indicadores_iniciales"]
	ind["aprobacion"] = clampf(float(ind["aprobacion"]) + float(op["aprobacion"]), 0.0, 100.0)
	ind["cohesion"] = clampf(float(ind["cohesion"]) + float(op["cohesion"]), 0.0, 100.0)
	p["afiliacion"] = afiliacion
	return p


static func escanos_existente(base: Dictionary, op: Dictionary, tope_senado: int = 0) -> int:
	## Escaños propios de quien entra a un partido: su bancada del Senado por escanos_mult (al menos escanos_min) y, con `tope_senado` > 0,
	## nunca más que el Senado (un partido de 14 senadores de un Senado de 20 no hereda 28; en una partida normal no topa: 22 de 50).
	var n := maxi(int(op["escanos_min"]), roundi(float(base.get("escanos_senado", 0)) * float(op["escanos_mult"])))
	return mini(n, tope_senado) if tope_senado > 0 else n


static func con_tope_senado(partido: Dictionary, total_senadores: int) -> Dictionary:
	## El partido con sus escaños propios topados en el Senado de la partida (copia solo si cambia: una partida normal recibe el mismo).
	## La usa Partida.crear con el Senado del escenario, así un guardado anterior al tope también cabe.
	if total_senadores <= 0 or not (partido.get("escanos_propios") is float or partido.get("escanos_propios") is int) or float(partido["escanos_propios"]) <= float(total_senadores):
		return partido
	var p := partido.duplicate()
	p["escanos_propios"] = total_senadores
	return p


static func aplicar_habilidad(partido: Dictionary, habilidad: String, color: String, cfg: Dictionary) -> void:
	## PR-16/PR-15: la habilidad suma a los indicadores iniciales (datos en leyes.json «habilidades»); el color es solo apariencia (debe estar en la paleta).
	var op: Dictionary = cfg["opciones"].get(habilidad, cfg["opciones"][cfg["defecto"]])
	var ind: Dictionary = partido["indicadores_iniciales"]
	for k in ["aprobacion", "capital", "cohesion", "fiscal"]:
		if op.has(k):
			ind[k] = clampf(float(ind[k]) + float(op[k]), 0.0, 100.0)
	partido["habilidad"] = habilidad if cfg["opciones"].has(habilidad) else String(cfg["defecto"])
	partido["color_emblema"] = color if (cfg["colores"] as Array).has(color) else String(cfg["colores"][0])


static func aplicar_personalizacion(partido: Dictionary, simbolo: String, lema: String, base_social: String, cfg: Dictionary) -> void:
	## §CU: símbolo y lema del partido (solo apariencia; el lema se limpia y se acorta) y base social, que suma a los indicadores iniciales
	## (datos en leyes.json › personalizacion_partido). Un valor que no está en los datos cae en el primero o en el defecto.
	var ids: Array = (cfg["simbolos"] as Array).map(func(s: Dictionary) -> String: return String(s["id"]))
	partido["simbolo"] = simbolo if ids.has(simbolo) else String(ids[0])
	var limpio := MotorCartas.limpiar_nombre(lema, int(cfg["largo_lema"]))
	partido["lema"] = limpio if limpio != "" else String(cfg["lemas"][0])
	var bases: Dictionary = cfg["bases"]["opciones"]
	var b := base_social if bases.has(base_social) else String(cfg["bases"]["defecto"])
	partido["base_social"] = b
	var ind: Dictionary = partido["indicadores_iniciales"]
	for k in ["aprobacion", "capital", "cohesion", "fiscal"]:
		if (bases[b] as Dictionary).has(k):
			ind[k] = clampf(float(ind[k]) + float(bases[b][k]), 0.0, 100.0)


static func construir_partido(
		nombre: String,
		sigla: String,
		region_bastion: String,
		respuestas: Array[Dictionary],
		catalogo_ideologia: Dictionary
) -> Dictionary:
	## Arma el diccionario del partido del jugador (ejes, perfil, escaños, indicadores iniciales) desde su nombre, región y respuestas.
	var ejes := calcular_ejes(respuestas)
	var eco: float = ejes.x
	var inst: float = ejes.y
	var distancia := sqrt(eco * eco + inst * inst)

	var f: Dictionary = catalogo_ideologia["inicio"]  # fórmulas en data/ideologia.json
	var cohesion_ini := float(roundi(float(f["cohesion"]["base"]) + float(f["cohesion"]["k"]) * distancia))
	var fiscal_ini := float(roundi(float(f["fiscal"]["base"]) + float(f["fiscal"]["k"]) * eco))
	var capital_ini := float(roundi(float(f["capital"]["base"]) + float(f["capital"]["k"]) * inst))
	var fa: Dictionary = f["aprobacion"]
	var aprobacion_ini := clampf(float(fa["base"]) + float(fa["k"]) * (1.0 - distancia * float(fa["atenuacion_distancia"])), float(fa["min"]), float(fa["max"]))

	return {
		"nombre": nombre.strip_edges(),
		"sigla": sigla.strip_edges().to_upper(),
		"region_bastion": region_bastion,
		"eje_eco": eco,
		"eje_inst": inst,
		"arquetipo": arquetipo_para(eco, catalogo_ideologia),
		"perfil": perfil_para(eco, inst, catalogo_ideologia),
		"escanos_propios": escanos_para(eco, inst),
		"indicadores_iniciales": {
			"aprobacion": aprobacion_ini,
			"capital": capital_ini,
			"cohesion": cohesion_ini,
			"fiscal": fiscal_ini,
			"riesgo_ejecucion": float(f["riesgo_ejecucion"]),
			"viviendas_anio": float(f["viviendas_anio"])
		}
	}
