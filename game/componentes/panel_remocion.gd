class_name PanelRemocion
extends RefCounted
## Hoja «Remover» de la pestaña Gabinete (docs/DECISIONES.md §EG): ministros (exclusiva confianza, cuando quieras), jefes de servicio de
## la Alta Dirección Pública (con costo) y autoridades autónomas (solo por su vía legal, proceso largo e incierto).
## Solo presentación: todo lo decide MotorRemocion.

const MAX_ALTERNATIVAS := 2  # reemplazos que se ofrecen por ministro (los primeros del catálogo para ese ministerio)


static func crear(motor: MotorTurno, avisar: Callable, cambio: Callable) -> Control:
	var col := FilasUI.col(8)
	col.name = "PanelRemocion"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rm := motor.mod.remocion
	var cfg: Dictionary = motor.catalogo_leyes["remocion"]
	var hecho := func(r: Dictionary, ok_txt: String) -> void:
		avisar.call(ok_txt if bool(r["ok"]) else Razones.texto(r))
		if bool(r["ok"]):
			cambio.call()
	col.add_child(Tema.etiqueta("MINISTROS · EXCLUSIVA CONFIANZA", 10, Tema.ORO, true))
	col.add_child(Plegable.con_fuente("Los cambias cuando quieras por otro candidato del mismo ministerio (art. 32 CPR). Cuesta un poco de capital político.", 11))  # R2: cita en «Fuente»
	col.add_child(FilasUI.nota("Cifras ilustrativas"))  # #196
	for mid in motor.estado.gabinete:
		var v := FilasUI.col(4)
		var mi: Dictionary = motor.catalogo_ministros.get(mid, {})
		v.add_child(Tema.etiqueta("%s · %s" % [String(mi.get("cartera", mid)), String(mi.get("alias", ""))], 12, Tema.TEXTO, false, 600))
		var n := 0
		for otro in motor.catalogo_ministros.keys():
			if n >= MAX_ALTERNATIVAS:
				break
			if bool(rm.verificar("ministro", mid, String(otro))["ok"]):
				n += 1
				var ent := String(otro)
				var b := Tema.boton_secundario(Idioma.t("Cambiar por %s") % String(motor.catalogo_ministros[ent].get("alias", ent)), Tema.CREMA, 44)
				b.pressed.connect(func() -> void: hecho.call(rm.cambiar_ministro(mid, ent), Idioma.t("Cambio de gabinete: asume el nuevo ministro.")))
				v.add_child(b)
		col.add_child(FilasUI.tarjeta(v))
	col.add_child(Tema.etiqueta("JEFES DE SERVICIO · ALTA DIRECCIÓN PÚBLICA", 10, Tema.ORO, true))
	var p := rm.panel()
	if (p["adp_jefes"] as Array).is_empty():
		col.add_child(Tema.etiqueta("Aún no nombraste jefes de servicio (hoja Nombramientos).", 11, Tema.TEXTO_SUAVE))
	for sid in p["adp_jefes"]:
		var s := motor.mod.adp.servicio(String(sid))
		var b2 := Tema.boton_secundario(Idioma.t("Pedir la renuncia: %s") % String(s.get("sigla", sid)), Tema.CREMA, 44)
		b2.tooltip_text = "Ley 19.882: cuesta capital político e indemnización (ilustrativas). El cargo se llena por concurso."
		b2.pressed.connect(func() -> void: hecho.call(rm.remover_jefe(String(sid)), Idioma.t("Aceptaste la renuncia del jefe del %s: llama a concurso.") % String(s.get("sigla", sid))))
		col.add_child(b2)
	col.add_child(Tema.etiqueta("AUTORIDADES AUTÓNOMAS · SOLO VÍA LEGAL", 10, Tema.ORO, true))
	col.add_child(Tema.etiqueta(String(cfg.get("ayuda", "No se remueven a voluntad: el proceso tarda semanas y puede fracasar.")), 11, Tema.TEXTO_SUAVE))
	for f in p["autonomos"]:
		var v2 := FilasUI.col(4)
		v2.add_child(Tema.etiqueta(Idioma.t(String(f["nombre"])), 12, Tema.TEXTO, false, 600))
		var est := String(f["via"])
		if bool(f["vacante"]):
			est = Idioma.t("Removido: cargo vacante.")
		elif int(f["semanas_restantes"]) >= 0:
			est = Idioma.t("Proceso en curso: se resuelve en %s.") % Tema.cuantos(maxi(1, int(f["semanas_restantes"])), "semana", "semanas")
		v2.add_child(Tema.etiqueta(est, 11, Tema.TEXTO_SUAVE))
		if bool(f["puede"]):
			var cid := String(f["id"])
			var b3 := Tema.boton_secundario("Iniciar la remoción", Tema.CREMA, 44)
			b3.pressed.connect(func() -> void: hecho.call(rm.iniciar_legal(cid), Idioma.t("Iniciaste el proceso. El resultado es incierto.")))
			v2.add_child(b3)
		col.add_child(FilasUI.tarjeta(v2))
	for b in col.find_children("*", "Button", true, false):  # nombres largos: el botón crece hacia abajo, no hacia el lado (390 px)
		(b as Button).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		(b as Button).custom_minimum_size.x = 0.0
	return FilasUI.scroll(col)
