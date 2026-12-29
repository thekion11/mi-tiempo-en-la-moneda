extends SceneTree
## El Tribunal Ambiental también revisa el Metro, los trenes y los corredores, y el fallo que se espera llega (semana del 29-dic, n.º 26).

var _fallos := 0


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO TRIBUNAL LINEAS: ", m)


func _init() -> void:
	var datos := Datos.cargar_todo()
	_lineas(datos)
	_limites(datos)
	if _fallos == 0:
		print("TRIBUNAL LINEAS OK")
	quit(0 if _fallos == 0 else 1)


func _lineas(datos: Dictionary) -> void:
	var vistos := {}
	for sd in range(8200, 8212):
		var m := AyudaV2.gobierno(datos, sd)
		var amb := InstitucionesNuevas.evento_def(m, "reclamo_ambiental")
		var p0 := float(amb["prob"])
		m.estado.pa_actual = 10
		m.estado.indicadores["fiscal"] = 95.0
		m.estado.propuestas_abiertas.append("prop_buses_maipu")
		amb["prob"] = 1.0
		var r := m.aprobar_propuesta("prop_buses_maipu", "B")
		amb["prob"] = p0
		_check(bool(r["ok"]), "el corredor se aprueba")
		var o: Dictionary = m.estado.obras_en_curso[-1]
		var ev := InstitucionesNuevas.evento_pendiente(m, m.mod.nom)
		_check(String(ev.get("descripcion", "")).contains(String(o["nombre"])), "el reclamo nombra la línea (%s)" % ev.get("descripcion", ""))
		if ev.is_empty():
			continue
		var dias := int(o["dias_totales"])
		o["dias_avanzados"] = ceili(0.4 * dias)  # recién entrada a una etapa: con más días por delante vuelve a la anterior
		o["fase"] = MotorObras.fase_de(o)
		_check(bool(m.eventos.decidir(String(ev["id"]), 0)["ok"]) and int(o["dias_totales"]) == dias + int(amb["opciones"][0]["obra_dias"]), "esperar el fallo atrasa esa línea")
		_check(int(o["fase"]) == MotorObras.fase_de(o), "y la etapa se cuenta con los días nuevos")
		o["dias_avanzados"] = ceili(0.4 * int(o["dias_totales"]))
		o["fase"] = MotorObras.fase_de(o)
		m.mod.nom.eventos_semana()
		var avisos: Array = []
		for _i in int(amb["opciones"][0]["fallo"]["semanas"]):
			_check(avisos.is_empty(), "el fallo no llega antes de su plazo")
			m.estado.turno_actual += 1
			m.mod.nom.amanecer()
			avisos.append_array(m.mod.nom.eventos_semana().filter(func(x: Dictionary) -> bool: return String(x["id"]).contains("fallo_ambiental")))
		_check(avisos.size() == 1 and not String(avisos[0]["descripcion"]).contains("{"), "y llega una vez, con el nombre de la obra")
		if avisos.size() == 1:
			var acoge := int(o["dias_totales"]) > dias + int(amb["opciones"][0]["obra_dias"])
			_check(acoge == (String(avisos[0]["titulo"]) == String(amb["opciones"][0]["fallo"]["acoge"]["titulo"])), "dice lo que pasó con la obra")
			vistos[acoge] = true
			_check(int(o["fase"]) == MotorObras.fase_de(o), "también después del fallo")
		_check(not InstitucionesNuevas.espera_fallo(m.mod.nom), "no queda otro fallo esperando")
	_check(vistos.size() == 2, "a veces te da la razón y a veces acoge parte")


func _limites(datos: Dictionary) -> void:
	## Lo que no debe llegar al tribunal, y lo que pasa con un juicio al cambiar el gobierno.
	var m := AyudaV2.gobierno(datos, 8300)
	var nom := m.mod.nom
	var amb := InstitucionesNuevas.evento_def(m, "reclamo_ambiental")
	var p0 := float(amb["prob"])
	amb["prob"] = 1.0
	for l in LineasReales.cfg(m)["lineas"]:
		InstitucionesNuevas.al_iniciar_obra(m, nom, m._cartas_por_id[String(l["carta"])], "metropolitana")
	_check(InstitucionesNuevas.pendiente(nom).is_empty(), "una línea real de Metro no abre un reclamo: no hay obra que atrasar")
	var desde := String(amb["desde"])
	var o := m.obras.iniciar(m.estado, "Línea · Trazado propio", 700, "metropolitana", "", [])
	amb["desde"] = "2099-01-01"
	InstitucionesNuevas.al_aprobar_linea(m, nom, o)
	_check(InstitucionesNuevas.pendiente(nom).is_empty(), "antes de que existiera el tribunal no hay reclamo")
	amb["desde"] = desde
	InstitucionesNuevas.al_aprobar_linea(m, nom, o)
	amb["prob"] = p0
	var ev := InstitucionesNuevas.evento_pendiente(m, nom)
	_check(bool(m.eventos.decidir(String(ev["id"]), 0)["ok"]) and InstitucionesNuevas.espera_fallo(nom), "se espera el fallo")
	nom.st()["nue"]["pend"] = {"id": "inst_nue_x", "tipo": "reclamo_ambiental", "vence": 9999, "region": "", "carta": "", "ciclo": m.estado.ciclo}
	_check(not InstitucionesNuevas.pendiente(nom).is_empty(), "un reclamo de este gobierno espera respuesta")
	var dias := int(o["dias_totales"])
	m.estado.ciclo += 1
	_check(InstitucionesNuevas.pendiente(nom).is_empty(), "el de un gobierno anterior ya no")
	m.estado.turno_actual += 20
	InstitucionesNuevas.semana(m, nom, 3)
	_check(int(o["dias_totales"]) == dias and not InstitucionesNuevas.espera_fallo(nom), "ni llega su fallo a cobrarte")
