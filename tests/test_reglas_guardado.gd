extends SceneTree
## Una partida empezada antes del 29-dic-2026 (guardado de versión ≤ 21) termina con las reglas de entonces: el Tribunal Ambiental no revisa
## líneas ni dicta fallo y el tren a Valparaíso abre de una vez. Así su historial se rehace sin perder decisiones (ReglasGuardado).

var _fallos := 0


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO REGLAS: ", m)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var g: Dictionary = JSON.parse_string(JSON.stringify(Bots.partida_completa(datos, 21, "codicioso").estado.exportar_guardado()))
	_check(int(g["version"]) == ValidarGuardado.VERSION and not (g["partido"] as Dictionary).has("reglas"), "una partida nueva no lleva la marca")
	_check(not Partida.reproducir(datos, g).estado.partido.has("reglas"), "ni al volver a cargarla")
	var antes := g.duplicate(true)
	antes["version"] = 21
	var m: MotorTurno = Partida.migrar(datos, antes)["motor"]
	_check(int(m.estado.partido.get("reglas", 0)) == 21 and not (antes["partido"] as Dictionary).has("reglas"), "un guardado de antes queda marcado, sin tocar el original")
	var otra: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado()))
	_check(int(otra["version"]) == ValidarGuardado.VERSION and int(otra["partido"]["reglas"]) == 21, "y la marca se guarda")
	_check(Partida.reproducir(datos, otra).estado.calcular_huella() == m.estado.calcular_huella(), "y se rehace igual")
	for malo in ["21", 0, 2.5, null]:
		var x := otra.duplicate(true)
		x["partido"]["reglas"] = malo
		_check(not ValidarGuardado.guardado_valido(x), "una marca sin sentido se descarta (%s)" % [malo])
	for viejo in [true, false]:
		_reglas(datos, viejo)
	if _fallos == 0:
		print("REGLAS GUARDADO OK")
	quit(0 if _fallos == 0 else 1)


func _reglas(datos: Dictionary, viejo: bool) -> void:
	var m := AyudaV2.gobierno(datos, 8300)
	if viejo:
		m.estado.partido = ReglasGuardado.marcar(m.estado.partido, 21)
	var quien := "de antes" if viejo else "nueva"
	_check(m.obras.por_tramos(m.estado).has("prop_tren_valparaiso") != viejo and m.obras.por_tramos(m.estado).has("prop_metro_norte"), "%s: el tren por tramos solo en las nuevas; el Metro, en las dos" % quien)
	_check((String(TextosLinea.apertura_obra(m, 900, "valparaiso", 0.0, "prop_tren_valparaiso")["tramo_fecha"]) == "") == viejo, "%s: y la ficha dice lo mismo" % quien)
	var amb := InstitucionesNuevas.evento_def(m, "reclamo_ambiental")
	var p0 := float(amb["prob"])
	amb["prob"] = 1.0
	var linea := m.obras.iniciar(m.estado, "Tren", 700, "valparaiso", "", [], {"propuesta": "prop_tren_valparaiso"})
	InstitucionesNuevas.al_aprobar_linea(m, m.mod.nom, linea)
	_check(InstitucionesNuevas.pendiente(m.mod.nom).is_empty() == viejo, "%s: el tribunal revisa líneas solo en las nuevas" % quien)
	if viejo:
		var carta: Dictionary = {}
		for c in m.catalogo_cartas:
			if LineasReales.de_carta(m, String(c["id"])).is_empty():
				carta = c
				break
		var o := m.obras.iniciar(m.estado, "Obra", 700, "metropolitana", String(carta["id"]), [])
		InstitucionesNuevas.al_iniciar_obra(m, m.mod.nom, carta, "metropolitana")
		var ev := InstitucionesNuevas.evento_pendiente(m, m.mod.nom)
		_check(not ev.is_empty() and String(ev["opciones"][0]["texto"]) == "Esperar el fallo", "la opción dice lo de entonces")
		var dias := int(o["dias_totales"])
		m.eventos.decidir(String(ev["id"]), 0)
		_check(int(o["dias_totales"]) == dias + 56 and not InstitucionesNuevas.espera_fallo(m.mod.nom), "y atrasa 56 días, sin fallo después")
	amb["prob"] = p0
