extends SceneTree
## Una partida empezada antes del 29-dic-2026 (guardado de versión ≤ 21) termina con las reglas de entonces: el Tribunal Ambiental no revisa
## líneas ni dicta fallo, el tren a Valparaíso abre de una vez y el Comité conserva sus precios, plazos y cuenta de días. Así su historial se rehace sin perder decisiones (ReglasGuardado).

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
		_comite(datos, viejo)
		_precios(datos, viejo)
	_precios(datos, true, 22)  # la 22 ya tiene las estaciones de hoy, pero no los precios
	var m22 := AyudaV2.gobierno(datos, 8302)
	m22.estado.partido = ReglasGuardado.marcar(m22.estado.partido, 22)
	ReglasGuardado.catalogo(m22)
	for k in range(3):
		_check(m22.catalogo_propuestas["prop_metro_suroriente"]["variantes"][k]["estaciones"] == datos["propuestas"][0]["variantes"][k]["estaciones"], "de la 22: conserva sus estaciones")
	var sin := datos.merged({"grafo": (datos["grafo"] as Dictionary).merged({"demanda": {}}, true)}, true)
	_check(Partida.reproducir(sin, antes.merged({"entradas": []}, true)).catalogo_propuestas["prop_metro_suroriente"]["variantes"][0].has("estaciones_antes"), "sin los datos de demanda carga igual, con las estaciones de hoy")
	_desafio(datos)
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
		_check(not ev.is_empty() and String(ev["opciones"][0]["texto"]) == "Esperar el fallo" and String(ev["opciones"][2]["texto"]) == "Cambiar el proyecto", "las opciones dicen lo de entonces")
		var dias := int(o["dias_totales"])
		m.eventos.decidir(String(ev["id"]), 0)
		_check(int(o["dias_totales"]) == dias + 56 and not InstitucionesNuevas.espera_fallo(m.mod.nom), "y atrasa 56 días, sin fallo después")
	amb["prob"] = p0


func _comite(datos: Dictionary, viejo: bool) -> void:
	## Once variantes del Comité ganaron estaciones: una partida de antes ve y construye las suyas, y cada nombre queda en su lugar.
	var m := Partida.reproducir(datos, {"version": 21 if viejo else ValidarGuardado.VERSION, "huella_datos": "", "semilla": 5, "partido": DesafioVerificar.partido_de_semana("2026-W52", datos), "entradas": []})
	var inst := Instantanea.restaurar(datos, 5, Instantanea.leer(Instantanea.tomar(m, "", "")))
	var n := 0
	for p in datos["propuestas"]:
		for k in range((p["variantes"] as Array).size()):
			var dato: Dictionary = p["variantes"][k]
			if not dato.has("estaciones_antes"):
				continue
			n += 1
			var quien := "%s %s%s" % [p["id"], dato["id"], ", de antes" if viejo else ""]
			var v: Dictionary = m.catalogo_propuestas[p["id"]]["variantes"][k]  # lo que muestra el panel del Comité
			_check(v["estaciones"] == dato["estaciones_antes" if viejo else "estaciones"], "%s: el panel muestra sus estaciones" % quien)
			_check(JSON.stringify(inst.catalogo_propuestas[p["id"]]["variantes"][k]) == JSON.stringify(v), "%s: también al seguir donde quedó" % quien)
			var nombres: Array = (v["estaciones"] as Array).map(func(e: String) -> String: return "E" + e)
			LineasJugador.registrar(m, p, String(p["id"]), v, String(v["id"]), {}, {"estaciones": nombres}, "P1")
			var ln: Dictionary = m.estado.lineas_jugador[-1]
			_check(ln["nombres_estaciones"] == nombres and (ln["estaciones"] as Array).size() == nombres.size(), "%s: cada nombre en su estación" % quien)
			_check((ln["trazado"] as Array).size() > 1 and (viejo or (ln["trazado"] as Array).size() == (dato["trazado"] as Array).size()), "%s: con su dibujo" % quien)
			if viejo:
				_check(v["trazado"] == m.mod.lineas.trazado_comite(String(p["id"]), String(v["id"]), dato["estaciones_antes"]) and v["trazado"] != dato["trazado"] and (ln["trazado"] as Array).size() == (v["trazado"] as Array).size(), "%s: el dibujo pasa por las de antes" % quien)
	_check(n == 11, "son las once variantes (%d)" % n)
	_check(JSON.stringify(datos["propuestas"]) == JSON.stringify(Datos.cargar_todo()["propuestas"]), "y los datos compartidos no se tocan")


