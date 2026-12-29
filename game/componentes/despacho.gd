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
		out.append({"id": "hacienda", "rol": "hacienda", "categoria": "hacienda", "titulo": Idioma.t("Hacienda"),
			"estado": Idioma.t("Caja fiscal %s de 100%s.") % [Tema.dec(e.ind("fiscal"), 0), Idioma.t(" · FEES %s") % Tema.dec(float(f["monto"]), 1) if bool(f.get("activo", false)) else ""]})
	var ag := motor.agenda.estado_agenda()
	out.append({"id": "congreso", "rol": "congreso", "categoria": "", "titulo": Idioma.t("Congreso"),
		"estado": (Idioma.t("%d %s en trámite%s.") % [int(ag["en_tramite"]), Idioma.t("ley") if int(ag["en_tramite"]) == 1 else Idioma.t("leyes"), Idioma.t(", sin tope por tu mayoría") if int(ag["maximo"]) < 0 else ""]) if gob else Idioma.t("Votaciones y bancadas.")})
	if motor.redes.activa():
		out.append({"id": "redes", "rol": "redes", "categoria": "", "titulo": Idioma.t("Redes sociales"),
			"estado": Idioma.t("%d %s nuevas · %s") % [motor.redes.muro().size(), Idioma.t("publicación") if motor.redes.muro().size() == 1 else Idioma.t("publicaciones"), Idioma.t("te queda la interacción de la semana") if motor.redes.restantes() > 0 else Idioma.t("ya usaste la interacción de la semana")]})
	if gob:
		var n_emp: int = motor.mod.empresas.empresas().size()
		var cola: int = motor.mod.cola_empresas.total()
		out.append({"id": "empresas", "rol": "empresas", "categoria": "", "titulo": Idioma.t("Empresas del Estado"),
			"estado": "%s%s." % [Tema.cuantos(n_emp, "empresa", "empresas"), Idioma.t(" · %d %s en cola") % [cola, Idioma.t("decisión") if cola == 1 else Idioma.t("decisiones")] if cola > 0 else ""]})
		var max_d := int(motor.catalogo_leyes["delegacion"]["max_por_turno"])
		out.append({"id": "gabinete", "rol": "jefe_gabinete", "categoria": "", "titulo": Idioma.t("Gabinete y equipo"),
			"estado": Idioma.t("Puedes delegar %d de %d cartas esta semana.") % [maxi(0, max_d - e.delegadas_turno), max_d]})
	if SalaCrisisUI.pendiente(motor):  # crisis mayor abierta esta semana: la sala va primero
		out.insert(0, {"id": "crisis", "rol": "jefe_gabinete", "categoria": "", "titulo": Idioma.t("Sala de crisis"), "estado": Idioma.t("Hay decisiones pendientes: si no decides esta semana, se resuelven solas.")})
	if gob and PanelImprevisto.titulo(motor) != "":  # la obra de una de tus líneas, detenida (27-dic-2026)
		out.insert(0, {"id": "imprevisto", "rol": "jefe_gabinete", "categoria": "", "titulo": Idioma.t("Imprevisto en la obra"), "estado": "%s. %s" % [PanelImprevisto.titulo(motor), PanelImprevisto.plazo(motor)]})
	if gob and PanelDiaRed.titulo(motor) != "":  # un día difícil en una de tus líneas (27-dic-2026)
		out.insert(0, {"id": "dia_red", "rol": "jefe_gabinete", "categoria": "", "titulo": Idioma.t("Día difícil en tu red"), "estado": Idioma.t("%s. Si no respondes esta semana, sale mal solo.") % PanelDiaRed.titulo(motor)})
	if CadenaDebateUI.visible(motor):
		out.append({"id": "cadena", "rol": "vocera", "categoria": "", "titulo": Idioma.t("Cadena, prensa y debates"), "estado": CadenaDebateUI.estado_corto(motor)})
	if motor.mod.nemesis.visible():  # rival con nombre (r13): su fuerza de un vistazo
		var nm := motor.mod.nemesis
		out.append({"id": "rival", "rol": "vocera", "categoria": "", "titulo": Idioma.t("Tu rival: %s") % String(nm.ficha()["nombre"]),
			"estado": Idioma.t("Fuerza %d de 100 · %s.") % [roundi(nm.fuerza()), Idioma.t(String(TarjetaRival.NIVELES.get(nm.nivel(), "")))]})
	if gob and motor.mod.facc.activo() and not motor.mod.facc.estado().is_empty():  # facciones de tu partido (r16)
		out.append({"id": "facciones", "rol": "vocera", "categoria": "", "titulo": Idioma.t("Facciones de tu partido"), "estado": PanelFacciones.estado_corto(motor)})
	if gob and PanelIndulto.visible_en(motor):  # carpetas de indulto (§IN)
		out.append({"id": "indultos", "rol": "jefe_gabinete", "categoria": "", "titulo": Idioma.t("Carpeta de Justicia"), "estado": PanelIndulto.estado_corto(motor)})
	if gob and motor.estado.lineas_jugador.any(func(l: Dictionary) -> bool: return motor.mod.metro.funciona(String(l["id"]))):  # tus líneas con pasajeros (26-dic-2026)
		out.append({"id": "metro", "rol": "jefe_gabinete", "categoria": "", "titulo": Idioma.t("Tu red de transporte"), "estado": PanelLinea.estado_corto(motor)})
	if gob and PanelCiudadanos.visible_en(motor):  # cartas de los vecinos (§VC)
		out.append({"id": "ciudadanos", "rol": "vocera", "categoria": "", "titulo": Idioma.t("Cartas a La Moneda"), "estado": PanelCiudadanos.estado_corto(motor)})
	if gob and motor.mod.bc.activo() and not motor.mod.bc.estado().is_empty():  # Banco Central (r16)
		out.append({"id": "banco_central", "rol": "hacienda", "categoria": "hacienda", "titulo": Idioma.t("Banco Central"), "estado": PanelBancoCentral.estado_corto(motor)})
	if gob and motor.mod.tabla.activo() and not motor.mod.tabla.estado().is_empty():  # tabla de la sala y comisiones (r17)
		out.append({"id": "tabla", "rol": "jefe_gabinete", "categoria": "", "titulo": Idioma.t("Tabla y comisiones"), "estado": PanelTabla.estado_corto(motor)})
	if gob and motor.mod.foco.ofrecido():  # foco de la semana (r17): solo en las semanas sin decisiones en pantalla
		out.append({"id": "foco", "rol": "vocera", "categoria": "", "titulo": Idioma.t("Foco de la semana"), "estado": PanelFoco.estado_corto(motor)})
	if gob and motor.mod.noche.activo():  # La Moneda de noche (r18): quién te busca esta noche y tu gente
		out.append({"id": "noche", "rol": "jefe_gabinete", "categoria": "", "titulo": Idioma.t("La Moneda de noche"), "estado": PanelNoche.estado_corto(motor)})
	if gob and not motor.mod.giras.cfg().is_empty():  # giras regionales (r13)
		out.append({"id": "gira", "rol": "jefe_gabinete", "categoria": "", "titulo": Idioma.t("Giras regionales"), "estado": PanelGira.estado_corto(motor)})
	if Desbloqueos.visible(motor, "mundo"):
		out.append({"id": "mundo", "rol": "mundo", "categoria": "", "titulo": Idioma.t("Mundo"), "estado": Idioma.t("Países, visitas de Estado y organismos.")})
	out.append({"id": "partido", "rol": "vocera", "categoria": "", "titulo": Idioma.t("Partido y personaje"), "estado": Idioma.t("Tu partido, tu legado y tus habilidades.")})
	return out


