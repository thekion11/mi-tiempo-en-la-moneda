class_name PanelNombramientos
extends RefCounted
## Hoja «Nombramientos» de la pestaña Gabinete (docs/DECISIONES.md §DS): jefes de servicio de la Alta Dirección Pública. En los tres meses
## del art. trigésimo sexto bis de la Ley 19.882 puedes nombrar directo hasta 12 (técnico o político) o mantener al actual (sin gastar
## cupo); después, solo por concurso.
## Solo presentación: todo lo decide MotorAdp.

const PERFILES := {"tecnico": "Técnico", "politico": "Político", "": "Sin cambio"}


static func texto_cabecera(motor: MotorTurno) -> String:
	var p := motor.mod.adp.panel()
	if bool(p["en_plazo"]):
		return Idioma.t("Nombramiento directo: te quedan %s y %s (Ley 19.882, art. 36 bis).") % [Tema.cuantos(int(p["cupos"]), "cupo", "cupos"), Tema.cuantos(int(p["semanas"]), "semana", "semanas")]
	return Idioma.t("Pasaron los tres meses del nombramiento directo: para cambiar a un jefe de servicio llama a concurso de Alta Dirección Pública.")


static func crear(motor: MotorTurno, avisar: Callable, cambio: Callable) -> Control:
	var col := FilasUI.col(8)
	col.name = "PanelNombramientos"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(Tema.etiqueta("NOMBRAMIENTOS · ALTA DIRECCIÓN PÚBLICA", 10, Tema.ORO, true))
	col.add_child(Tema.etiqueta(texto_cabecera(motor), 12, Tema.TEXTO))
	var cfg: Dictionary = motor.catalogo_leyes["adp"]
	var hecho := func(r: Dictionary, ok_txt: String) -> void:
		avisar.call(ok_txt if bool(r["ok"]) else Razones.texto(r))
		if bool(r["ok"]):
			cambio.call()
	for f in motor.mod.adp.panel()["filas"]:  # una sola lectura del motor por hoja
		var v := FilasUI.col(4)
		v.add_child(Tema.etiqueta("%s · %s" % [String(f["sigla"]), String(f["nombre"])], 13, Tema.TEXTO, false, 600))
		var estado := Idioma.t("Jefe: %s") % Idioma.t(String(PERFILES.get(String(f["perfil"]), f["perfil"])))
		if bool(f["ratificado"]) and String(f["perfil"]) == "":
			estado = Idioma.t("Jefe: actual (ratificado)")
		if int(f["concurso_semanas"]) >= 0:
			estado = Idioma.t("En concurso: asume en %s") % Tema.cuantos(maxi(1, int(f["concurso_semanas"])), "semana", "semanas")
		elif bool(f["escandalo"]):
			estado += Idioma.t(" · con escándalo")
		v.add_child(Tema.etiqueta(estado, 11, Tema.TEXTO_SUAVE))
		var sid := String(f["id"])
		if bool(f["puede_directo"]):
			for pid in ["tecnico", "politico"]:
				var b := Tema.boton_secundario(Idioma.t("Nombrar %s") % Idioma.t(String(cfg["perfiles"][pid]["nombre"])).to_lower(), Tema.CREMA, 44)
				b.tooltip_text = Idioma.t(String(cfg["perfiles"][pid]["detalle"]))
				b.pressed.connect(func() -> void: hecho.call(motor.mod.adp.nombrar(sid, pid), Idioma.t("Nombraste al nuevo jefe del %s.") % String(f["sigla"])))
				v.add_child(b)
		if bool(f["puede_mantener"]):
			var k := Tema.boton_secundario("Mantener al actual", Tema.CREMA, 44)
			k.tooltip_text = "Ratifica a la autoridad vigente: no gasta cupo, da continuidad al servicio y cierra el nombramiento directo de este cargo."
			k.pressed.connect(func() -> void: hecho.call(motor.mod.adp.mantener(sid), Idioma.t("Ratificaste al jefe actual del %s.") % String(f["sigla"])))
			v.add_child(k)
		if not bool(f["puede_directo"]) and not bool(f["puede_mantener"]) and bool(f["puede_concurso"]):
			var c := Tema.boton_secundario(Idioma.t("Llamar a concurso (%d semanas)") % int(cfg["concurso"]["semanas"]), Tema.CREMA, 44)
			c.pressed.connect(func() -> void: hecho.call(motor.mod.adp.concursar(sid), Idioma.t("Llamaste a concurso para dirigir el %s.") % String(f["sigla"])))
			v.add_child(c)
		col.add_child(FilasUI.tarjeta(v))
	return FilasUI.scroll(col)
