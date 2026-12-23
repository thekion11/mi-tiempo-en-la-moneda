class_name SeccionCiencia
extends RefCounted
## Investigación de tecnologías en la pestaña «Ciencia» del panel Gabinete (V3-25) (docs/DISENO_SISTEMAS_V3.md §B, V3-24; autorizado por el dueño el
## 4-dic-2026). Lista por rama con el estado de cada programa, semanas y costo semanal; iniciar o cancelar. Solo lee y llama a motor.mod.tecnologias.


static func crear(motor: MotorTurno, avisar: Callable, al_cambio: Callable) -> Control:
	var mt := motor.mod.tecnologias
	var cfg: Dictionary = motor.catalogo_leyes.get("tecnologias", {})
	var col := FilasUI.col(6)
	col.name = "SeccionCiencia"
	col.add_child(Tema.etiqueta("Ciencia e innovación", 15, Tema.TEXTO, true))
	col.add_child(Tema.etiqueta(Idioma.t("Financia programas de investigación: al terminar desbloquean cartas y empujan la economía. %d a la vez; cancelar no devuelve lo gastado.") % mt.cupos(), 11, Tema.TEXTO_SUAVE))
	var cupo := Tema.etiqueta(Idioma.t("En curso: %d de %s") % [mt.activos().size(), Tema.cuantos(mt.cupos(), "programa", "programas")], 12, Tema.ORO, true)
	cupo.name = "CuposCiencia"
	col.add_child(cupo)
	var hab: Dictionary = motor.catalogo_leyes.get("puntos_habilidad", {}).get("nodos", {}).get("ges_ciencia", {})
	if not hab.is_empty() and not motor.mod.habilidad.comprados().has("ges_ciencia"):
		col.add_child(Tema.etiqueta(Idioma.t("El nodo «%s» del árbol de habilidades abre un segundo programa a la vez.") % Idioma.t(String(hab["nombre"])), 11, Tema.TEXTO_SUAVE))
	var lab: Dictionary = motor.catalogo_leyes.get("puntos_habilidad", {}).get("nodos", {}).get("ges_laboratorio", {})
	if not lab.is_empty() and not motor.mod.habilidad.comprados().has("ges_laboratorio"):  # §R14
		col.add_child(Tema.etiqueta(Idioma.t("El nodo «%s» abre un tercer programa a la vez y la rama Frontera.") % Idioma.t(String(lab["nombre"])), 11, Tema.TEXTO_SUAVE))
	var ramas: Dictionary = cfg["ramas"]
	for rama in ramas:
		col.add_child(Tema.etiqueta(String(ramas[rama]).to_upper(), 10, Tema.ORO, true))
		for t: Dictionary in cfg["catalogo"]:
			if String(t["rama"]) == String(rama):
				col.add_child(_fila(motor, t, avisar, al_cambio))
	col.add_child(FilasUI.nota("Programas, plazos y costos ilustrativos."))
	return FilasUI.tarjeta(col, Tema.PANEL, Color(0, 0, 0, 0))


static func _fila(motor: MotorTurno, t: Dictionary, avisar: Callable, al_cambio: Callable) -> Control:
	var mt := motor.mod.tecnologias
	var id := String(t["id"])
	var est := mt.estado_de(id)
	var costo := Idioma.t("≈ US$%d M") % roundi(UnidadFiscal.a_musd(motor.catalogo_leyes, float(t["costo_fiscal_semanal"])))
	var linea := ""
	match est:
		"completa":
			linea = Idioma.t("Completada")
		"activa":
			linea = Idioma.t("En curso · faltan %s · tocar para cancelar") % Tema.cuantos(mt.semanas_restantes(id), "semana", "semanas")
		"bloqueada":
			linea = Idioma.t("Requiere: %s") % ", ".join(_tr(mt.faltan(id)))  # §R14: qué falta, con nombre
		_:
			linea = Idioma.t("%s · %s por semana") % [Tema.cuantos(int(t["semanas"]), "semana", "semanas"), costo]
	var detalle := Idioma.t(String(t.get("texto", "")))
	var eco: Dictionary = t.get("reglas", {}).get("economia_semanal", {})
	if not eco.is_empty():  # §R8: efecto económico que dura mientras la tecnología esté completa
		var nombres: Array[String] = []
		for ind in motor.catalogo_leyes["economia"]["indicadores"]:
			if eco.has(String(ind["id"])):
				nombres.append(Idioma.t(String(ind["nombre"])))
		detalle += " " + Idioma.t("Empuja cada semana: %s.") % ", ".join(nombres)
	var abre := mt.abre(id)
	if not abre.is_empty():  # §R14: qué abre cada tecnología
		detalle += " " + Idioma.t("Abre: %s.") % ", ".join(_tr(abre))
	var b := Tema.boton("%s\n%s\n%s" % [Idioma.t(String(t["nombre"])), detalle, linea], Tema.PANEL.lightened(0.08) if est == "disponible" or est == "activa" else Tema.PANEL, Tema.TEXTO if est != "bloqueada" else Tema.TEXTO_SUAVE, 12, 72)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.name = "Tec_" + id
	b.set_meta("tec", id)
	b.disabled = est == "completa" or est == "bloqueada"
	b.pressed.connect(func() -> void:
		var r := mt.cancelar(id) if mt.estado_de(id) == "activa" else mt.iniciar(id)
		if not bool(r.get("ok", false)):
			avisar.call(Razones.texto(r))
			return
		Feedback.sonar("decision")
		al_cambio.call())
	return b


static func _tr(lista: Array) -> PackedStringArray:
	var res := PackedStringArray()
	for x in lista:
		res.append(Idioma.t(String(x)))
	return res