func _precios(datos: Dictionary, viejo: bool, version := 21) -> void:
	## Precios y plazos de obras reales solo en las nuevas: en una de antes, la carpeta, la caja y los días de obra son los de entonces.
	var m := AyudaV2.gobierno(datos, 8301)
	if viejo:
		m.estado.partido = ReglasGuardado.marcar(m.estado.partido, version)
	ReglasGuardado.catalogo(m)
	var n := 0
	for p in datos["propuestas"]:
		for k in range((p["variantes"] as Array).size()):
			var dato: Dictionary = p["variantes"][k]
			var v: Dictionary = m.catalogo_propuestas[p["id"]]["variantes"][k]
			var era: Dictionary = dato.get("antes", {})
			var quien := "%s %s%s" % [p["id"], dato["id"], ", de antes" if viejo else ""]
			n += 0 if era.is_empty() else 1
			for c in ["costo_musd", "plazo_anios", "corrector_texto"]:
				_check(v[c] == (era.get(c, dato[c]) if viejo else dato[c]), "%s: %s (%s)" % [quien, c, v[c]])
			for i in range((v["efectos"] as Array).size()):
				var ef: Dictionary = dato["efectos"][i]
				_check(float(v["efectos"][i]["delta"]) == float(era.get(ef["ind"], ef["delta"]) if viejo else ef["delta"]), "%s: %s" % [quien, ef["ind"]])
			m.estado.pa_actual = 10
			m.estado.indicadores["fiscal"] = 95.0
			m.estado.propuestas_aprobadas.erase(p["id"])
			m.estado.propuestas_abiertas.append(String(p["id"]))
			var dice := PanelComite.lo_que_llega(m, m.catalogo_propuestas[p["id"]], p["id"], v)
			var r := m.aprobar_propuesta(p["id"], dato["id"])
			var esperado := float(v["plazo_anios"]) * 365.0 * (float(dice["parte"]) if viejo else float(datos["leyes"]["obras"]["ritmo"]))
			_check(bool(r["ok"]) and absf(float(r["dias"]) - esperado) <= 1.0, "%s: %s días de obra, y no %.0f" % [quien, r.get("dias", r), esperado])
	_check(n == 12, "son las doce variantes que cambiaron de precio o plazo (%d)" % n)


func _desafio(datos: Dictionary) -> void:
	## Un desafío empezado antes de actualizar también da un código válido, y la marca no se puede cambiar.
	var hd := Datos.huella(datos)
	var clave := "2026-W52"
	var m: MotorTurno = Partida.reproducir(datos, {"version": 21, "huella_datos": hd, "semilla": DesafioSemanal.semilla(clave), "partido": DesafioVerificar.partido_de_semana(clave, datos), "entradas": []})
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	for _i in range(400):
		if DesafioVerificar.FINALES.has(m.estado.etapa):
			break
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	var c: Dictionary = JSON.parse_string(JSON.stringify(DesafioVerificar.carga(m, datos, hd)))
	var v := DesafioVerificar.validar(datos, c, hd)
	_check(int(c.get("reglas", 0)) == 21 and bool(v["ok"]), "el código de un desafío de antes vale (%s, %s)" % [v["motivo"], m.estado.etapa])
	for malo in ["x", 0, {}, 2.5]:
		_check(not bool(DesafioVerificar.validar(datos, c.merged({"reglas": malo}, true), hd)["ok"]), "con una marca rara, no (%s)" % [malo])
