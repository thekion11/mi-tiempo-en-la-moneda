class_name DilemaEntrada
extends RefCounted
## Dilema de entrada de un escenario (dueño, 23-dic-2026: «Las cinco, en orden»; docs/DECISIONES.md §C5-4): cada escenario del juego abre
## con una decisión difícil el primer día de gobierno, y se ve antes de elegirlo. Es un evento normal del escenario (EscenarioEventos) cuyo
## id termina en «_dilema», así que un escenario del editor también puede traer el suyo. Aquí solo se muestra: en la tarjeta de la lista y
## en la hoja de inicio, con «Decidir ya», que entra directo a ese día con un partido listo. Solo presentación.

const FIN := "_dilema"


static func de(esc: Variant) -> Dictionary:
	## El evento del dilema del escenario, o {}.
	if not Escenario.hay(esc) or not (esc as Dictionary).get("eventos") is Array:
		return {}
	for ev in esc["eventos"]:
		if ev is Dictionary and str(ev.get("id", "")).ends_with(FIN) and ev.get("opciones") is Array and not (ev["opciones"] as Array).is_empty():
			return ev
	return {}


static func primero(evs: Array[Dictionary]) -> Array[Dictionary]:
	## Copia de los eventos de la semana con el dilema del escenario adelante (el catálogo del juego puede traer otro para ese día).
	var res: Array[Dictionary] = []
	res.assign(evs.filter(func(e: Dictionary) -> bool: return str(e.get("id", "")).ends_with(FIN)))
	res.append_array(evs.filter(func(e: Dictionary) -> bool: return not str(e.get("id", "")).ends_with(FIN)))
	return res


static func linea(esc: Variant) -> Label:
	## «Primera decisión: Siete partidos, seis sillas» para la tarjeta de la lista; null si no hay.
	var ev := de(esc)
	if ev.is_empty():
		return null
	var l := Tema.etiqueta(Idioma.t("Primera decisión: %s") % Idioma.t(str(ev.get("titulo", ""))), 12, Tema.CREMA, false, 600)
	l.name = "Dilema"
	return l


static func tarjeta(esc: Variant, al_decidir: Callable) -> Control:
	## Tarjeta de la hoja de inicio: el dilema completo y «Decidir ya»; null si el escenario no trae.
	var ev := de(esc)
	if ev.is_empty():
		return null
	var c := FilasUI.col(6)
	c.add_child(Tema.etiqueta(Idioma.t("TU PRIMERA DECISIÓN"), 10, Tema.ORO, true))
	c.add_child(Tema.etiqueta(Idioma.t(str(ev.get("titulo", ""))), 17, Tema.TEXTO, true))
	c.add_child(Tema.etiqueta(Idioma.t(str(ev.get("descripcion", ""))), 13, Tema.TEXTO_SUAVE))
	var b := Tema.boton(Idioma.t("Decidir ya"), Tema.ORO, Tema.TINTA, 15, 52)
	b.name = "DecidirYa"
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(al_decidir)
	c.add_child(b)
	c.add_child(Tema.etiqueta(Idioma.t("Entras directo a ese día, con un partido y un gabinete ya armados. Si prefieres armar los tuyos, elige abajo."), 11, Tema.TEXTO_SUAVE))
	var t := FilasUI.tarjeta(c, Tema.PANEL)
	t.name = "DilemaEntrada"
	return t
