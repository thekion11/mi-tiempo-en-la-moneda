class_name Despacho
extends RefCounted
## «Despacho» (§FB, dueño 12-dic-2026: «recomiendo que las cosas de mini menus pasen a ser una animacion de charla con los personajes ...
## asi el jugador no anda buscando donde estan las cosas»). Un botón redondo con la cara del jefe de gabinete abre una charla: cada área del
## gobierno es una carta con su personaje y una línea directa del estado de hoy; al elegirla, ese personaje cuenta lo importante en una o dos
## frases y ofrece, también como cartas, ir al menú que corresponde. Solo presentación: abre las mismas pantallas de siempre.


static func boton(d: PantallaDia) -> Button:
	## Botón redondo de 54 px con la cara del jefe de gabinete (para la columna de accesos del mapa).
	var b := Barras.boton_redondo("person")
	for h in b.get_children():
		h.queue_free()
	b.name = "AccesoDespacho"
	b.tooltip_text = "Despacho: habla con tu equipo y ve directo a lo que necesitas"
	var cara := PersonajePixel.new()  # la cabeza del jefe de gabinete (24 × 24 a 2 px), con su ánimo en la partida
	cara.name = "Cara"
	cara.nombre = String(Elenco.de("jefe_gabinete")["nombre"])
	cara.rol = "jefe_gabinete"
	cara.encuadre = "cara"
	cara.escala = 2
	cara.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cara.position = Vector2(3, 3)  # centrada en el botón de 54 px
	cara.emocion_de_estado()
	b.add_child(cara)
	b.pressed.connect(func() -> void: abrir(d))
	return b


static func nombre_ministro(motor: MotorTurno, categoria: String) -> String:
	## Nombre del ministro titular de esa área en la partida ("" si no hay gabinete).
	if motor.estado.etapa != "gobierno":
		return ""
	var id := motor.gabinete.titular(categoria)
	return String(motor.catalogo_ministros.get(id, {}).get("alias", "")) if id != "" else ""


static func areas(motor: MotorTurno) -> Array[Dictionary]:
	## Las áreas con las que se puede hablar hoy: {id, rol, categoria, titulo, estado}. El estado es una frase corta con cifras de hoy.
	var e := motor.estado
	var out: Array[Dictionary] = []
	var gob := e.etapa == "gobierno"
	if gob:
		var f := motor.mod.fondo.resumen()
		out.append({"id": "hacienda", "rol": "hacienda", "categoria": "hacienda", "titulo": "Hacienda",
			"estado": "Caja fiscal %s de 100%s." % [Tema.dec(e.ind("fiscal"), 0), " · FEES %s" % Tema.dec(float(f["monto"]), 1) if bool(f.get("activo", false)) else ""]})
	var ag := motor.agenda.estado_agenda()
	out.append({"id": "congreso", "rol": "congreso", "categoria": "", "titulo": "Congreso",
		"estado": ("%d %s en trámite%s." % [int(ag["en_tramite"]), "ley" if int(ag["en_tramite"]) == 1 else "leyes", ", sin tope por tu mayoría" if int(ag["maximo"]) < 0 else ""]) if gob else "Votaciones y bancadas."})
	if motor.redes.activa():
		out.append({"id": "redes", "rol": "redes", "categoria": "", "titulo": "Redes sociales",
			"estado": "%d %s nuevas · %s" % [motor.redes.muro().size(), "publicación" if motor.redes.muro().size() == 1 else "publicaciones", "te queda la interacción de la semana" if motor.redes.restantes() > 0 else "ya usaste la interacción de la semana"]})
	if gob:
		var n_emp: int = motor.mod.empresas.empresas().size()
		var cola: int = motor.mod.cola_empresas.total()
		out.append({"id": "empresas", "rol": "empresas", "categoria": "", "titulo": "Empresas del Estado",
			"estado": "%s%s." % [Tema.cuantos(n_emp, "empresa", "empresas"), " · %d %s en cola" % [cola, "decisión" if cola == 1 else "decisiones"] if cola > 0 else ""]})
		var max_d := int(motor.catalogo_leyes["delegacion"]["max_por_turno"])
		out.append({"id": "gabinete", "rol": "jefe_gabinete", "categoria": "", "titulo": "Gabinete y equipo",
			"estado": "Puedes delegar %d de %d cartas esta semana." % [maxi(0, max_d - e.delegadas_turno), max_d]})
	if CadenaDebateUI.visible(motor):
		out.append({"id": "cadena", "rol": "vocera", "categoria": "", "titulo": "Cadena nacional y debates", "estado": CadenaDebateUI.estado_corto(motor)})
	if Desbloqueos.visible(motor, "mundo"):
		out.append({"id": "mundo", "rol": "mundo", "categoria": "", "titulo": "Mundo", "estado": "Países, visitas de Estado y organismos."})
	out.append({"id": "partido", "rol": "vocera", "categoria": "", "titulo": "Partido y personaje", "estado": "Tu partido, tu legado y tus habilidades."})
	return out


