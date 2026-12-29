class_name SeccionVoceria
extends RefCounted
## Vocería de gobierno (P07-03): una acción por semana para subir la aprobación. Va arriba del muro de redes, en el panel «Nación».
## Solo presentación: todo lo decide MotorVoceria.


static func crear(motor: MotorTurno, al_hecho: Callable) -> Control:
	var vc := motor.mod.voceria
	var v := FilasUI.col(6)
	v.name = "SeccionVoceria"
	v.add_child(Tema.etiqueta("VOCERÍA DE GOBIERNO", 10, Tema.ORO, true))
	if vc.usada_esta_semana():
		v.add_child(Tema.etiqueta("La vocería ya habló esta semana. Vuelve la próxima.", 12, Tema.TEXTO_SUAVE))
		return FilasUI.tarjeta(v)
	var cfg: Dictionary = motor.catalogo_leyes["voceria"]
	v.add_child(Tema.etiqueta(Idioma.t("Una vez por semana · %d mov. Repetir lo mismo rinde menos.") % int(cfg["costo_movimientos"]), 11, Tema.TEXTO_SUAVE))
	for t in cfg["tipos"]:
		var id := String(t["id"])
		var ver := vc.verificar(id)
		var linea := (Idioma.t("Aprobación +%s · %d %% de riesgo") % [Tema.dec(float(ver["efecto"])), roundi(100.0 * float(ver["riesgo"]))]) if bool(ver["ok"]) else Razones.texto(ver)
		var b := Tema.boton("%s\n%s" % [Idioma.t(String(t["texto"])), linea], FilasUI.HONDO if bool(ver["ok"]) else Tema.PANEL, Tema.TEXTO if bool(ver["ok"]) else Tema.TEXTO_SUAVE, 12, 52)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = not bool(ver["ok"])
		b.set_meta("voceria", id)
		b.pressed.connect(func() -> void:
			var r := vc.usar(id)
			Feedback.sonar("decision")
			var txt := Razones.texto(r) if not bool(r.get("ok", false)) else (Idioma.t("%s aprobación %s%s.") % [Idioma.t("Salió mal:") if bool(r["salio_mal"]) else Idioma.t("Funcionó:"), "+" if float(r["delta"]) >= 0.0 else "−", Tema.dec(absf(float(r["delta"])))])
			al_hecho.call(txt))
		v.add_child(b)
	return FilasUI.tarjeta(v)