static func abrir(d: PantallaDia) -> DialogoPersonaje:
	## Primera charla: el jefe de gabinete pregunta con quién hablar; cada área es una carta.
	var motor := d.motor
	var ops: Array = []
	for a in areas(motor):
		var area: Dictionary = a
		var quien := Elenco.con_nombre(String(area["rol"]), nombre_ministro(motor, String(area["categoria"])) if String(area["categoria"]) != "" else "")
		ops.append({"texto": Idioma.t(String(area["titulo"])), "detalle": String(area["estado"]), "cara": {"nombre": quien["nombre"], "rol": quien["rol"]},
			"accion": func() -> void: hablar(d, area)})
	var saludo := Idioma.t("¿Con quién quiere hablar? Le resumo lo de hoy de cada área.") if motor.estado.etapa == "gobierno" else Idioma.t("¿Con quién quiere hablar?")
	return DialogoPersonaje.abrir(d._capa, [Elenco.linea("jefe_gabinete", saludo)], ops)


static func hablar(d: PantallaDia, area: Dictionary) -> DialogoPersonaje:
	## Segunda charla: el personaje del área dice lo importante y ofrece ir a su menú (y, si aplica, una acción directa).
	var motor := d.motor
	var rol := String(area["rol"])
	var nombre := nombre_ministro(motor, String(area["categoria"])) if String(area["categoria"]) != "" else ""
	var lineas: Array = []
	var voz := clave_voz(motor, area)
	for t in frases(motor, String(area["id"])):  # lo informativo, dicho con la voz de quien atiende el área (la primera frase lleva su apertura)
		lineas.append(Elenco.linea(rol, VozEscrita.adornar(voz, String(t), motor.eventos.semana_abs()) if lineas.is_empty() else String(t), nombre))
	lineas.append_array(VozEscrita.de_area(motor, String(area["id"])))  # los ministros hablan con su voz, según su ánimo y lo que recuerdan
	return DialogoPersonaje.abrir(d._capa, lineas, opciones(d, String(area["id"])))


