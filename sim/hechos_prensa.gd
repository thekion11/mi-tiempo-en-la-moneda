class_name HechosPrensa
extends RefCounted
## Hechos de la semana para la prensa (MotorPrensa): lee el registro de acciones de gobierno desde el cursor y los convierte en hechos
## {tipo, ref, cat, cifra} con el nombre legible de lo que pasó (título de la carta o del evento, ministerio, obra, país, partido). Un hecho
## por tipo y referencia; de las cartas jugadas queda la más cara (las leyes llegan aparte, al votarse). Cuenta además las cartas jugadas
## por categoría (las encuestas por tema las leen). Solo lectura del estado: no consume azar ni cambia nada.

const _NADA := {}
const _TIPOS := {"carta": true, "votacion": true, "presentar": true, "veto": true, "escandalo_ministro": true, "renuncia": true, "remocion_ministro": true,
	"coalicion_ruptura": true, "evento": true, "decision": true, "voceria": true, "red_social": true, "obra_terminada": true, "visita_estado": true,
	"impuestos": true, "bala": true, "delegacion_anulada": true, "cadena_nacional": true, "tendencia_viral": true, "tratado_cierre": true,
	"movilizacion": true, "caso_corrupcion": true, "faccion": true, "banco_central": true, "gira": true, "rival_reaccion": true, "foco": true,
	"noche": true}  # acciones que pueden ser noticia (las demás se saltan)


static func con_prensa(e: EstadoSimulacion, detalle: Dictionary, prensa: String, ref: String) -> Dictionary:
	## El detalle de una acción con su tipo de hecho y su titular corto («prensa» y «ref», que leen leer() y el núcleo C++). Una partida
	## empezada antes del contenido de la versión 24 (ReglasGuardado.CONTENIDO) lo registra como entonces, sin ellos: así se rehace igual.
	if ReglasGuardado.rige(e, ReglasGuardado.CONTENIDO):
		detalle.merge({"prensa": prensa, "ref": ref})
	return detalle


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
	var carta_top: Dictionary = {}
	var costo_top := -1
	var umbral := float(m.catalogo_leyes["prensa"]["umbral_evento"])
	for i in range(maxi(0, desde), reg.size()):
		var a: Dictionary = reg[i]
		var tipo: String = a["tipo"]
		if not _TIPOS.has(tipo) or a["etapa"] != "gobierno":
			continue
		var d: Dictionary = a["detalle"]
		var h: Dictionary = _NADA  # sin armar un diccionario por acción: cada caso que da noticia asigna uno nuevo
		match tipo:
			"carta":
				var cc: Dictionary = m._cartas_por_id.get(d["id"], _NADA)
				var cat: String = cc.get("categoria", "")
				cats[cat] = int(cats.get(cat, 0)) + 1
				if int(d["costo"]) > costo_top:
					costo_top = int(d["costo"])
					carta_top = cc
			"votacion":
				var cv: Dictionary = m._cartas_por_id.get(d["carta"], _NADA)
				h = _hecho("ley_aprobada" if d["aprobada"] else "ley_rechazada", cv.get("titulo", ""), cv.get("categoria", ""))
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
					if not evt.is_empty() and evt.get("votacion") == null and not bool(evt.get("memoria", false)):  # un aviso de memoria no es nota de prensa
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
			"tendencia_viral":  # la tendencia del día que se volvió viral (sim/tendencia_redes.gd)
				h = _hecho("viral", String(d["ref"]))
			"tratado_cierre":  # tratado con un vecino ratificado o rechazado por el Congreso (sim/tratados_exterior.gd)
				if String(d["resultado"]) != "fracaso":
					h = _hecho("ley_aprobada" if String(d["resultado"]) == "vigente" else "ley_rechazada", String(m.catalogo_leyes["exterior"]["textos"]["tratados"].get(String(d["id"]), _NADA).get("nombre", "")), "politica")
			"movilizacion", "caso_corrupcion", "faccion", "banco_central", "gira", "rival_reaccion", "foco", "noche":  # gremios, casos, facciones, Banco Central (r16), giras,
				# el rival, el foco de la semana y las secuelas de la noche (punto 21, 29-dic): el módulo deja el tipo de hecho y el titular corto
				if d.has("prensa") and (m.catalogo_leyes["prensa"]["hechos"] as Dictionary).has(String(d["prensa"])):
					h = _hecho(String(d["prensa"]), String(d["ref"]))
			"cadena_nacional":  # si existe la cadena nacional (otro módulo), también es noticia
				h = _hecho("cadena_nacional", "@cadena_nacional")
		if not h.is_empty() and String(h["ref"]) != "":
			var clave := String(h["tipo"]) + "|" + String(h["ref"])
			if not vistos.has(clave):
				vistos[clave] = true
				res.append(h)
	if not carta_top.is_empty():  # de las cartas jugadas queda la más cara (el título se busca una vez)
		res.append(_hecho("carta", String(carta_top["titulo"]), String(carta_top["categoria"])))
	return res


static func _ministro(m: MotorTurno, id: String) -> String:
	var mi: Dictionary = m.catalogo_ministros.get(id, _NADA)
	return String(mi.get("alias", mi.get("cartera", "")))


static func _mocion(m: MotorTurno, id: String) -> String:
	for mo in m.catalogo_leyes.get("veto", _NADA).get("mociones", []):
		if String(mo["id"]) == id:
			return String(mo["titulo"])
	return ""
