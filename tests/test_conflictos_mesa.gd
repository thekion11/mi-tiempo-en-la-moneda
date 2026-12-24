extends SceneTree
## Conflictos, parte 2 (ronda 14, 22-dic-2026): la mesa de negociación con un gremio movilizado (sim/mesa_gremio.gd; dueño, 16-dic-2026:
## «gremios que se movilizan si una ley los golpea, y negocias o resistes») y la prensa de los conflictos (HechosPrensa lee las claves
## «prensa» y «ref» que dejan Movilizaciones y CasosCorrupcion en el registro). Prueba: negociar congela la escalada y cobra la protesta a
## medio costo; con acuerdo termina con una concesión menor que ceder; si fracasa, sube una fase con aviso y nueva decisión; la
## probabilidad baja con la fase; la marcha, el acuerdo, el caso abierto y el caso sin responsables salen como hechos de prensa; y la
## ruta nativa de la prensa (si está compilada) da lo mismo que GDScript.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO CONFLICTOS MESA: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	_mesa_acuerdo(datos)
	_mesa_fracaso(datos)
	_prob(datos)
	_precedente(datos)
	_prensa(datos)
	_nativo(datos)
	print("test_conflictos_mesa: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _con(sec: Dictionary, cambios: Dictionary) -> Dictionary:
	var c := sec.duplicate(true)
	for ruta in cambios:
		var partes := String(ruta).split("/")
		var d: Dictionary = c
		for i in range(partes.size() - 1):
			d = d[partes[i]]
		d[partes[partes.size() - 1]] = cambios[ruta]
	return c


func _sec(m: MotorTurno, sec: String, cambios: Dictionary) -> void:
	m.catalogo_leyes = m.catalogo_leyes.duplicate()
	m.catalogo_leyes[sec] = _con(m.catalogo_leyes[sec], cambios)


func _abrir_mov(datos: Dictionary, semilla: int, carta: String, extra: Dictionary = {}) -> MotorTurno:
	## Gobierno con una movilización abierta por `carta` (aprobada la semana pasada) y sin casos por sorteo.
	var m := AyudaV2.gobierno(datos, semilla)
	_sec(m, "casos_corrupcion", {"prob_semanal/tope": 0.0})
	while m.estado.turno_actual < int(datos["leyes"]["movilizaciones"]["primera_semana"]) + 1:
		m.terminar_turno()
	var cambios := {"prob/aprobada": 1.0, "prob/en_tramite": 1.0, "prob/tope": 1.0}
	cambios.merge(extra, true)
	_sec(m, "movilizaciones", cambios)
	m.estado.registrar_accion("votacion", {"carta": carta, "aprobada": true})
	m.terminar_turno()
	return m


func _evento(m: MotorTurno, prefijo: String) -> Dictionary:
	for e in m.ultimos_eventos:
		if String(e.get("id", "")).begins_with(prefijo):
			return e
	return {}


func _mesa_acuerdo(datos: Dictionary) -> void:
	var o: Dictionary = datos["leyes"]["movilizaciones"]["opciones"]["negociar"]
	var m := _abrir_mov(datos, 611, "cur_economia_cabotaje", {"opciones/negociar/acuerdo/min": 1.0, "opciones/negociar/acuerdo/max": 1.0})
	var act := m.mod.movil.activa()
	_check(not act.is_empty() and Movilizaciones.OPCIONES[0] == "negociar", "la primera carta es negociar")
	var ev := _evento(m, "mov_")
	_check(not ev.is_empty() and String(ev["opciones"][0]["texto"]) == String(FichasPersonajes.lineas()["movilizaciones"]["opciones"]["negociar"]),
		"el aviso trae la carta de negociar")
	var cap := m.estado.ind("capital")
	var r := m.eventos.decidir(String(act["id"]), Movilizaciones.OPCIONES.find("negociar"))
	_check(bool(r.get("ok", false)) and m.estado.ind("capital") < cap, "sentarse a la mesa cuesta capital")
	act = m.mod.movil.activa()
	_check(int(act.get("mesa", 0)) > 0 and not bool(act["pend"]), "la mesa queda abierta y no hay decisión pendiente")
	var fis := m.estado.ind("fiscal")
	for _i in range(int(o["semanas"]) - 1):
		m.terminar_turno()
		_check(not m.mod.movil.activa().is_empty() and int(m.mod.movil.activa()["fase"]) == 0, "con la mesa abierta la protesta no escala")
	m.terminar_turno()
	_check(m.mod.movil.activa().is_empty(), "con acuerdo la movilización termina")
	var h: Array = m.mod.movil.estado()["hist"]
	_check(not h.is_empty() and String(h[-1]["como"]) == "acuerdo", "terminó por acuerdo")
	_check(not _evento(m, "mov_fin_acuerdo").is_empty(), "aviso del acuerdo")
	_check(m.estado.ind("fiscal") < fis, "el acuerdo tiene una concesión en caja")
	# la concesión del acuerdo es menor que ceder: devuelve una fracción menor de la ley vigente
	var c: Dictionary = datos["leyes"]["movilizaciones"]["opciones"]
	_check(float(o["revertir"]) < float(c["cambiar"]["revertir"]), "el acuerdo devuelve menos de la ley que ceder")
	var fake := {"g": "empresarios", "fase": 0, "ley": "aprobada", "carta": "hac_reforma_tributaria"}
	_check(MesaGremio.efectos_acuerdo(m.mod.movil, fake).size() > (o["acuerdo_efectos"] as Array).size() + 1, "con la ley vigente el acuerdo la suaviza un poco")


func _mesa_fracaso(datos: Dictionary) -> void:
	var o: Dictionary = datos["leyes"]["movilizaciones"]["opciones"]["negociar"]
	var m := _abrir_mov(datos, 621, "cur_economia_cabotaje", {"opciones/negociar/acuerdo/min": 0.0, "opciones/negociar/acuerdo/max": 0.0})
	var act := m.mod.movil.activa()
	m.eventos.decidir(String(act["id"]), Movilizaciones.OPCIONES.find("negociar"))
	for _i in range(int(o["semanas"])):
		m.terminar_turno()
	var a2 := m.mod.movil.activa()
	_check(not a2.is_empty() and int(a2["fase"]) == 1 and bool(a2["pend"]) and int(a2.get("mesa", 0)) == 0,
		"si la mesa fracasa la protesta sube a paro con una decisión nueva (%s)" % str(a2))
	_check(not _evento(m, "mov_fin_mesa_fracasa").is_empty(), "aviso de que la mesa fracasó")
	_check(not _evento(m, "mov_%d_1" % m.eventos.semana_abs()).is_empty(), "y el aviso con decisión de la fase nueva")
	_check(m.estado.registro_acciones.any(func(x: Dictionary) -> bool: return String(x["tipo"]) == "movilizacion" and String(x["detalle"].get("fase", "")) == "mesa_fracasa"),
		"queda registrado el fracaso")


func _prob(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 631)
	var mv := m.mod.movil
	var p0 := MesaGremio.prob_acuerdo(mv, {"g": "camioneros", "fase": 0})
	var p2 := MesaGremio.prob_acuerdo(mv, {"g": "camioneros", "fase": 2})
	_check(p0 > p2, "con el país parado es más difícil acordar (%.2f > %.2f)" % [p0, p2])
	var a: Dictionary = datos["leyes"]["movilizaciones"]["opciones"]["negociar"]["acuerdo"]
	_check(p0 <= float(a["max"]) and p2 >= float(a["min"]), "la probabilidad respeta sus topes")
	var r := mv.riesgo_opcion("negociar", {"g": "camioneros", "fase": 0, "resistidas": 0})
	_check(is_equal_approx(float(r["prob"]), snappedf(1.0 - p0, 0.01)), "el riesgo de negociar es la probabilidad de que fracase")


func _precedente(datos: Dictionary) -> void:
	## Cada bono del gobierno encarece el siguiente y hace más probable que otro gremio salga a la calle.
	var m := _abrir_mov(datos, 661, "cur_economia_cabotaje")
	var mv := m.mod.movil
	var act := mv.activa()
	var f0 := _fiscal(mv.efectos_opcion("compensar", act))
	var p0 := mv.probabilidad("camioneros", true)
	m.eventos.decidir(String(act["id"]), Movilizaciones.OPCIONES.find("compensar"))
	_check(mv.bonos() == 1, "queda contado el bono")
	var f1 := _fiscal(mv.efectos_opcion("compensar", act))
	_check(f1 < f0, "el bono siguiente cuesta más caja (%.2f < %.2f)" % [f1, f0])
	_check(mv.probabilidad("camioneros", true) >= p0, "y es más probable que otro gremio se movilice")
	var tope := int(datos["leyes"]["movilizaciones"]["opciones"]["compensar"]["precedente"]["tope"])
	m.mod.movil._st()["bonos"] = tope + 5
	_check(mv.bonos() == tope, "el precedente tiene tope")
	# los casos muestran su riesgo en las cartas (a priori, sin revelar la culpa)
	var c := AyudaV2.gobierno(datos, 662)
	var act_c := {"min": c.estado.gabinete[0], "origen": "azar"}
	for op in ["defender", "auditoria", "comision", "sacar"]:
		var r := c.mod.casos.riesgo_opcion(op, act_c)
		_check(not r.is_empty() and float(r["prob"]) > 0.0 and float(r["prob"]) < 1.0, "%s muestra su riesgo (%s)" % [op, str(r.get("prob", ""))])


func _fiscal(efs: Array) -> float:
	for ef in efs:
		if String(ef["ind"]) == "fiscal":
			return float(ef["delta"])
	return 0.0


func _hechos(m: MotorTurno) -> Array[Dictionary]:
	var cats := {}
	return HechosPrensa.leer(m, 0, cats)


func _tiene(hs: Array[Dictionary], tipo: String, ref: String) -> bool:
	return hs.any(func(h: Dictionary) -> bool: return String(h["tipo"]) == tipo and String(h["ref"]) == ref)


func _prensa(datos: Dictionary) -> void:
	var m := _abrir_mov(datos, 641, "cur_economia_cabotaje")
	var ref0 := MovilizacionesTextos.ref_prensa("portuarios", 0)
	_check(ref0 != "" and _tiene(_hechos(m), "crisis", ref0), "la marcha portuaria es noticia («%s»)" % ref0)
	m.eventos.decidir(String(m.mod.movil.activa()["id"]), Movilizaciones.OPCIONES.find("compensar"))
	var refa := MovilizacionesTextos.ref_prensa("portuarios", -1)
	_check(refa != "" and _tiene(_hechos(m), "evento_bueno", refa), "el acuerdo con los portuarios es noticia")
	for g in datos["leyes"]["movilizaciones"]["gremios"]:
		for f in [-1, 0, 1, 2]:
			_check(MovilizacionesTextos.ref_prensa(String(g), f) != "", "el gremio %s tiene titular de prensa %d" % [g, f])
	# caso abierto: escándalo del ministerio; sin responsables: buena noticia
	var c := AyudaV2.gobierno(datos, 642)
	_sec(c, "casos_corrupcion", {"prob_desde_escandalo": 1.0, "prob_semanal/tope": 0.0, "opciones/comision/acierto": 1.0})
	while c.estado.turno_actual < int(datos["leyes"]["casos_corrupcion"]["primera_semana"]) + 1:
		c.terminar_turno()
	var quien := ""
	for id in c.estado.gabinete:
		if c.mod.casos.puede_caer(String(id)):
			quien = String(id)
			break
	c.estado.registrar_accion("escandalo_ministro", {"ministro": quien})
	c.terminar_turno()
	var act := c.mod.casos.abierto()
	_check(not act.is_empty(), "se abre el caso")
	if act.is_empty():
		return
	var cartera := String(c.catalogo_ministros[String(act["slot"])]["cartera"])
	_check(_tiene(_hechos(c), "escandalo", cartera), "el caso abierto es noticia en el %s" % cartera)
	act["culpa"] = false
	c.eventos.decidir(String(act["id"]), CasosCorrupcion.OPCIONES.find("comision"))
	for _i in range(int(datos["leyes"]["casos_corrupcion"]["opciones"]["comision"]["semanas"])):
		c.terminar_turno()
	var limpio := c.estado.registro_acciones.filter(func(x: Dictionary) -> bool: return String(x["tipo"]) == "caso_corrupcion" and String(x["detalle"].get("fase", "")) == "limpio")
	_check(limpio.size() == 1, "queda registrado el caso sin responsables")
	if limpio.size() == 1:
		var ref := String(limpio[0]["detalle"]["ref"])
		_check(ref.contains(cartera) and _tiene(_hechos(c), "evento_bueno", ref), "el caso sin responsables es una buena noticia («%s»)" % ref)


func _nativo(datos: Dictionary) -> void:
	## La ruta nativa de la prensa lee los mismos hechos de conflictos que GDScript (si la extensión está compilada).
	if not Nativo.disponible("NucleoPrensa"):
		print("test_conflictos_mesa: sin núcleo nativo de prensa; se omite la comparación")
		return
	var huellas: Array[String] = []
	for forzar in [false, true]:
		Nativo.forzar_gdscript = forzar
		var m := _abrir_mov(datos, 651, "cur_economia_cabotaje")
		m.eventos.decidir(String(m.mod.movil.activa()["id"]), Movilizaciones.OPCIONES.find("compensar"))
		for _i in range(3):
			m.terminar_turno()
		huellas.append(str(m.mod.prensa.ediciones()) + m.estado.calcular_huella())
	Nativo.forzar_gdscript = false
	_check(huellas[0] == huellas[1], "la prensa nativa y la de GDScript publican lo mismo con conflictos")
