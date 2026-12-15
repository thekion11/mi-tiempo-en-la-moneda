class_name AccionesRapidas
extends RefCounted
## Atajos pedidos por el usuario el 4-dic-2026 (docs/DECISIONES.md §DF): cambiar la carta elegida, ir desde una promesa a su carta
## y el control de impuestos de la hoja «Hacienda» de Gestión. Solo llaman al motor (sim/motor_ajustes.gd); todo queda en el guardado.


static func cambiar_carta(d: Node) -> void:
	## Cambia la carta elegida en la pantalla del día por otra del mazo.
	var r: Dictionary = d.motor.mod.ajustes.cambiar_carta(int(d._sel))
	if not bool(r["ok"]):
		d._avisar(Razones.texto(r))
		return
	Feedback.sonar("toque")
	d._mano_tocada = false
	d._avisar(Idioma.t("Cambiaste «%s». Te quedan %d cambios esta semana.") % [r["sale"], d.motor.mod.ajustes.cambios_restantes()])
	d.accion_hecha.emit()
	d._refrescar()


static func ir_a_promesa(d: Node, carta_id: String) -> void:
	## Desde una promesa de campaña: si su carta está en la mano, vuelve al mapa con ella elegida; si es una ley, abre la agenda en ella;
	## en gobierno, si se puede, ofrece el canje de «Empujar una promesa» (P07-06); si no, explica cómo traerla (cambiar cartas o esperar a que salga del mazo).
	var mano: Array = d.motor.estado.mano
	for i in mano.size():
		if String(mano[i]["id"]) == carta_id:
			d._abrir_panel("mapa")
			d._sel = i
			d._mano_tocada = true
			d._pintar_mano()
			d._actualizar_botones()
			d._avisar("Tu promesa está en la mano: deslízala hacia arriba o tócala otra vez para cumplirla.")
			return
	var carta: Dictionary = d.motor._cartas_por_id.get(carta_id, {})
	if not carta.is_empty() and carta["requisitos"]["ley"] != null and d.motor.estado.etapa == "gobierno":
		d._abrir_panel("congreso")
		d._avisar("Tu promesa es una ley: preséntala desde la agenda legislativa de esta pestaña.")
		return
	if d.motor.estado.etapa == "gobierno" and d.motor.mod.canje.motivo_promesa(carta_id) == "" and d.motor.mod.canje.restantes() > 0:
		PanelGestion.pestana = "internos"  # P07-06: ofrece el canje de una carta de la mano por la de la promesa
		PanelCanjePromesa.destacada = carta_id
		d._abrir_panel("gabinete")
		d._avisar("Esa carta no está en tu mano: en «Empujar una promesa» puedes canjear una de tus cartas por ella.")
		return
	d._abrir_panel("mapa")
	d._avisar("Esa carta no está en tu mano: usa «Cambiar» para sacar cartas nuevas del mazo hasta que salga.")


static func panel_impuestos(motor: MotorTurno, avisar: Callable, al_cambiar: Callable) -> Control:
	## Fila «Impuestos»: nivel actual y botones Bajar / Subir con su efecto.
	var aj: MotorAjustes = motor.mod.ajustes
	var cfg: Dictionary = motor.catalogo_leyes.get("ajustes_rapidos", {}).get("impuestos", {})
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 6)
	if cfg.is_empty() or motor.estado.etapa != "gobierno":
		return caja
	var n := aj.nivel_impuestos()
	var nombres := {"fiscal": Idioma.t("Fiscal"), "aprobacion": Idioma.t("Aprobación"), "capital": Idioma.t("Capital")}
	caja.add_child(Tema.etiqueta("Impuestos", 15, Tema.TEXTO, true))
	var espera := aj.semanas_para_tributaria()
	var nivel := Idioma.t("de partida") if n == 0 else ("%+d" % n)
	var lineas: Array[String] = [Idioma.t("Nivel %s (de −%d a +%d). Cada cambio: %s y %s de capital.") % [nivel, int(cfg["nivel_max"]), int(cfg["nivel_max"]),
			Tema.cuantos(int(cfg["costo_movimientos"]), "movimiento", "movimientos"), Tema.dec(float(cfg["costo_capital"]))]]
	if espera > 0:
		lineas.append(Idioma.t("Próximo cambio en %s.") % Tema.cuantos(espera, "semana", "semanas"))
	for par in [[Idioma.t("Bajar"), "bajar"], [Idioma.t("Subir"), "subir"]]:
		var txt: Array[String] = []
		for ef in cfg[par[1]]:
			txt.append("%s %s" % [nombres.get(String(ef["ind"]), String(ef["ind"])), Tema.signo(float(ef["delta"]))])
		lineas.append("%s: %s." % [par[0], ", ".join(txt)])
	var info := Tema.etiqueta("\n".join(lineas), 11, Tema.TEXTO_SUAVE)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.x = 0.0
	caja.add_child(info)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	for par in [[-1, Idioma.t("Bajar impuestos")], [1, Idioma.t("Subir impuestos")]]:
		var b := Tema.boton(par[1], Tema.PANEL.lightened(0.1), Tema.TEXTO, 12, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 0.0
		b.disabled = not bool(aj.verificar_impuestos(int(par[0]))["ok"])
		b.pressed.connect(func() -> void:
			var r := aj.mover_impuestos(int(par[0]))
			avisar.call((Idioma.t("Impuestos: nivel %+d.") % int(r["nivel"])) if bool(r["ok"]) else Razones.texto(r))
			al_cambiar.call())
		fila.add_child(b)
	caja.add_child(fila)
	return caja
