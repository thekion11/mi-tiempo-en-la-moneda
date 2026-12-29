class_name PanelRetiro
extends PanelRespuesta
## Retirar un proyecto de ley que va a perder (registro de pendientes n.º 35; dueño, 29-dic-2026: «esas 68 tambien agregalas»): los votos que
## tendrías hoy, qué pasa si lo dejas y tres maneras de retirarlo en cartas. Solo presentación: todo lo decide RetiroLey.

var _cid := ""
var _prob := 0.0


static func crear(p_motor: MotorTurno, cid: String, p_al_cambio: Callable) -> PanelRetiro:
	var p := PanelRetiro.new()
	p._cid = cid
	p._preparar("PanelRetiro", p_motor, p_al_cambio)
	return p


static func boton(motor: MotorTurno, cid: String, al_cambio: Callable, al_terminar: Callable = Callable()) -> Button:
	## «Retirar el proyecto», en oro si va camino a perder; null si no se puede. `al_terminar` corre al cerrar la hoja si se retiró.
	if not bool(motor.mod.tabla.verificar("retirar", cid, "")["ok"]):
		return null
	var pierde := RetiroLey.prob(motor, cid) < float(RetiroLey.cfg(motor.mod.tabla)["aviso_prob"])
	var b := Tema.boton("Va a perder: puedes retirarlo", Tema.ORO, Tema.TINTA, 12, 44) if pierde else Tema.boton_secundario("Retirar el proyecto", Tema.CREMA, 44)
	b.name = "Retirar_" + cid
	b.pressed.connect(func() -> void:
		var hoja := crear(motor, cid, func(t: String) -> void:
			if al_cambio.is_valid():
				al_cambio.call(t)
			if al_terminar.is_valid():
				al_terminar.call())
		_sobre(b).add_child(hoja))
	return b


static func _sobre(b: Control) -> Node:
	## La capa de la pantalla del día, para que la hoja cubra todo; sin ella (pruebas), la raíz.
	var n: Node = b
	while n != null and not n is PantallaDia:
		n = n.get_parent()
	return (n as PantallaDia)._capa if n != null else b.get_tree().root


func _abierto() -> Dictionary:
	if not bool(motor.mod.tabla.verificar("retirar", _cid, "")["ok"]):
		return {}
	_prob = RetiroLey.prob(motor, _cid)
	return {"id": _cid, "datos": {"titulo": String(motor._cartas_por_id[_cid]["titulo"]), "texto": "Mientras el Congreso no termine de votarlo puedes retirarlo: no queda rechazado y puede volver.",
			"opciones": RetiroLey.cfg(motor.mod.tabla)["opciones"]}}


func _antetitulo() -> String:
	return Idioma.t("RETIRAR UN PROYECTO DE LEY")


func _ayuda_antetitulo() -> String:
	return ""


func _escena() -> Control:
	return ArteRetiro.escena(_prob, not _res.is_empty())


func _estado_hoy() -> String:
	var ag: Dictionary = motor.catalogo_leyes["agenda"]
	var origen := true
	for p in motor.estado.agenda:
		if String(p["carta_id"]) == _cid:
			origen = String(p["etapa"]) == "primer_tramite"
	return Idioma.t("Hoy tiene %s de aprobarse. Si lo rechazan, pierdes %s de capital y esperas %s para volver a presentarlo.") % [Tema.pct(_prob * 100.0), Tema.dec(float(motor.catalogo_leyes["congreso"]["penal_capital_rechazo"])),
			Tema.cuantos(int(ag["semanas_art68_origen" if origen else "cooldown_rechazo_semanas"]), "semana", "semanas")]


func _prever(k: int) -> Dictionary:
	return RetiroLey.prever(motor, _cid, String(_dia["datos"]["opciones"][k]["id"]))


func _siglas(ids: Array) -> String:
	return ", ".join(ids.map(func(id: String) -> String: return String(motor.coalicion.partidos[id]["sigla"])))


func _nota(p: Dictionary) -> String:
	var n: Array[String] = []
	if int(p["movimientos"]) > 0:
		n.append(Idioma.t("Usa %s.") % Tema.cuantos(int(p["movimientos"]), "movimiento", "movimientos"))
	n.append_array(_efectos(p))
	if bool(p["noticia"]):
		n.append(Idioma.t("La prensa lo va a notar y puede costarte algo más en las redes."))
	n.append(Idioma.t("Puedes volver a presentarlo en %s.") % Tema.cuantos(int(p["espera"]), "semana", "semanas"))
	if String(p["razon"]) != "":
		n.append(Razones.texto({"razon": p["razon"]}))
	return " ".join(n)


func _efectos(p: Dictionary) -> Array[String]:
	var n: Array[String] = []
	if float(p["capital"]) >= 0.05:
		n.append(Idioma.t("Recuperas %s de capital de sus urgencias.") % Tema.dec(float(p["capital"])))
	n.append(Idioma.t("Aprobación %s.") % Tema.dec_signo(float(p["aprobacion"]), 1))
	if not (p["aliados"]["pide"] as Array).is_empty():
		n.append(Idioma.t("Quienes lo pedían en tu coalición (%s) quedan menos conformes: %s.") % [_siglas(p["aliados"]["pide"]), Tema.dec_signo(float(p["pide"]), 0)])
	if not (p["aliados"]["rechaza"] as Array).is_empty():
		n.append(Idioma.t("A los aliados que no lo querían (%s) les gusta: %s.") % [_siglas(p["aliados"]["rechaza"]), Tema.dec_signo(float(p["rechaza"]), 0)])
	return n


func _dibujo(k: int) -> Callable:
	return ArteRetiro.dibujar.bind(String(_dia["datos"]["opciones"][k]["id"]))


func _fichas(p: Dictionary) -> Array:
	var f := []
	if int(p["movimientos"]) > 0:
		f.append([Tema.cuantos(int(p["movimientos"]), "movimiento", "movimientos"), -1 if String(p["razon"]) != "" else 0])
	if float(p["capital"]) >= 0.05:
		f.append([Idioma.t("Capital +%s") % Tema.dec(float(p["capital"])), 1])
	if int(p["espera"]) < int(RetiroLey.cfg(motor.mod.tabla)["espera_semanas"]):
		f.append([Idioma.t("Vuelve en %d sem") % int(p["espera"]), 1])
	if bool(p["noticia"]):
		f.append([Idioma.t("Sale en la prensa"), -1])
	f.append([Idioma.t("Aprob. %s") % Tema.dec_signo(float(p["aprobacion"]), 1), -1])
	if not (p["aliados"]["pide"] as Array).is_empty():
		f.append([Idioma.t("Aliados %s") % Tema.dec_signo(float(p["pide"]), 0), -1])
	elif not (p["aliados"]["rechaza"] as Array).is_empty():
		f.append([Idioma.t("Aliados %s") % Tema.dec_signo(float(p["rechaza"]), 0), 1])
	return f


func _si_no_respondes() -> String:
	return Idioma.t("Si no, sigue su camino y se vota.")


func _responder(k: int) -> Dictionary:
	return motor.mod.tabla.decidir("retirar", _cid, String(_dia["datos"]["opciones"][k]["id"]))


func _como_salio() -> Array:
	return [Idioma.t("Proyecto retirado"), Tema.ORO]


func _lo_que_movio() -> Array[String]:
	return _efectos(_res)


func _consejo() -> String:
	return Idioma.t("Puedes volver a presentarlo en %s, con más votos o en una versión reducida.") % Tema.cuantos(int(_res["espera"]), "semana", "semanas")
