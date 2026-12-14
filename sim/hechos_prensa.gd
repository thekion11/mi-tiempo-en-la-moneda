class_name HechosPrensa
extends RefCounted
## Hechos de la semana para la prensa (MotorPrensa): lee el registro de acciones de gobierno desde el cursor y los convierte en hechos
## {tipo, ref, cat, cifra} con el nombre legible de lo que pasó (título de la carta o del evento, ministerio, obra, país, partido). Un hecho
## por tipo y referencia; de las cartas jugadas queda la más cara (las leyes llegan aparte, al votarse). Cuenta además las cartas jugadas
## por categoría (las encuestas por tema las leen). Solo lectura del estado: no consume azar ni cambia nada.

const _NADA := {}


static func _hecho(tipo: String, ref: String = "", cat: String = "", cifra: float = 0.0) -> Dictionary:
	return {"tipo": tipo, "ref": ref, "cat": cat, "cifra": cifra}


static func _titulo_carta(m: MotorTurno, id: String) -> String:
	return String(m._cartas_por_id.get(id, _NADA).get("titulo", ""))


static func _cat_carta(m: MotorTurno, id: String) -> String:
	return String(m._cartas_por_id.get(id, _NADA).get("categoria", ""))


static func _tipo_evento(evt: Dictionary, umbral: float) -> String:
	## Crisis si sus efectos restan aprobación (o capital y cohesión) más allá del umbral; buen evento si suman; neutro en otro caso.
	var suma := 0.0
	for ef in evt.get("efectos_base", []):
		if String(ef.get("ind", "")) in ["aprobacion", "cohesion", "capital"]:
			suma += float(ef.get("delta", 0.0))
	if suma <= -umbral:
		return "crisis"
	if suma >= umbral:
		return "evento_bueno"
	return "evento"


static func leer(m: MotorTurno, desde: int, cats: Dictionary) -> Array[Dictionary]:
	## Hechos de las acciones de gobierno del registro desde `desde`. `cats` recibe {categoría: cartas jugadas}. Los hechos sin nombre
	## propio llevan como referencia una clave «@…» que TextosPrensa cambia por su texto (data/prensa.json › refs).
	var res: Array[Dictionary] = []
	var vistos := {}
	var reg := m.estado.registro_acciones
	var carta_top := {}
	var costo_top := -1
	var umbral := float(m.catalogo_leyes["prensa"]["umbral_evento"])
	for i in range(maxi(0, desde), reg.size()):
		var a: Dictionary = reg[i]
		if String(a["etapa"]) != "gobierno":
			continue
		var d: Dictionary = a["detalle"]
		var h := {}
		match String(a["tipo"]):
			"carta":
				var cat := _cat_carta(m, String(d["id"]))
				cats[cat] = int(cats.get(cat, 0)) + 1
				if int(d.get("costo", 0)) > costo_top:
					costo_top = int(d.get("costo", 0))
					carta_top = _hecho("carta", _titulo_carta(m, String(d["id"])), cat)
			"votacion":
				var cid := String(d["carta"])
				h = _hecho("ley_aprobada" if bool(d["aprobada"]) else "ley_rechazada", _titulo_carta(m, cid), _cat_carta(m, cid))
			"presentar":
				h = _hecho("proyecto", _titulo_carta(m, String(d["id"])), _cat_carta(m, String(d["id"])))
			"veto":
				if String(d.get("resultado", "")) in ["vetada", "insistida"]:
					h = _hecho("veto", _mocion(m, String(d["mocion"])))
			"escandalo_ministro":
				h = _hecho("escandalo", String(m.catalogo_ministros.get(String(d["ministro"]), _NADA).get("cartera", "")))
			"renuncia":
				h = _hecho("renuncia", _ministro(m, String(d.get("nuevo", ""))))
			"remocion_ministro":
				h = _hecho("renuncia", _ministro(m, String(d.get("entra", ""))))
			"coalicion_ruptura":
				h = _hecho("ruptura_coalicion", String(m.coalicion.partidos.get(String(d["id"]), _NADA).get("nombre", "")))
			"evento":
				if bool(d.get("aplicado", true)):
					var evt: Dictionary = m.eventos._por_id.get(String(d["id"]), _NADA)
					if not evt.is_empty() and evt.get("votacion") == null:
						h = _hecho(_tipo_evento(evt, umbral), String(evt.get("titulo", "")))
			"decision":
				if bool(d.get("mal", false)):
					h = _hecho("respuesta_fallida", String(m.eventos._por_id.get(String(d["evento"]), _NADA).get("titulo", "")))
			"voceria":
				if bool(d.get("mal", false)):
					h = _hecho("traspie", "@traspie_voceria")
			"red_social":
				if bool(d.get("mal", false)):
					h = _hecho("traspie", "@traspie_redes")
			"obra_terminada":
				h = _hecho("obra_terminada", String(d.get("nombre", "")))
			"visita_estado":
				h = _hecho("visita_exito" if bool(d.get("exito", false)) else "visita_fracaso", String(m.mod.mundo.pais(String(d["pais"])).get("nombre", "")))
			"impuestos":
				h = _hecho("impuestos_sube" if int(d.get("dir", 0)) > 0 else "impuestos_baja", "@impuestos")
			"bala":
				h = _hecho("bala", "@bala")
			"delegacion_anulada":
				h = _hecho("delegacion_fallida", _ministro(m, String(d["ministro"])))
			"cadena_nacional":  # si existe la cadena nacional (otro módulo), también es noticia
				h = _hecho("cadena_nacional", "@cadena_nacional")
		if not h.is_empty() and String(h["ref"]) != "":
			var clave := String(h["tipo"]) + "|" + String(h["ref"])
			if not vistos.has(clave):
				vistos[clave] = true
				res.append(h)
	if not carta_top.is_empty() and String(carta_top["ref"]) != "":
		res.append(carta_top)
	return res


static func _ministro(m: MotorTurno, id: String) -> String:
	var mi: Dictionary = m.catalogo_ministros.get(id, _NADA)
	return String(mi.get("alias", mi.get("cartera", "")))


static func _mocion(m: MotorTurno, id: String) -> String:
	for mo in m.catalogo_leyes.get("veto", _NADA).get("mociones", []):
		if String(mo["id"]) == id:
			return String(mo["titulo"])
	return ""