static func clave_voz(motor: MotorTurno, area: Dictionary) -> String:
	## Quién atiende el área, para su voz escrita: el ministro titular si lo hay; si no, el personaje del Elenco («elenco:<rol>»).
	var cat := String(area.get("categoria", ""))
	var t := motor.gabinete.titular(cat) if cat != "" and motor.estado.etapa == "gobierno" else ""
	return t if t != "" else "elenco:" + String(area["rol"])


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
				out.append(Idioma.t("La caja está en %s, bajo la zona crítica de %s: cada semana así baja tu aprobación.") % [Tema.dec(fis, 0), Tema.dec(cri, 0)])
				out.append(AsistenteSemana.sin_caja(motor))
			else:
				out.append(Idioma.t("La caja está en %s de 100. Lo que pase de 100 se guarda en el FEES, que hoy tiene %s y rinde cada semana.") % [Tema.dec(fis, 0), Tema.dec(float(f.get("monto", 0.0)), 1)])
			if motor.economia.tiene("deuda"):
				out.append(Idioma.t("La deuda pública va en %s %% del PIB y el crecimiento en %s %%.") % [Tema.dec(motor.economia.valor("deuda")), Tema.dec(motor.economia.valor("crecimiento"))])
		"congreso":
			var ag := motor.agenda.estado_agenda()
			out.append(Idioma.t("Tienes %d %s en trámite.") % [int(ag["en_tramite"]), Idioma.t("ley") if int(ag["en_tramite"]) == 1 else Idioma.t("leyes")] + (Idioma.t(" Con tu mayoría en ambas cámaras puedes presentar todas las que quieras.") if int(ag["maximo"]) < 0 else Idioma.t(" Sin mayoría propia puedes tener hasta %d a la vez.") % int(ag["maximo"])))
			out.append_array(frases_bancadas(motor))
		"redes":
			out.append(Idioma.t("Hay %d publicaciones nuevas sobre el gobierno. %s") % [motor.redes.muro().size(), Idioma.t("Puedes responder una o publicar algo propio esta semana.") if motor.redes.restantes() > 0 else Idioma.t("Ya usaste la interacción de esta semana.")])
			var fil := motor.mod.medios.filtracion()
			if not fil.is_empty() and String(fil["r"]) == "":  # medios interactivos: la filtración espera respuesta
				out.append(Idioma.t("%s prepara una nota con una filtración. Respóndela en la Prensa antes de que venza el plazo.") % TextosPrensa.nombre_medio(String(fil["medio"])))
		"empresas":
			var b: Dictionary = motor.mod.construccion.bono()
			out.append(Idioma.t("Administramos %d empresas. Puedes dejar decisiones en cola: se hacen solas, una por semana y empresa, cuando hay caja.") % motor.mod.empresas.empresas().size())
			if float(b["velocidad"]) > 0.0:
				out.append(Idioma.t("Nuestras constructoras aceleran las obras un %s %% y bajan los retrasos un %s %%.") % [Tema.dec(float(b["velocidad"]) * 100.0, 0), Tema.dec(float(b["calidad"]) * 100.0, 0)])
			else:
				out.append(Idioma.t("Si creas una constructora o un banco de suelo, las obras avanzan más rápido y con menos retrasos."))
		"gabinete":
			out.append(Idioma.t("Esta semana puedes delegar hasta %d cartas en tus ministros; cada una cuesta %s, menos que jugarla, y puede fallar según su competencia.") % [int(motor.catalogo_leyes["delegacion"]["max_por_turno"]),
					Tema.cuantos(int(motor.catalogo_leyes["delegacion"].get("costo_mov", 0)), Idioma.t("movimiento"), Idioma.t("movimientos"))])
		"mundo":
			out.append(Idioma.t("Las visitas de Estado son misiones con objetivo: elige un país y cumple lo que te pide para mejorar la relación."))
		"partido":
			out.append(Idioma.t("Aquí ves tu partido, el legado de tu carrera y las habilidades de tu personaje."))
		"crisis":
			out.append(Idioma.t("La emergencia sigue en curso y el reloj corre: cada hora que pasa, las decisiones pesan menos y la gente espera más."))
		"rival":
			var reac := motor.mod.nemesis.reaccion()
			if not reac.is_empty() and TarjetaRival.declaracion(reac) != "":
				out.append(Idioma.t("%s dijo esta semana: «%s»") % [String(motor.mod.nemesis.ficha()["nombre"]), TarjetaRival.declaracion(reac)])
			out.append(TarjetaRival.linea_eleccion(motor) + Idioma.t(" Tus errores lo hacen crecer; tus aciertos lo achican."))
		"facciones":
			out.append(PanelFacciones.estado_corto(motor) + Idioma.t(" Cada ala te acompaña según lo que haces: escúchalas antes de que sus díscolos te cuesten una votación."))
			for f in motor.mod.facc.lista():
				var dm := PanelFacciones.texto_demanda(motor, f["dem"])
				if dm != "":
					out.append("%s. %s" % [Idioma.t(motor.mod.facc.nombre(FaccionesPartido.IDS.find(String(f["id"])))), dm])
					break
		"tabla":
			out.append(PanelTabla.estado_corto(motor) + Idioma.t(" Si una comisión de oposición congela un proyecto, acepta sus indicaciones o ponle urgencia antes de que se archive."))
		"foco":
			out.append(PanelFoco.estado_corto(motor))
		"indultos":
			out.append(PanelIndulto.estado_corto(motor) + Idioma.t(" Léala con calma: ahí no hay una respuesta correcta."))
		"imprevisto":
			out.append(PanelImprevisto.titulo(motor) + Idioma.t(". Puedes pagar por apurarla, esperar o arriesgarte."))
		"dia_red":
			out.append(PanelDiaRed.titulo(motor) + Idioma.t(". Mira cuántos vehículos de reserva quedan antes de elegir."))
		"metro":
			out.append(PanelLinea.estado_corto(motor) + Idioma.t(" Puede pasar más seguido, abrir de noche o pedir más trenes."))
		"ciudadanos":
			out.append(PanelCiudadanos.estado_corto(motor) + Idioma.t(" Cada respuesta queda anotada: lo que prometes y lo que opinas."))
		"noche":
			out.append(PanelNoche.estado_corto(motor))
		"banco_central":
			out.append(PanelBancoCentral.estado_corto(motor))
			out.append(Idioma.t("Lo que gastamos mueve las expectativas; si se desanclan, el Consejo sube la tasa y eso nos cuesta aprobación y caja."))
		"gira":
			out.append(PanelGira.estado_corto(motor) + Idioma.t(" Cada semana fuera sube el apoyo en las regiones y deja pendientes en Santiago."))
		"cadena":
			out.append(CadenaDebateUI.estado_corto(motor) + Idioma.t(" Cada tono le llega distinto a cada sector: sindicatos, gremios, oposición, prensa, tu partido, alcaldes."))
			var cp := DiscursosUI.compromisos_texto(motor)  # ronda 13: lo anunciado en la Cuenta Pública
			if cp != "":
				out.append(cp)
	return out