static func abrir(d: PantallaDia) -> DialogoPersonaje:
	## Primera charla: el jefe de gabinete pregunta con quién hablar; cada área es una carta.
	var motor := d.motor
	var ops: Array = []
	for a in areas(motor):
		var area: Dictionary = a
		var quien := Elenco.con_nombre(String(area["rol"]), nombre_ministro(motor, String(area["categoria"])) if String(area["categoria"]) != "" else "")
		ops.append({"texto": String(area["titulo"]), "detalle": String(area["estado"]), "cara": {"nombre": quien["nombre"], "rol": quien["rol"]},
			"accion": func() -> void: hablar(d, area)})
	var saludo := "¿Con quién quiere hablar? Le resumo lo de hoy de cada área." if motor.estado.etapa == "gobierno" else "¿Con quién quiere hablar?"
	return DialogoPersonaje.abrir(d._capa, [Elenco.linea("jefe_gabinete", saludo)], ops)


static func hablar(d: PantallaDia, area: Dictionary) -> DialogoPersonaje:
	## Segunda charla: el personaje del área dice lo importante y ofrece ir a su menú (y, si aplica, una acción directa).
	var motor := d.motor
	var rol := String(area["rol"])
	var nombre := nombre_ministro(motor, String(area["categoria"])) if String(area["categoria"]) != "" else ""
	var lineas: Array = []
	for t in frases(motor, String(area["id"])):
		lineas.append(Elenco.linea(rol, String(t), nombre))
	lineas.append_array(LineasPersonajes.de_area(motor, String(area["id"])))  # los ministros hablan según su ánimo y lo que recuerdan
	return DialogoPersonaje.abrir(d._capa, lineas, opciones(d, String(area["id"])))


static func frases(motor: MotorTurno, id: String) -> Array[String]:
	## Una o dos frases directas, con cifras de hoy, para cada área.
	var e := motor.estado
	var out: Array[String] = []
	match id:
		"hacienda":
			var f := motor.mod.fondo.resumen()
			var fis := e.ind("fiscal")
			var cri := float(motor.catalogo_leyes["dinamica"]["fiscal_critico"])
			if fis < cri:
				out.append("La caja está en %s, bajo la zona crítica de %s: cada semana así baja tu aprobación." % [Tema.dec(fis, 0), Tema.dec(cri, 0)])
				out.append(AsistenteSemana.sin_caja(motor))
			else:
				out.append("La caja está en %s de 100. Lo que pase de 100 se guarda en el FEES, que hoy tiene %s y rinde cada semana." % [Tema.dec(fis, 0), Tema.dec(float(f.get("monto", 0.0)), 1)])
			if motor.economia.tiene("deuda"):
				out.append("La deuda pública va en %s %% del PIB y el crecimiento en %s %%." % [Tema.dec(motor.economia.valor("deuda")), Tema.dec(motor.economia.valor("crecimiento"))])
		"congreso":
			var ag := motor.agenda.estado_agenda()
			out.append("Tienes %d %s en trámite." % [int(ag["en_tramite"]), "ley" if int(ag["en_tramite"]) == 1 else "leyes"] + (" Con tu mayoría en ambas cámaras puedes presentar todas las que quieras." if int(ag["maximo"]) < 0 else " Sin mayoría propia puedes tener hasta %d a la vez." % int(ag["maximo"])))
			out.append_array(frases_bancadas(motor))
		"redes":
			out.append("Hay %d publicaciones nuevas sobre el gobierno. %s" % [motor.redes.muro().size(), "Puedes responder una o publicar algo propio esta semana." if motor.redes.restantes() > 0 else "Ya usaste la interacción de esta semana."])
		"empresas":
			var b: Dictionary = motor.mod.construccion.bono()
			out.append("Administramos %d empresas. Puedes dejar decisiones en cola: se hacen solas, una por semana y empresa, cuando hay caja." % motor.mod.empresas.empresas().size())
			if float(b["velocidad"]) > 0.0:
				out.append("Nuestras constructoras aceleran las obras un %s %% y bajan los retrasos un %s %%." % [Tema.dec(float(b["velocidad"]) * 100.0, 0), Tema.dec(float(b["calidad"]) * 100.0, 0)])
			else:
				out.append("Si creas una constructora o un banco de suelo, las obras avanzan más rápido y con menos retrasos.")
		"gabinete":
			out.append("Esta semana puedes delegar hasta %d cartas en tus ministros sin gastar movimientos; cada uno puede fallar según su competencia." % int(motor.catalogo_leyes["delegacion"]["max_por_turno"]))
		"mundo":
			out.append("Las visitas de Estado son misiones con objetivo: elige un país y cumple lo que te pide para mejorar la relación.")
		"partido":
			out.append("Aquí ves tu partido, el legado de tu carrera y las habilidades de tu personaje.")
		"cadena":
			out.append(CadenaDebateUI.estado_corto(motor) + " Cada tono le llega distinto a cada sector: sindicatos, gremios, oposición, prensa, tu partido, alcaldes.")
	return out


