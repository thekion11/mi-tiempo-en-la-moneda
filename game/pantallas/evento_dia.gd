class_name EventoDia
extends RefCounted
## Abre la hoja de un evento de la cola de la pantalla del día (separado de PantallaDia, que está en su tope de 450
## líneas). Evento regional (§FB, mejoras #59 y #33): la hoja ofrece «Ir a la región» y, cuando la cola se vacía, la
## región late en el mapa. La cola sigue siendo la de PantallaDia: al cerrar la hoja se llama a _siguiente_evento.


static func abrir(d: PantallaDia, ev: Dictionary) -> void:
	if ev.has("cadena") or ev.has("debate"):  # cadena nacional ofrecida o debate televisado: charla con caras, no hoja de evento
		CadenaDebateUI.aviso(d, ev, d._siguiente_evento)
		return
	if ev.has("sala_crisis"):  # crisis mayor: la sala de crisis con reloj (H+1 a H+72), no la hoja de evento
		SalaCrisisUI.abrir(d, d._siguiente_evento)
		return
	Feedback.sonar("camara" if String(ev.get("id", "")).begins_with(CampanaDecisiones.PREFIJO + EntrevistasCampana.TIPO) else "evento")  # §R11: la entrevista suena a prensa
	var reg := CapasMapa.region_de_evento(ev)
	var nombre := ""
	for r in d.datos["regiones"]:
		if String(r["id"]) == reg:
			nombre = NombreRegion.largo(String(r["nombre"]).split(" y ")[0])  # «Magallanes», «Arica», «Región Metropolitana» (#252)
	if nombre == "":
		reg = ""  # un lugar que no es una región del mapa: el evento se trata como nacional
	else:
		d.set_meta("region_evento", reg)  # late en el mapa cuando ya no quede otra hoja encima
	var seguir := func() -> void:
		if ev.has("ley_presupuestos") and d.motor.mod.ley_presupuestos.pendiente():  # tras el aviso, la pantalla del reparto por ministerio
			PantallaReparto.abrir(d, d.motor, d._refrescar).tree_exited.connect(d._siguiente_evento)
			return
		if d._cola_eventos.is_empty() and d.has_meta("region_evento"):
			CapasMapa.pulsar(d._mapa, String(d.get_meta("region_evento")))
			d.remove_meta("region_evento")
		d._siguiente_evento()
	PrimeraVez.si(d._capa, "mec_decision", (ev.get("opciones", []) as Array).size() > 1)  # R2-interfaz: la primera decisión se explica al verla
	var ir := Callable()
	if reg != "":
		ir = func() -> void: ir_a_region(d, reg)
	var hoja := OverlaysDia.evento(DuracionEfecto.enriquecer(ev, d.motor), seguir, d.motor.catalogo_leyes["congreso"]["nombres"], d.motor.estado.dia_actual,
			func(i: int) -> void:
				var a := d.motor.estado.indicadores.duplicate()
				Feedback.sonar("decision")
				var res := d.motor.eventos.decidir(String(ev["id"]), i)
				d._avisar(Barras.texto_decision(res, a, d.motor.estado.indicadores))
				if bool(res.get("ok", false)) and String(res.get("historia", "")) != "":  # época: lo que pasó en la realidad, en la hoja siguiente
					d._cola_eventos.push_front({"id": String(ev["id"]) + "_historia", "titulo": ev["titulo"], "descripcion": "", "hora": ev["hora"], "votacion": null, "efectos": [], "historia": res["historia"]})
				var re := d.motor.mod.agendas.reaccion(String(ev["id"]), i)  # el personaje del elenco reacciona a tu respuesta
				if re.is_empty():
					re = d.motor.mod.voz.reaccion(String(ev["id"]), i)  # o el gobernador o alcalde que encabezó el evento
				if re.is_empty():
					re = d.motor.mod.exterior.reaccion(String(ev["id"]), i)  # o el líder del país vecino (incidentes y cumbres)
				if re.is_empty():
					re = d.motor.mod.opos_gob.reaccion(String(ev["id"]), i)  # o quien encabezó la jugada de la oposición (§C5-2)
				AvisoPersonaje.mostrar(d._capa, CabeceraPersonaje.linea_aviso(re), String(re.get("gesto", "")))
				d._refrescar(), ir, nombre)
	hoja.add_to_group(EventosRespondidos.GRUPO_HOJA); d._capa.add_child(hoja)  # retomar_decisiones no abre otra encima (M2)
	EntradaEvento.animar(hoja, ev)


static func ir_a_region(d: PantallaDia, reg: String) -> void:
	## El mismo camino que elegir la región en el riel: la elige, vuelve a la pestaña Mapa si hace falta y acerca el mapa.
	if d._panel_actual != "mapa":
		d._abrir_panel("mapa")
	d._on_region(reg)
	d._mapa.acercar_a(reg)
	CapasMapa.pulsar(d._mapa, reg)
