class_name RegistroLeyes
extends RefCounted
## §FB (#96, #100, #112 y #113, prueba del 3-dic): lecturas del Congreso que se derivan del estado, sin estado nuevo ni azar.
## «Mis leyes» (las leyes que aprobó el jugador, numeradas en orden con números ficticios), los proyectos que cayeron con su
## razón (del registro de acciones, que no entra al guardado y se rehace al reproducirlo), la espera tras un rechazo (Art. 68 CPR
## en la cámara de origen) y las presidencias ficticias de cada cámara. Todo es solo lectura.

const RAZONES := {"origen": "rechazado en general en la cámara de origen (Art. 68: un año de espera)", "revisora": "rechazado en la cámara revisora",
		"comision_mixta": "rechazado tras la comisión mixta", "tc": "lo derribó el Tribunal Constitucional", "plebiscito": "lo rechazó la ciudadanía en un plebiscito", "retirada": "lo retiraste antes de que terminara de votarse", "": "rechazado en el Congreso"}
const ETAPA_RAZON := {"primer_tramite": "origen", "segundo_tramite": "revisora", "comision_mixta": "comision_mixta", "tc": "tc", "plebiscito": "plebiscito"}


static func es_ley(motor: MotorTurno, carta_id: String) -> bool:
	## true si la carta es un proyecto de ley que se vota en el Congreso (el decreto supremo no es ley: no lleva número).
	var c: Dictionary = motor._cartas_por_id.get(carta_id, {})
	var ley: Variant = (c.get("requisitos", {}) as Dictionary).get("ley", null)
	return ley != null and bool(motor.legal.tipo(String(ley)).get("requiere_votacion", true))


static func numero_texto(n: int) -> String:
	## «21.858»: el número de ley con punto de miles, como en el Diario Oficial.
	return "%d.%03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)


static func aprobadas(motor: MotorTurno) -> Array[Dictionary]:
	## «Mis leyes» (#113): leyes aprobadas en la partida, en orden de aprobación: [{carta_id, titulo, numero, rotulo, turno}]. El número es
	## ficticio y correlativo desde `congreso › numeracion_leyes › ultimo_numero_real` + 1 (rotulado «(ficticio)»).
	var base := int(motor.catalogo_leyes["congreso"]["numeracion_leyes"]["ultimo_numero_real"])
	var res: Array[Dictionary] = []
	for a in motor.estado.registro_acciones:
		if String(a["tipo"]) != "votacion" or not bool(a["detalle"].get("aprobada", false)):
			continue
		var cid := String(a["detalle"].get("carta", ""))
		if not es_ley(motor, cid):
			continue
		var n := base + res.size() + 1
		res.append({"carta_id": cid, "titulo": String(motor._cartas_por_id[cid]["titulo"]), "numero": n,
				"rotulo": "Ley N° %s (ficticio)" % numero_texto(n), "turno": int(a["turno"])})
	return res


static func caidas(motor: MotorTurno) -> Array[Dictionary]:
	## Proyectos que cayeron (#96), en orden: [{carta_id, titulo, razon, texto, turno, semanas_espera}]. La razón sale del registro: la etapa
	## en que cayó (agenda) o la que anota MotorCartas al votar un proyecto de la mano; `semanas_espera` es lo que falta para volver a presentarlo.
	var res: Array[Dictionary] = []
	for a in motor.estado.registro_acciones:
		var d: Dictionary = a["detalle"]
		var retirada := String(a["tipo"]) == "ley_retirada" or (String(a["tipo"]) == "tabla" and String(d.get("accion", "")) == "retirar")
		if not retirada and (String(a["tipo"]) != "votacion" or bool(d.get("aprobada", true))):
			continue
		var cid := String(d.get("carta", ""))
		if not es_ley(motor, cid):
			continue
		var razon := "retirada" if retirada else String(d.get("razon", ETAPA_RAZON.get(String(d.get("etapa", "")), "")))
		if retirada and not res.is_empty() and String(res[-1]["carta_id"]) == cid and String(res[-1]["razon"]) == "retirada" and int(res[-1]["turno"]) == int(a["turno"]):
			continue  # la misma semana la retiraste tú y la movilización: es una sola vez
		for previa in res:  # la espera vale para la última caída de cada proyecto
			if String(previa["carta_id"]) == cid:
				previa["semanas_espera"] = 0
		res.append({"carta_id": cid, "titulo": String(motor._cartas_por_id[cid]["titulo"]), "razon": razon, "texto": String(RAZONES.get(razon, RAZONES[""])),
				"turno": int(a["turno"]), "semanas_espera": semanas_espera(motor, cid)})
	return res


static func semanas_espera(motor: MotorTurno, carta_id: String) -> int:
	## Semanas que faltan para poder presentar de nuevo una ley rechazada (0 si ya se puede): Art. 68 (52) o la espera corta.
	return maxi(0, int(motor.estado.agenda_rechazos.get(carta_id, 0)) - motor.eventos.semana_abs())


static func aviso_espera(motor: MotorTurno, carta_id: String) -> String:
	## «Puedes volver a presentarla en N semanas» para una ley rechazada que todavía espera; vacío si no espera.
	var n := semanas_espera(motor, carta_id)
	if n <= 0 or not es_ley(motor, carta_id):
		return ""
	return "Puedes volver a presentarla en %d %s" % [n, "semana" if n == 1 else "semanas"]


static func presidentes(motor: MotorTurno) -> Dictionary:
	## Presidencias ficticias (#100) de la Cámara y del Senado, fijas por partida y gobierno: {camara, senado} ('' si no hay lista).
	var cfg: Dictionary = motor.catalogo_leyes["congreso"].get("presidentes_ficticios", {})
	var e := motor.estado
	var res := {"camara": "", "senado": ""}
	for k in res.keys():
		var lista: Array = cfg.get(k, [])
		if not lista.is_empty():
			res[k] = String(lista[posmod((e.semilla if k == "camara" else 3 * e.semilla) + e.ciclo, lista.size())])
	return res