static func frases_bancadas(motor: MotorTurno) -> Array[String]:
	## Bancadas, socios que amenazan y plebiscito en curso, en una o dos frases (15-dic-2026).
	var out: Array[String] = []
	var n := motor.mod.bancadas.negociables().size()
	if n > 0:
		out.append("Hay %s por votar: antes de la votación puedes negociar con las bancadas un cargo, una obra o un cambio." % Tema.cuantos(n, "proyecto", "proyectos"))
	for id in motor.estado.coalicion:
		if not motor.mod.tension.amenaza(String(id)).is_empty():
			out.append("%s amenaza con irse de la coalición: respóndele en Gabinete, pestaña Coalición." % String(motor.coalicion.partidos[id]["sigla"]))
	if motor.mod.plebiscito.en_campana():
		var pm := motor.mod.plebiscito.promedio()
		out.append("Plebiscito en campaña: el Sí va en %s %% en las encuestas." % Tema.dec(pm, 0) if pm >= 0.0 else "Plebiscito en campaña: la primera encuesta sale esta semana.")
	return out


static func opciones(d: PantallaDia, id: String) -> Array:
	## Cartas de acción del área: la primera lleva a su menú.
	var motor := d.motor
	var avisar := func(t: String) -> void: d._avisar(t)
	var cambio := func() -> void:
		d.accion_hecha.emit()
		d._refrescar()
	match id:
		"hacienda":
			return [{"texto": "Abrir Hacienda", "detalle": "Impuestos, presupuesto, subsidios y el informe económico.", "accion": func() -> void: HojasGestion.abrir(d._zona_panel, "hacienda", motor, avisar, cambio)}]
		"congreso":
			var ops_c: Array = [{"texto": "Ir al Congreso", "detalle": "Agenda legislativa, votaciones y facultades.", "accion": func() -> void: d._abrir_panel("congreso")}]
			var neg := motor.mod.bancadas.negociables()
			if not neg.is_empty():  # bancadas (15-dic-2026): directo a la negociación del primer proyecto por votar
				var cid := String(neg[0]["carta_id"])
				ops_c.append({"texto": "Negociar votos", "detalle": "Bancadas que aún pueden votar «%s»." % String(neg[0]["titulo"]), "accion": func() -> void:
					SeccionBancadas.abierto = cid
					d._abrir_panel("congreso")})
			if motor.mod.plebiscito.en_campana():
				ops_c.append({"texto": "Campaña del plebiscito", "detalle": "Encuestas y la acción de campaña de la semana.", "accion": func() -> void: d._abrir_panel("congreso")})
			return ops_c
		"redes":
			var ops_r: Array = [{"texto": "Abrir las redes", "detalle": "El muro de la semana: responde o publica.", "accion": func() -> void: Despacho.ir_nacion(d, 2)}]
			if motor.mod.prensa.activa():  # prensa y encuestas viven junto al muro (14-dic-2026)
				ops_r.append({"texto": "Leer la prensa", "detalle": "Titulares de la semana según cada medio y encuestas.", "accion": func() -> void:
					PanelPrensa.pestana_inicial = 1
					Despacho.ir_nacion(d, 2)})
			return ops_r
		"empresas":
			return [{"texto": "Ver las empresas", "detalle": "Mejoras, cola de decisiones, modelos y resultados.", "accion": func() -> void: PantallaEmpresas.abrir(d._capa, motor)}]
		"gabinete":
			var ops: Array = [{"texto": "Abrir el gabinete", "detalle": "Ministros, equipo, coalición y nombramientos.", "accion": func() -> void: d._abrir_panel("gabinete")}]
			for mid in (motor.mod.profundidad.destacados(2) if motor.estado.etapa == "gobierno" else []):
				var quien := String(mid)
				ops.append({"texto": "Hablar con %s" % String(motor.catalogo_ministros[quien]["alias"]), "detalle": LineasPersonajes.resumen_ficha(motor, quien),
					"accion": func() -> void: DialogoPersonaje.abrir(d._capa, LineasPersonajes.charla(motor, quien))})
			return ops
		"mundo":
			return [{"texto": "Abrir Mundo", "detalle": "Países, organismos y acuerdos.", "accion": func() -> void: Despacho.ir_nacion(d, 4)}]
		"cadena":
			return CadenaDebateUI.opciones_despacho(d)
		"partido":
			return [{"texto": "Abrir Partido", "detalle": "Partido, legado y personaje.", "accion": func() -> void: HojasGestion.abrir(d._zona_panel, "partido", motor, avisar, cambio)}]
	return []


static func ir_nacion(d: PantallaDia, vista: int) -> void:
	## Abre Nación en una de sus vistas (0 Chile, 1 Continente, 2 Redes, 3 Campaña, 4 Mundo).
	d.set_meta("vista_nacion", vista)
	d._abrir_panel("nacion")
	d.remove_meta("vista_nacion")