static func frases_bancadas(motor: MotorTurno) -> Array[String]:
	## Bancadas, socios que amenazan y plebiscito en curso, en una o dos frases (15-dic-2026).
	var out: Array[String] = []
	var n := motor.mod.bancadas.negociables().size()
	if n > 0:
		out.append(Idioma.t("Hay %s por votar: antes de la votación puedes negociar con las bancadas un cargo, una obra o un cambio.") % Tema.cuantos(n, "proyecto", "proyectos"))
	for id in motor.estado.coalicion:
		if not motor.mod.tension.amenaza(String(id)).is_empty():
			out.append(Idioma.t("%s amenaza con irse de la coalición: respóndele en Gabinete, pestaña Coalición.") % String(motor.coalicion.partidos[id]["sigla"]))
	if motor.mod.plebiscito.en_campana():
		var pm := motor.mod.plebiscito.promedio()
		out.append(Idioma.t("Plebiscito en campaña: el Sí va en %s %% en las encuestas.") % Tema.dec(pm, 0) if pm >= 0.0 else Idioma.t("Plebiscito en campaña: la primera encuesta sale esta semana."))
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
			var ops_h: Array = [{"texto": Idioma.t("Abrir Hacienda"), "detalle": Idioma.t("Impuestos, presupuesto, subsidios y el informe económico."), "accion": func() -> void: HojasGestion.abrir(d._zona_panel, "hacienda", motor, avisar, cambio)}]
			if motor.estado.etapa == "gobierno" and bool(motor.mod.ley_presupuestos.ventana()["abierta"]):
				ops_h.insert(0, {"texto": Idioma.t("Repartir el presupuesto"), "detalle": Idioma.t("La Ley de Presupuestos está en plazo: reparte por ministerio contra el marco fiscal."), "accion": func() -> void: PantallaReparto.abrir(d, motor, cambio)})
			return ops_h
		"crisis":
			return [{"texto": Idioma.t("Volver a la sala de crisis"), "detalle": Idioma.t("Retomas en la hora en que quedaste."), "accion": func() -> void: SalaCrisisUI.abrir(d)}]
		"congreso":
			var ops_c: Array = [{"texto": Idioma.t("Ir al Congreso"), "detalle": Idioma.t("Agenda legislativa, votaciones y facultades."), "accion": func() -> void: d._abrir_panel("congreso")}]
			var neg := motor.mod.bancadas.negociables()
			if not neg.is_empty():  # bancadas (15-dic-2026): directo a la negociación del primer proyecto por votar
				var cid := String(neg[0]["carta_id"])
				ops_c.append({"texto": Idioma.t("Negociar votos"), "detalle": Idioma.t("Bancadas que aún pueden votar «%s».") % String(neg[0]["titulo"]), "accion": func() -> void:
					SeccionBancadas.abierto = cid
					d._abrir_panel("congreso")})
			if motor.mod.plebiscito.en_campana():
				ops_c.append({"texto": Idioma.t("Campaña del plebiscito"), "detalle": Idioma.t("Encuestas y la acción de campaña de la semana."), "accion": func() -> void: d._abrir_panel("congreso")})
			return ops_c
		"redes":
			var ops_r: Array = [{"texto": Idioma.t("Abrir las redes"), "detalle": Idioma.t("El muro de la semana: responde o publica."), "accion": func() -> void: Despacho.ir_nacion(d, 2)}]
			if not motor.mod.medios.filtracion().is_empty() and String(motor.mod.medios.filtracion()["r"]) == "":
				ops_r.insert(0, {"texto": Idioma.t("Responder la filtración"), "detalle": Idioma.t("Desmentir, explicar con datos o no responder."), "accion": func() -> void:
					PanelPrensa.pestana_inicial = 1
					Despacho.ir_nacion(d, 2)})
			if motor.mod.prensa.activa():  # prensa y encuestas viven junto al muro (14-dic-2026)
				ops_r.append({"texto": Idioma.t("Leer la prensa"), "detalle": Idioma.t("Titulares de la semana según cada medio y encuestas."), "accion": func() -> void:
					PanelPrensa.pestana_inicial = 1
					Despacho.ir_nacion(d, 2)})
			return ops_r
		"empresas":
			return [{"texto": Idioma.t("Ver las empresas"), "detalle": Idioma.t("Mejoras, cola de decisiones, modelos y resultados."), "accion": func() -> void: PantallaEmpresas.abrir(d._capa, motor)}]
		"gabinete":
			var ops: Array = [{"texto": Idioma.t("Abrir el gabinete"), "detalle": Idioma.t("Ministros, equipo, coalición y nombramientos."), "accion": func() -> void: d._abrir_panel("gabinete")}]
			for mid in (motor.mod.profundidad.destacados(2) if motor.estado.etapa == "gobierno" else []):
				var quien := String(mid)
				ops.append({"texto": Idioma.t("Hablar con %s") % String(motor.catalogo_ministros[quien]["alias"]), "detalle": LineasPersonajes.resumen_ficha(motor, quien),
					"accion": func() -> void: CharlaDialogo.abrir(d._capa, motor, quien, cambio)})  # con su voz y respuestas que cambian la relación
			if motor.estado.etapa == "gobierno" and motor.mod.profundidad.activo():
				ops.append({"texto": Idioma.t("Conversar con otro ministro"), "detalle": Idioma.t("Elige a quién escuchar: cada uno habla a su manera."), "accion": func() -> void: elegir_ministro(d, cambio)})
			return ops
		"rival":
			return [{"texto": Idioma.t("Ver su ficha y la prensa"), "detalle": Idioma.t("Su fuerza, qué lo movió y lo que dijo."), "accion": func() -> void:
				PanelPrensa.pestana_inicial = 1 if motor.mod.prensa.activa() else 0
				Despacho.ir_nacion(d, 2)}]
		"gira":
			var g_txt := Idioma.t("Ver la gira") if not motor.mod.giras.activa().is_empty() else Idioma.t("Planear una gira")
			return [{"texto": g_txt, "detalle": Idioma.t("Regiones, semanas fuera y lo que cuesta en Santiago."), "accion": func() -> void:
				d._capa.add_child(PanelGira.crear(motor, "", func(t: String) -> void: PanelGira.tras_gira(d, t)))}]
		"facciones":
			return [{"texto": Idioma.t("Ver las facciones"), "detalle": Idioma.t("Lealtad, díscolos, lo que piden y tus decisiones."), "accion": func() -> void:
				d._capa.add_child(PanelFacciones.crear(motor, func(t: String) -> void: PanelGira.tras_gira(d, t)))}]
		"tabla":
			return [{"texto": Idioma.t("Ver la tabla"), "detalle": Idioma.t("Lo que se vota, lo que espera y cada comisión."), "accion": func() -> void:
				d._capa.add_child(PanelTabla.crear(motor, func(t: String) -> void: PanelGira.tras_gira(d, t)))}]
		"indultos":
			return [{"texto": Idioma.t("Abrir la carpeta"), "detalle": Idioma.t("El caso, sus límites legales y tus opciones."), "accion": func() -> void: PanelIndulto.abrir(d)}]
		"imprevisto":
			return [{"texto": Idioma.t("Responder"), "detalle": Idioma.t("Qué apareció, tres salidas y cuánto detiene la obra cada una."), "accion": func() -> void: PanelImprevisto.abrir(d)}]
		"dia_red":
			return [{"texto": Idioma.t("Responder"), "detalle": Idioma.t("Qué pasó, tres salidas y lo que cuesta cada una."), "accion": func() -> void: PanelDiaRed.abrir(d)}]
		"metro":
			return [{"texto": Idioma.t("Ver tu red"), "detalle": Idioma.t("Pasajeros, frecuencia, horario y trenes de cada línea."), "accion": func() -> void: d._capa.add_child(PantallaRed.crear(motor))}]
		"ciudadanos":
			return [{"texto": Idioma.t("Leer las cartas"), "detalle": Idioma.t("Lo que exigen, lo que preguntan y lo que prometiste."), "accion": func() -> void: PanelCiudadanos.abrir(d)}]
		"foco":
			return [{"texto": Idioma.t("Elegir el foco"), "detalle": Idioma.t("Un tema para la agenda de esta semana."), "accion": func() -> void:
				d._capa.add_child(PanelFoco.crear(motor, func(t: String) -> void: PanelGira.tras_gira(d, t)))}]
		"noche":
			return [{"texto": Idioma.t("Ver la noche"), "detalle": Idioma.t("Quién te busca, tu familia, tu jefe de gabinete y tu desvelo."), "accion": func() -> void:
				d._capa.add_child(PanelNoche.crear(motor, func(t: String) -> void: PanelGira.tras_gira(d, t)))}]
		"banco_central":
			return [{"texto": Idioma.t("Ver el Banco Central"), "detalle": Idioma.t("Tasa, expectativas, el Consejo y tus decisiones."), "accion": func() -> void:
				d._capa.add_child(PanelBancoCentral.crear(motor, func(t: String) -> void: PanelGira.tras_gira(d, t)))}]
		"mundo":
			return [{"texto": Idioma.t("Abrir Mundo"), "detalle": Idioma.t("Países, organismos y acuerdos."), "accion": func() -> void: Despacho.ir_nacion(d, 4)}]
		"cadena":
			return CadenaDebateUI.opciones_despacho(d)
		"partido":
			return [{"texto": Idioma.t("Abrir Partido"), "detalle": Idioma.t("Partido, legado y personaje."), "accion": func() -> void: HojasGestion.abrir(d._zona_panel, "partido", motor, avisar, cambio)}]
	return []


