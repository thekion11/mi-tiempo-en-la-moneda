class_name PanelCanjePromesa
extends RefCounted
## «Empujar una promesa» (P07-06, docs/PEDIDOS_07DIC.md) dentro de la pestaña «Internos»: promesas de campaña pendientes con la carta
## que las cumple y, si se puede, botones para entregar una carta de la mano a cambio de esa carta. Solo llama a MotorCanjePromesa.

static var destacada: String = ""  # carta de la promesa a la que llegó el jugador desde el atajo de promesas (se muestra primero)


static func pago_sugerido(motor: MotorTurno) -> String:
	## Capital si alcanza; si no, el aliado más satisfecho (orden alfabético en empate); "" si no hay con qué pagar.
	var cfg: Dictionary = motor.catalogo_leyes.get("internos_promesas", {})
	if cfg.is_empty():
		return ""
	if motor.estado.ind("capital") >= float(cfg["costo_capital"]):
		return "capital"
	var mejor := ""
	var ids: Array = motor.estado.coalicion.keys()
	ids.sort()
	for id in ids:
		var s := float(motor.estado.coalicion[id]["satisfaccion"])
		if s >= float(cfg["costo_satisfaccion"]) and (mejor == "" or s > float(motor.estado.coalicion[mejor]["satisfaccion"])):
			mejor = String(id)
	return mejor


static func crear(motor: MotorTurno, ejecutar: Callable) -> Control:
	var col := FilasUI.col(6)
	var cfg: Dictionary = motor.catalogo_leyes.get("internos_promesas", {})
	if cfg.is_empty():
		return col
	var canje: MotorCanjePromesa = motor.mod.canje
	col.add_child(FilasUI.titulo("Empujar una promesa"))
	col.add_child(Tema.etiqueta(Idioma.t("Entrega una carta de tu mano y recibe la carta que cumple una promesa de campaña. Cuesta %d mov. interno y %s de capital (o %s de satisfacción de un aliado). Quedan %d de %d canjes este mandato.") % [
			int(cfg["costo_internos"]), Tema.dec(float(cfg["costo_capital"])), Tema.dec(float(cfg["costo_satisfaccion"])), canje.restantes(), int(cfg["tope_por_mandato"])], 11, Tema.TEXTO_SUAVE))
	var lista := canje.promesas()
	if lista.is_empty():
		col.add_child(Tema.etiqueta("No tienes promesas pendientes.", 12, Tema.TEXTO_SUAVE))
		return col
	lista.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["carta_id"] == destacada and b["carta_id"] != destacada)
	var pago := pago_sugerido(motor)
	var txt_pago := "capital" if pago == "capital" else (Idioma.t("satisfacción de un aliado") if pago != "" else "")
	for p in lista:
		var v := FilasUI.col(4)
		var cid := String(p["carta_id"])
		var tp := Tema.etiqueta(Idioma.t("Promesa: %s") % p["titulo"], 13, Tema.TEXTO, true)
		if motor._cartas_por_id.has(cid):  # #24: mantener el dedo muestra la ficha de la carta prometida
			PulsacionLarga.enganchar(tp, motor._cartas_por_id[cid], motor)
		v.add_child(tp)
		var motivo := String(p["motivo"])
		if motivo != "":
			var nota := Tema.etiqueta(Razones.texto({"razon": motivo}), 11, Tema.TEXTO_SUAVE)
			nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(nota)
		else:
			v.add_child(Tema.etiqueta(Idioma.t("Entrega una de tus cartas%s:") % (Idioma.t(" (pagas con %s)") % txt_pago if txt_pago != "" else ""), 11, Tema.ORO))
			for i in motor.estado.mano.size():
				var idx := i
				var b := Tema.boton(Idioma.t("Entregar «%s»") % motor.estado.mano[i]["titulo"], Tema.ROJO, Tema.TEXTO, 12, 44)
				b.name = "Canje_%s_%d" % [cid, i]
				b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # títulos largos: dos líneas en vez de ensanchar la pestaña Internos
				PulsacionLarga.enganchar(b, motor.estado.mano[i], motor)  # #24: mirar la carta antes de entregarla (soltar no la entrega)
				b.pressed.connect(func() -> void:
					var r := canje.canjear(idx, cid, pago_sugerido(motor))
					ejecutar.call(r, Idioma.t("Canje hecho: «%s» está en tu mano para cumplir la promesa.") % r.get("entra", "")))
				v.add_child(b)
		col.add_child(FilasUI.tarjeta(v))
	return col
