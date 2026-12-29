class_name BalanceCampanaUI
extends VBoxContainer
## Lo que te dio la campaña, en la noche de la elección (docs/DECISIONES.md): dos cartas, la jugada que más votos te dejó y la que más te costó (o
## menos te dio), y al tocarlas la lista completa. Las cifras son de BalanceCampana (sim/). Solo presentación.

const CERO := 0.005  # menos que esto se lee como cero

var motor: MotorTurno


static func crear(p_motor: MotorTurno) -> BalanceCampanaUI:
	## null si no hiciste nada en la campaña.
	var x := BalanceCampana.extremos(p_motor) if p_motor != null else {}
	if x.is_empty():
		return null
	var v := BalanceCampanaUI.new()
	v.name = "BalanceCampana"
	v.motor = p_motor
	v.add_theme_constant_override("separation", 6)
	var mesa := GridContainer.new()  # los encabezados en una fila y las cartas en otra: quedan parejas aunque uno ocupe dos líneas
	mesa.columns = x.size()
	mesa.add_theme_constant_override("h_separation", 8)
	mesa.add_theme_constant_override("v_separation", 3)
	var lista := v._lista()
	var ver := Tema.boton(Idioma.t("Ver todo lo que hiciste"), FilasUI.HONDO, Tema.TEXTO_SUAVE, 12, Tema.TACTIL)
	ver.name = "VerBalance"
	ver.mouse_filter = Control.MOUSE_FILTER_PASS  # deslizar el dedo encima mueve la pantalla
	var alternar := func() -> void:
		lista.visible = not lista.visible
		ver.text = Idioma.t("Ocultar la lista") if lista.visible else Idioma.t("Ver todo lo que hiciste")
		if lista.visible:
			v._mostrar(ver)
	for k: String in ["mejor", "peor"]:
		if x.has(k):
			mesa.add_child(v._encabezado(k, x[k]))
	for k: String in ["mejor", "peor"]:
		if x.has(k):
			mesa.add_child(v._carta(k, x[k], alternar))
	v.add_child(mesa)
	ver.pressed.connect(alternar)
	v.add_child(ver)
	v.add_child(lista)
	return v


func _mostrar(desde: Control) -> void:
	## La lista recién abierta queda a la vista: la pantalla sube hasta su botón.
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	var n: Node = get_parent()
	while n != null and not n is ScrollContainer:
		n = n.get_parent()
	if n != null:
		(n as ScrollContainer).scroll_vertical += int(desde.global_position.y - (n as ScrollContainer).global_position.y)


func _encabezado(k: String, f: Dictionary) -> Control:
	var resta := float(f["puntos"]) < -CERO
	var cab := Idioma.t("Lo que más te dio") if k == "mejor" else (Idioma.t("Lo que más te costó") if resta else Idioma.t("Lo que menos te dio"))
	var l := Tema.etiqueta(cab, 12, Tema.ORO, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_END
	return l


func _carta(k: String, f: Dictionary, al_tocar: Callable) -> Control:
	var resta := float(f["puntos"]) < -CERO
	var que := ArteCampana.motivo(f)
	var c := CartaMano.crear("Balance_" + k, nombre(f), func(lienzo: Control, t: float) -> void: ArteCampana.dibujar(lienzo, t, que))
	var fichas := [[puntos(float(f["puntos"])), -1 if resta else (1 if float(f["puntos"]) > CERO else 0)]]
	if absf(float(f["en_region"])) >= 0.05:
		fichas.append([Idioma.t("%s en su región") % Tema.dec_signo(float(f["en_region"])), 0])
	if String(f["opcion"]) != "":
		fichas.append([Idioma.t("«%s»") % Idioma.t(String(f["opcion"])), 0])
	fichas.append([Idioma.t("Salió mal") if bool(f["mal"]) else Idioma.t("Semana %d") % int(f["sem"]), -1 if bool(f["mal"]) else 0])
	c.poner(fichas, false)
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.tocada.connect(al_tocar)
	return c


func _lista() -> Control:
	var v := FilasUI.col(4)
	v.name = "ListaBalance"
	v.visible = false
	for f in BalanceCampana.filas(motor):
		var texto := nombre(f)
		if bool(f["propia"]):
			texto = Idioma.t("Semana %d") % int(f["sem"]) + " · " + texto
		if String(f["opcion"]) != "":
			texto += ": " + Idioma.t("«%s»") % Idioma.t(String(f["opcion"]))
		if bool(f["mal"]):
			texto += ". " + Idioma.t("Salió mal")
		if bool(f["tope"]):
			texto += ". " + Idioma.t("Llegaste al tope de la campaña")
		v.add_child(_linea(texto, float(f["puntos"]), _cifra(float(f["puntos"]))))
	var suma := BalanceCampana.total(motor)
	v.add_child(FilasUI.separador())
	var total := _linea(Idioma.t("Total de tu campaña"), suma, Tema.dec_signo(suma), true)
	total.name = "TotalBalance"
	v.add_child(total)
	v.add_child(Tema.etiqueta(Idioma.t("En puntos de voto del país. Lo que ganas en una región pesa según cuánta gente vive allí."), 11, Tema.TEXTO_SUAVE))
	return v


func _linea(texto: String, x: float, cifra: String, fuerte: bool = false) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var l := Tema.etiqueta(texto, 12, Tema.TEXTO, false, 700 if fuerte else 400)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var p := Tema.etiqueta_corta(cifra, 13, Tema.mal() if x < -CERO else (Tema.bien() if x > CERO else Tema.TEXTO_SUAVE), true)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(p)
	return h


func nombre(f: Dictionary) -> String:
	## «Spot: El país que viene», «Acto masivo · Ñuble», el título de la decisión o el debate.
	var cfg: Dictionary = motor.catalogo_leyes["campana_activa"]
	var region := "" if String(f["region"]) == "" else " · " + Idioma.t(String(Datos.por_id(motor.regiones.catalogo, String(f["region"])).get("nombre", f["region"])))
	match String(f["tipo"]):
		"spot":
			return Idioma.t("Spot: %s") % Idioma.t(String(Datos.por_id(cfg["spot"]["mensajes"], String(f["id"])).get("nombre", "")))
		"terreno":
			return Idioma.t(String(Datos.por_id(cfg["terreno"], String(f["id"])).get("nombre", ""))) + region
		"debate":
			return Idioma.t(String({"ganado": "Debate ganado", "perdido": "Debate perdido", "empate": "Debate empatado", "rechazo": "No fuiste al debate", "silla_vacia": "No fuiste al debate"}.get(String(f["id"]), "El debate")))
		"maquinaria":
			return Idioma.t("La maquinaria de tu partido")
		"oposicion":
			return Idioma.t("Tu tiempo en la oposición")
	return Idioma.t(String(f["titulo"])).get_slice(" (", 0) + region  # sin la aclaración entre paréntesis del medio


static func puntos(x: float) -> String:
	return Idioma.t("No dejó votos") if absf(x) < CERO else Idioma.t("%s puntos") % _cifra(x)


static func _cifra(x: float) -> String:
	## Con dos decimales si con uno se vería como cero.
	if absf(x) < CERO:
		return "0"
	return Tema.dec_signo(x, 2 if absf(x) < 0.05 else 1)