static func elegir_ministro(d: PantallaDia, cambio: Callable) -> DialogoPersonaje:
	## El jefe de gabinete ofrece a todos los ministros, cada uno con su cara, su ánimo y cómo habla (VozPerfiles.resumen); al elegir,
	## la charla con ese ministro (CharlaDialogo), con respuestas si hoy las acepta.
	var motor := d.motor
	var ops: Array = []
	for mid in motor.estado.gabinete:
		var quien := String(mid)
		var mi: Dictionary = motor.catalogo_ministros.get(quien, {})
		var an := Idioma.t(String(LineasPersonajes.ANIMO_TEXTO.get(motor.mod.profundidad.animo(quien), "en calma")))
		var detalle := "%s · %s" % [an.left(1).to_upper() + an.substr(1), String(VozPerfiles.perfil(quien)["resumen"])]
		ops.append({"texto": "%s (%s)" % [String(mi.get("alias", quien)), TableroGabinete.corto(motor.gabinete.slot_de(quien), String(mi.get("cartera", "")))],
			"detalle": detalle, "cara": {"nombre": String(mi.get("alias", "")), "rol": "ministro", "id": quien},
			"accion": func() -> void: CharlaDialogo.abrir(d._capa, motor, quien, cambio)})
	return DialogoPersonaje.abrir(d._capa, [Elenco.linea("jefe_gabinete", Idioma.t("¿Con quién quiere conversar? Le digo cómo anda cada uno."))], ops)


static func ir_nacion(d: PantallaDia, vista: int) -> void:
	## Abre Nación en una de sus vistas (0 Chile, 1 Continente, 2 Redes, 3 Campaña, 4 Mundo).
	d.set_meta("vista_nacion", vista)
	d._abrir_panel("nacion")
	d.remove_meta("vista_nacion")
