class_name PanelCargos
extends RefCounted
## Cargos de la directiva del partido (docs/DECISIONES.md §ER; sim/partido_estructura.gd): en la semana del partido el jugador pone
## una figura ficticia en la presidencia, la secretaría general, la tesorería y las vocerías. Solo presentación: todo pasa por
## motor.mod.partido.actuar("cargo", puesto, figura).


static func crear(motor: MotorTurno, al_cambiar: Callable) -> Control:
	var po := motor.mod.partido
	var col := FilasUI.col(6)
	col.name = "PanelCargos"
	var puestos: Dictionary = po.cfg().get("cargos", {}).get("puestos", {})
	if not po.activa() or puestos.is_empty() or not motor.mod.previa.semana_partido():
		return col
	var abierta := motor.mod.previa.es_semana_partido()
	var figs := po.figuras_partido()
	col.add_child(FilasUI.titulo("Cargos del partido"))
	var mult := float(po.cfg()["cargos"].get("multiplicador_oficio", 1.0))
	col.add_child(Tema.etiqueta((Idioma.t("Solo esta semana: elige quién ocupa cada cargo. Si su oficio coincide con el cargo, el efecto rinde x%s.") % Tema.dec(mult, 1)) if abierta else Idioma.t("Los cargos se asignaron en la semana del partido."), 12, Tema.TEXTO_SUAVE))
	col.add_child(FilasUI.nota("Cifras ilustrativas"))  # #196
	for k in puestos:
		var puesto := String(k)
		var p: Dictionary = puestos[puesto]
		var ocupan := po.cargo(puesto)
		var tarjeta := FilasUI.col(4)
		tarjeta.name = "Cargo_" + puesto
		tarjeta.add_child(Tema.etiqueta("%s · %s" % [String(p["nombre"]), String(p["detalle"])], 12, Tema.TEXTO, true))
		var quien: Array[String] = []
		for id in ocupan:
			quien.append(String(figs.get(String(id), {}).get("nombre", id)))
		var ocupa := Tema.etiqueta((Idioma.t("Ocupa: ") + ", ".join(quien)) if not quien.is_empty() else Idioma.t("Sin asignar"), 11, Tema.ORO if not quien.is_empty() else Tema.TEXTO_SUAVE)
		tarjeta.add_child(FichaPersonaje.con_figura("partido:" + String(ocupan[0]), ocupa, 1) if not ocupan.is_empty() else ocupa)  # r7: con su cara
		if abierta and ocupan.size() < int(p.get("cupos", 1)):
			for fid in figs:
				var id := String(fid)
				if po.cargo_de(id) != "":
					continue
				var f: Dictionary = figs[id]
				var oficio := String(f.get("oficio", "")) == puesto
				var b := Tema.boton("%s · %s%s" % [String(f["nombre"]), String(f["papel"]), " ★" if oficio else ""], Tema.ORO if oficio else Color("#0F3150"), Tema.TINTA if oficio else Tema.TEXTO, 12, 44)
				b.name = "Cargo_%s_%s" % [puesto, id]
				b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				b.pressed.connect(func() -> void:
					var r := po.actuar("cargo", puesto, id)
					Feedback.sonar("decision")
					if al_cambiar.is_valid():
						al_cambiar.call((Idioma.t("%s asume la %s.") % [String(f["nombre"]), String(p["nombre"]).to_lower()]) if bool(r.get("ok", false)) else Razones.texto(r)))
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				tarjeta.add_child(FichaPersonaje.con_figura("partido:" + id, b, 1))  # r7: cada figura con su cara
		col.add_child(FilasUI.tarjeta(tarjeta))
	return col
