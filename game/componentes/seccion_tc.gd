class_name SeccionTC
extends RefCounted
## Preparación ante el Tribunal Constitucional (§R8): antes de que una ley llegue al TC puedes encargar un informe en derecho o negociar
## con la oposición para que no presente requerimiento. Va en la pestaña «Congreso» en gobierno. Solo presentación: todo lo decide SistemasR8.


static func _texto(r: Dictionary, accion: String) -> String:
	if not bool(r.get("ok", false)):
		return Razones.texto(r)
	if accion == "informe":
		return Idioma.t("Encargaste un informe en derecho: por %d semanas el Tribunal falla más a tu favor.") % int(r["semanas"])
	return Idioma.t("Negociaste con la oposición: por %d semanas es menos probable que lleve tus leyes al Tribunal.") % int(r["semanas"])


static func crear(motor: MotorTurno, al_hecho: Callable) -> Control:
	var s := motor.mod.sistemas
	var c: Dictionary = s.cfg()["tc"]
	var v := FilasUI.col(6)
	v.name = "SeccionTC"
	v.add_child(Tema.etiqueta("PREPARARSE ANTE EL TRIBUNAL CONSTITUCIONAL", 10, Tema.ORO, true))
	v.add_child(Tema.etiqueta("Las leyes orgánicas pasan siempre por el Tribunal y la oposición puede llevar cualquier otra. Prepárate antes de que lleguen.", 11, Tema.TEXTO_SUAVE))
	for accion in ["informe", "negociar"]:
		var vig := s.semanas_tc(accion)
		var k := s.costo_tc(accion)
		var titulo := Idioma.t("Encargar un informe en derecho") if accion == "informe" else Idioma.t("Negociar con la oposición")
		var efecto := Idioma.t("+%d %% de que el Tribunal falle a tu favor") % roundi(100.0 * float(c["informe"]["tc_exito"])) if accion == "informe" \
				else Idioma.t("%d %% menos de que presenten requerimiento") % roundi(-100.0 * float(c["negociar"]["tc_recurso"]))
		var costo := Idioma.t("%d movimiento · %s de caja") % [int(k["movimientos"]), Tema.dec(float(k["fiscal"]))] if accion == "informe" \
				else Idioma.t("%d movimiento · %s de capital · %s de cohesión") % [int(k["movimientos"]), Tema.dec(float(k["capital"])), Tema.dec(float(k["cohesion"]))]
		var ver := s.verificar_tc(accion)
		var ok := bool(ver["ok"])
		var linea := Idioma.t("Vigente: quedan %d semanas") % vig if vig > 0 else ("%s · %s" % [efecto, costo] if ok else Razones.texto(ver))
		var b := Tema.boton("%s\n%s" % [titulo, linea], FilasUI.HONDO if ok else Tema.PANEL, Tema.TEXTO if ok else Tema.TEXTO_SUAVE, 12, 52)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = not ok
		b.set_meta("tc", accion)
		var a := String(accion)
		b.pressed.connect(func() -> void:
			Feedback.sonar("decision")
			al_hecho.call(_texto(s.preparar_tc(a), a)))
		v.add_child(b)
	v.add_child(FilasUI.nota("Art. 93 de la Constitución: control preventivo de las leyes orgánicas y requerimientos de un cuarto de una Cámara. Efectos ilustrativos."))
	return FilasUI.tarjeta(v)
