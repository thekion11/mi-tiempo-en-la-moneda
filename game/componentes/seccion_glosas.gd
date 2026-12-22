class_name SeccionGlosas
extends RefCounted
## Glosas de la Ley de Presupuestos (ronda 17, 22-dic-2026): dentro del debate, las bancadas que piden una glosa a cambio de sus votos (una
## partida para su región, o un recorte a lo que más subiste), con Aceptar y Rechazar. Solo lee y llama a motor.mod.glosas.


static func llenar(col: VBoxContainer, motor: MotorTurno, avisar: Callable, al_cambio: Callable) -> void:
	var ofs := motor.mod.glosas.ofertas()
	if ofs.is_empty():
		return
	col.add_child(Tema.etiqueta(Idioma.t("Glosas que piden las bancadas"), 13, Tema.TEXTO, true))
	for o in ofs:
		var caja := FilasUI.col(4)
		var bid := String(o["bancada"])
		var dip := Tema.cuantos(int(o["diputados"]), "diputado", "diputados")
		var que := Idioma.t("Recortar %s en 2 puntos: subiste algo que esta bancada rechaza.") % Idioma.t(String(o["nombre_partida"])).to_lower() if String(o["tipo"]) == "recorte" \
				else Idioma.t("2 puntos más para %s con destino a %s (salen del resto del gasto).") % [Idioma.t(String(o["nombre_partida"])).to_lower(), Idioma.t(String(o["nombre_region"]))]
		caja.add_child(Tema.etiqueta("%s · %s · %s" % [String(o["sigla"]), Idioma.t("aliado") if bool(o["aliado"]) else Idioma.t("oposición"), dip], 12, Tema.ORO, true))
		caja.add_child(Tema.etiqueta(que, 12, Tema.TEXTO))
		caja.add_child(Tema.etiqueta(Idioma.t("A cambio: despacho más probable (+%d %% de apoyo).") % maxi(1, roundi(float(o["apoyo"]) * 100.0)), 11, Tema.TEXTO_SUAVE))
		var est := String(o["estado"])
		if est != "":
			caja.add_child(Tema.etiqueta(Idioma.t("Aceptada: se cumple al votarse la ley.") if est == "aceptada" else Idioma.t("Rechazada: la bancada lo recuerda."), 12, Tema.bien() if est == "aceptada" else Tema.mal(), true))
		else:
			var fila := HBoxContainer.new()
			fila.add_theme_constant_override("separation", 6)
			for acc in [["aceptar", Idioma.t("Aceptar")], ["rechazar", Idioma.t("Rechazar")]]:
				var ac := String(acc[0])
				var b := Tema.boton(String(acc[1]), Tema.ORO if ac == "aceptar" else Tema.PANEL.lightened(0.12), Tema.TINTA if ac == "aceptar" else Tema.TEXTO, 13, 44)
				b.name = "Glosa_%s_%s" % [ac, bid]
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				if ac == "aceptar" and String(o["razon"]) != "":
					b.disabled = true
					b.tooltip_text = Razones.texto({"razon": o["razon"]})
				b.pressed.connect(func() -> void:
					var r := motor.mod.glosas.decidir(ac, bid)
					avisar.call(Razones.texto(r) if not bool(r.get("ok", false)) else (Idioma.t("Glosa aceptada: la bancada apoyará el despacho.") if ac == "aceptar" else Idioma.t("Glosa rechazada.")))
					al_cambio.call())
				fila.add_child(b)
			caja.add_child(fila)
		col.add_child(FilasUI.tarjeta(caja, FilasUI.HONDO))
