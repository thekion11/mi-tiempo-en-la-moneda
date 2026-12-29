class_name SeccionHistoria
extends RefCounted
## «Cambiar la historia» (§FD, modos de época; docs/EPOCAS.md «Modos»): en la pantalla final de una partida cuyo escenario trae
## `historia_siguiente` (los gobiernos de las épocas), tu resultado al lado de lo que vino después en la historia real. Con «Jugar como» o
## «Enfrentar al presidente real» dice también a quién encarnaste o a quién enfrentaste. Solo presentación: lee el escenario que viaja en el
## partido (EscenarioModos), no data/epocas, así una partida reproducida o importada se ve igual.


static func resultado(motor: MotorTurno) -> String:
	## Una frase con tu resultado: cómo terminó la partida y, con un modo de época, a quién encarnaste o enfrentaste.
	var e := motor.estado
	var esc: Variant = e.partido.get("escenario")
	var r := e.resultado_final
	var partes: Array[String] = []
	var nom := EscenarioModos.nombre_jugador(e.partido)
	var cargo := EscenarioModos.cargo_en(esc)  # una figura de la época (EpocaFiguras) no gobernaba al empezar
	if nom != "" and cargo != "":
		partes.append(Idioma.t("Jugaste como %s (%s).") % [nom, cargo])
	elif nom != "":
		partes.append(Idioma.t("Gobernaste como %s.") % nom)
	var rv := EscenarioModos.rival(esc)
	var gano := e.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "eleccion_presidencial" and bool(a["detalle"].get("electo", false)))
	if not rv.is_empty():
		partes.append((Idioma.t("Le ganaste la elección a %s.") if gano else Idioma.t("Perdiste la elección frente a %s, como en la historia real.")) % TextosEpoca.nombre(Escenario._s(rv.get("nombre"))))  # el rival va dentro de la frase: un nombre o «la candidatura que ganó la elección real»
	match e.etapa:
		"fin_mandato":
			partes.append((Idioma.t("Terminaste el periodo con %s %% de legitimidad.") if EscenarioLegitimidad.hay(esc) else Idioma.t("Terminaste el mandato con %s %% de aprobación.")) % Tema.dec(float(r.get("aprobacion", e.ind("aprobacion")))))
		"crisis":
			var fh := EscenarioFinales.historico(motor)  # R2: el final histórico de la época llegó como en la historia real
			partes.append((Idioma.t("Como en la historia real: %s.") % Idioma.t(String(fh["titulo"]))) if not fh.is_empty() else (Idioma.t("Tu gobierno cayó en la semana %d.") % e.turno_actual))
		"derrota_electoral":
			partes.append(Idioma.t("No llegaste a La Moneda: tu voto fue %s %%.") % Tema.dec(float(r.get("voto_final", 0.0))))
	for f in EscenarioFinales.evitados(motor):  # R2: «Cambiar la historia» con sentido: el final histórico que evitaste
		partes.append(Idioma.t(String(f["evitado"])))
	return " ".join(partes)


static func siguiente(motor: MotorTurno) -> String:
	## Id del gobierno de las épocas que vino después del de esta partida (EpocaModos.siguiente: el mismo que nombra «La historia real»);
	## "" en el gobierno de hoy, en un escenario que no es de las épocas (una copia editada, uno importado) o sin escenario.
	var esc: Variant = motor.estado.partido.get("escenario")
	if not Escenario.hay(esc):
		return ""
	return EpocaModos.gobierno_siguiente(EpocaModos.gobierno_del_escenario(Escenario._s((esc as Dictionary).get("id"))))


static func boton_siguiente(gid: String, al_jugar: Callable) -> Button:
	## «Jugar el gobierno siguiente» (semana del 29-dic, ítem 10): abre ese gobierno como una partida nueva de época, igual que elegirlo en
	## la lista de épocas (ListaEpocas.jugar_gobierno). No hereda nada de esta partida (deuda, aprobación, obras): lo decide el dueño
	## (docs/DECISIONES.md). Es un botón secundario: el principal del pie («Seguir tu carrera» o «Volver al inicio») no cambia.
	var g := Epoca.gobierno(Epoca.epoca_de(gid), gid)
	var texto := Idioma.t("Jugar el gobierno siguiente (desde %s)") % String(g.get("desde", "")).left(4)
	var b := PantallaFin._secundario(Tema.boton(texto, Color.TRANSPARENT, Tema.TEXTO, 13, 44))  # como «Volver al inicio»: sin relleno, borde fino
	b.name = "JugarSiguiente"
	b.pressed.connect(func() -> void: al_jugar.call(gid))
	return b


static func crear(motor: MotorTurno, al_jugar := Callable()) -> Control:
	## La sección para la lista de la pantalla final; null si el escenario no trae lo que vino después. Con `al_jugar` (recibe el id del
	## gobierno) y un gobierno siguiente en la colección, cierra con «Jugar el gobierno siguiente».
	var hist := EscenarioModos.historia(motor.estado.partido.get("escenario"))
	if hist == "":
		return null
	var v := FilasUI.col(6)
	v.name = "CambiarLaHistoria"
	v.add_child(FilasUI.titulo("Cambiar la historia"))
	for par in [["Tu partida", resultado(motor)], ["La historia real", TextosEpoca.historia(hist)]]:
		var c := FilasUI.col(2)
		c.add_child(Tema.etiqueta(String(par[0]), 11, Tema.ORO, false, 600))
		var t := Tema.etiqueta(String(par[1]), 12, Tema.TEXTO)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(t)
		v.add_child(FilasUI.tarjeta(c, Tema.PANEL))
	var sig := siguiente(motor) if al_jugar.is_valid() else ""
	if sig != "":
		v.add_child(boton_siguiente(sig, al_jugar))
	return v
