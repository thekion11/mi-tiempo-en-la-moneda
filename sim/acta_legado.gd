class_name ActaLegado
extends RefCounted
## §R15, «El Chile que dejaste» (dueño, 23-dic-2026: «legado debe ser mas importante» y «dale con las 5 ideas»): al cerrar un gobierno
## queda un acta de lo que dejaste: tus obras (terminadas y en curso, con su región), la deuda con que lo tomaste y con que lo entregas,
## las leyes que aprobaste, las reformas que siguen vigentes, los actores que quedaron como aliados o enemigos y la aprobación de cada
## región. La pantalla final la muestra (mapa y cifras) y tu próximo gobierno la hereda (LegadoGobierno.al_asumir: obras recordadas y la
## memoria de aliados y enemigos).
##
## Datos guardados (los lee también la idea «Expresidente»): estado.extra["actas_legado"] = Array de actas, una por gobierno cerrado
## (mandato completo o caída; una derrota electoral no deja acta), en orden:
##   {ciclo, resultado ("fin_mandato" | "crisis"), tramo (id de legado_carrera: recordado | correcto | sin_huella | caido), puntaje,
##    sello (id de legado_gobierno › sellos elegido para el gobierno siguiente, o el de defecto), obras: [{nombre, region}],
##    obras_en_curso: [{nombre, region, avance (0..1)}], deuda_inicio y deuda_fin (% del PIB; -1 sin economía), leyes: [ids de carta],
##    reformas: [ids vigentes], aliados y enemigos: [{id, nombre, relacion}] (hasta legado_gobierno › memoria_actores.max de cada uno),
##    regiones: {id: aprobación final}, informe: el informe del legado de BitacoraLegado.informe (índices con su valor al asumir y al
##    entregar, su serie y lo que más los movió; leyes por herencia económica, social, cultural e institucional; visión del gobierno),
##    ruta (solo si elegiste camino en la hoja de ruta, §HR): {camino, pasos hechos, completo}}.
## Se escribe al seguir la carrera (MotorMandato.continuar_carrera y continuar_segundo_mandato), que es una entrada del guardado: el replay
## la vuelve a escribir igual. Solo lee el estado; no cambia nada más.


static func armar(m: MotorTurno) -> Dictionary:
	## Acta del gobierno que está cerrando (etapa fin_mandato o crisis). {} en cualquier otra etapa.
	var e := m.estado
	if not (e.etapa in ["fin_mandato", "crisis"]):
		return {}
	var lc: Dictionary = m.catalogo_leyes["legado_carrera"]
	var puntaje := int(e.resultado_final.get("puntaje", m.calcular_puntaje()))
	var tramo := LegadoCarrera.tramo({"resultado": e.etapa, "puntaje": puntaje}, lc)
	var obras: Array = []
	for i in range(int(e.extra.get("obras_base", 0)), e.obras_terminadas.size()):  # las del periodo: las de antes ya están en otra acta
		var o: Dictionary = e.obras_terminadas[i]
		obras.append({"nombre": String(o.get("nombre", "")), "region": String(o.get("region", ""))})
	var en_curso: Array = []
	for o in e.obras_en_curso:
		en_curso.append({"nombre": String(o.get("nombre", "")), "region": String(o.get("region", "")), "avance": float(o["dias_avanzados"]) / maxf(1.0, float(o["dias_totales"]))})
	var ac := _actores(m)
	var acta := {"ciclo": e.ciclo, "resultado": e.etapa, "tramo": String(tramo.get("id", "")), "puntaje": puntaje,
			"sello": LegadoGobierno.sello_de(e, e.ciclo, m.catalogo_leyes), "obras": obras, "obras_en_curso": en_curso,
			"deuda_inicio": float(e.extra.get("deuda_al_asumir", -1.0)), "deuda_fin": m.economia.valor("deuda") if m.economia.tiene("deuda") else -1.0,
			"leyes": Array(Desenlaces.leyes_del_periodo(m)), "reformas": (e.extra.get("inst", {}) as Dictionary).get("vigentes", {}).keys(),
			"aliados": ac[0], "enemigos": ac[1], "regiones": e.aprobacion_regional.duplicate(), "informe": BitacoraLegado.informe(m)}
	var ruta := _ruta(m)
	if not ruta.is_empty():
		acta["ruta"] = ruta
	return acta


static func _ruta(m: MotorTurno) -> Dictionary:
	## §HR: el camino de la hoja de ruta que elegiste en este gobierno ({} si no elegiste ninguno; así el acta de quien no la usa no cambia).
	var hr: HojaDeRuta = m.mod.ruta if m.mod != null else null
	if hr == null or not hr.hay() or hr.camino() == "":
		return {}
	var ids: Array = hr.pasos_de(hr.camino())
	var hechos: Array = hr.hechos()
	var n := 0
	for id in ids:
		if hechos.has(id):
			n += 1
	return {"camino": hr.camino(), "pasos": n, "completo": not ids.is_empty() and hechos.has(ids[ids.size() - 1])}


static func _actores(m: MotorTurno) -> Array:
	## [aliados, enemigos]: actores con relación ≥ umbral_aliado o ≤ umbral_hostil (actores › consecuencias), los más marcados primero.
	var cfg: Dictionary = m.catalogo_leyes["legado_gobierno"]["memoria_actores"]
	var con: Dictionary = m.catalogo_leyes["actores"]["consecuencias"]
	var maximo := int(cfg["max"])
	var aliados: Array = []
	var enemigos: Array = []
	var lista: Array = m.eventos.relaciones_memo()  # de mayor a menor relación
	for a in lista:
		if float(a["relacion"]) >= float(con["umbral_aliado"]) and aliados.size() < maximo:
			aliados.append({"id": String(a["id"]), "nombre": String(a["nombre"]), "relacion": float(a["relacion"])})
	for i in range(lista.size() - 1, -1, -1):
		var a: Dictionary = lista[i]
		if float(a["relacion"]) <= float(con["umbral_hostil"]) and enemigos.size() < maximo:
			enemigos.append({"id": String(a["id"]), "nombre": String(a["nombre"]), "relacion": float(a["relacion"])})
	return [aliados, enemigos]


static func guardar(m: MotorTurno) -> void:
	## Anota el acta del gobierno que se cierra (si es un gobierno) en estado.extra.actas_legado. Lo llama MotorMandato al seguir la carrera.
	var acta := armar(m)
	m.estado.extra.erase("legado_activo")  # lo heredado del gobierno anterior vale solo en el gobierno que se cierra
	if acta.is_empty() or String(acta["tramo"]) == "":
		return
	(m.estado.extra.get_or_add("actas_legado", []) as Array).append(acta)


static func ultima(estado: EstadoSimulacion) -> Dictionary:
	## Acta del último gobierno cerrado de la carrera ({} si no hay).
	var actas: Array = estado.extra.get("actas_legado", [])
	return actas[actas.size() - 1] if not actas.is_empty() else {}


static func obras_por_region(acta: Dictionary) -> Dictionary:
	## {región: obras terminadas} de un acta (para el mapa y las obras recordadas).
	var res := {}
	for o in acta.get("obras", []):
		var r := String(o["region"])
		if r != "":
			res[r] = int(res.get(r, 0)) + 1
	return res
