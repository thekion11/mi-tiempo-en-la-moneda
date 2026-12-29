class_name PantallaFin
extends Control
## Fin de partida con resumen: puntaje, promesas cumplidas, leyes aprobadas, obras terminadas y línea de tiempo
## de los eventos reales vividos (fecha y fuente). Solo lee el estado.

signal otra_vez
signal continuar  # la carrera sigue: oposición o campaña de reelección (carrera política)
signal reintentar  # solo tras una derrota electoral: nueva partida directa
signal vida_publica  # §R21: etapa de expresidente («Después de La Moneda»)
signal otro_cargo  # §R23: «Buscar otro cargo público», volver a la Carrera por semestres
signal jugar_siguiente(escenario: Dictionary)  # semana del 29-dic, ítem 10: el gobierno siguiente de la época como partida nueva

## Ítem 189 (MEJORAS_PRUEBA_03DIC): Art. 25 CPR, mandato de 4 años sin reelección para el periodo siguiente
## (fuentes.json#cpr_leychile_2026). Si el jugador aprobó la reforma de reelección del juego, se dice que es ficción.
static func nota_mandato(con_reforma: bool) -> String:
	var base := Idioma.t("En Chile el mandato dura 4 años y no hay reelección inmediata (Art. 25 CPR)")
	return base + (Idioma.t("; en esta partida tu reforma la habilitó.") if con_reforma else ".")


var motor: MotorTurno
var datos: Dictionary = {}
var _aviso: Toast
var _actos: ActosFin  # entrada por actos: título, sello del puntaje, luz o ceniza, y lo que se anima al verse
var segundo: bool = false  # §EF punto 1: el jugador eligió seguir un segundo mandato (Main lo lee al recibir «continuar»)

const MESES := ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]


static func fecha_corta(iso: String) -> String:
	var p := iso.split("-")
	if p.size() != 3:
		return iso
	return "%d %s %s" % [int(p[2]), Idioma.t(MESES[clampi(int(p[1]) - 1, 0, 11)]), p[0]]


func _fuente_texto(id_ref: String) -> String:
	var id := id_ref.get_slice("#", 1) if "#" in id_ref else id_ref
	for f in datos.get("fuentes", []):
		if String(f["id"]) == id:
			return tr("%s (corte %s)") % [f["institucion"], f["fecha_corte"]]
	return id_ref


func leyes_aprobadas() -> Array[String]:
	## Leyes aprobadas en este periodo, sin repetir (las mismas que cuenta el epílogo; las de gobiernos anteriores no entran).
	var res: Array[String] = []
	for c in Desenlaces.leyes_del_periodo(motor):
		res.append(String(motor._cartas_por_id[c]["titulo"]))
	return res


func eventos_reales() -> Array[Dictionary]:
	## Eventos con fecha real que ocurrieron en la partida, en orden cronológico.
	var res: Array[Dictionary] = []
	for e in motor.catalogo_eventos:
		if motor.estado.eventos_ocurridos.has(String(e["id"])) and e.get("meta", {}).has("fecha_real"):
			res.append(e)
	res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["meta"]["fecha_real"]) < String(b["meta"]["fecha_real"]))
	return res


func _dato(titulo: String, valor: String) -> Control:
	var v := FilasUI.col(0)
	var cifra := Tema.etiqueta(valor, 22, Tema.ORO, true)
	if valor.replace(".", "").replace(",", "").is_valid_int():  # las cifras del resumen cuentan hasta su valor (miles con punto, ítem 179)
		_actos.al_ver(cifra, func() -> void: _actos.contar(cifra, valor.replace(".", "").replace(",", "").to_int()))
	v.add_child(cifra)
	v.add_child(Tema.etiqueta(titulo, 11, Tema.TEXTO_SUAVE))
	var p := FilasUI.tarjeta(v)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


func _ready() -> void:
	var est := motor.estado
	Musica.etapa("fin")  # ítem 201: pista propia del final (el balance del mandato o la derrota)
	var r := est.resultado_final
	var fondo := Tema.fondo_hero("politica" if est.etapa == "fin_mandato" else "seguridad", 0.5 if Disposicion.activa() else 0.34, 0.0 if est.etapa == "fin_mandato" else 0.35, ArtePropio.pantalla("fin_mandato" if est.etapa == "fin_mandato" else "derrota"))  # §DX
	add_child(fondo)
	_actos = ActosFin.crear(ImagenFinal.categoria(est.etapa, float(r.get("aprobacion", est.ind("aprobacion"))), datos["leyes"]["compartir_final"]), fondo)
	add_child(_actos)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 20
	col.offset_right = -20
	col.offset_top = 210
	col.offset_bottom = -113
	var horizontal := Disposicion.activa()  # escritorio: el titular y el botón a la izquierda; el resumen en su propia columna a la derecha
	if horizontal:
		col.anchor_right = 0.4
		col.offset_right = -12
		col.offset_top = 150  # la ilustración se ve arriba; el titular empieza en su tercio inferior
	col.add_theme_constant_override("separation", 8)
	var marco: Control = col  # lo que se ancla en pantalla: en vertical, todo el texto se desplaza junto (R1: con letra ×1,5 el resumen quedaba sin alto)
	if horizontal:
		add_child(col)
	else:
		marco = FilasUI.scroll(col)
		for prop in ["anchor_left", "anchor_top", "anchor_right", "anchor_bottom", "offset_left", "offset_top", "offset_right", "offset_bottom"]:
			marco.set(prop, col.get(prop))
		col.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		add_child(marco)
	var titulos := {"fin_mandato": tr("Fin del mandato"), "crisis": tr("Caída del gobierno"), "derrota_electoral": tr("Derrota electoral")}
	col.add_child(Tema.etiqueta("FIN DE PARTIDA", 10, Tema.ORO, true))
	var sobrio := FinLegitimidad.aplica(motor)  # R1-dictadura: escenario medido por legitimidad, final sin celebración ni epílogo del juego
	RotuloIndicador.fijar(est.partido.get("escenario"))
	if bool(r.get("primarias", false)):
		titulos["derrota_electoral"] = tr("Derrota en las primarias")
	var epi := {"id": "", "titulo": "", "texto": ""} if sobrio or FinEpoca.termina(motor) else motor.mandato.epilogo()  # final histórico: solo su texto (G-G3)
	var fh := EscenarioFinales.historico(motor)  # R2: final histórico de la época (golpe, guerra civil, renuncia, plebiscito)
	var titular := Tema.etiqueta(Idioma.t(String(fh["titulo"])) if not fh.is_empty() else String(titulos.get(est.etapa, "Fin")), 22 if not fh.is_empty() else 30, Tema.TEXTO, true)
	titular.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titular.name = "Titular"
	col.add_child(titular)
	var nuevos := Coleccion.registrar_partida(motor)  # finales y logros coleccionables entre partidas (mejora 3 del estudio de mercado)
	Estadisticas.al_terminar(motor, nuevos, self)  # contador anónimo (y envío solo con permiso y URL configurada)
	if String(epi["id"]) != "":
		col.add_child(Tema.etiqueta(Idioma.t(String(epi["titulo"])), 16, Tema.ORO, true))
	if Coleccion.texto_nuevos(nuevos, String(epi.get("titulo", ""))) != "":
		col.add_child(Tema.etiqueta(Coleccion.texto_nuevos(nuevos, String(epi.get("titulo", ""))), 12, Tema.CREMA, false, 600))
	var umbral := float(est.ultima_eleccion.get("umbral", UmbralEleccion.de_ronda(motor)))  # el de la vuelta que se perdió
	var detalle := ""
	match est.etapa:
		"derrota_electoral" when bool(r.get("primarias", false)):  # §R13: perdiste las primarias internas de tu partido
			detalle = tr("Perdiste las primarias internas de tu partido: sacaste %s %% de los votos de la militancia y el candidato será %s. Tu carrera sigue en la oposición.") % [Tema.dec(float(r.get("voto_final", 0.0))), String(est.ultima_eleccion.get("retador", ""))]
		"derrota_electoral":
			detalle = tr("Tu aprobación el día de la elección fue %s %%, bajo el umbral de %.0f %%. No alcanzaste la presidencia. %s") % [Tema.dec(float(r.get("voto_final", 0.0))), umbral, PantallaEleccion.nota_umbral(umbral)]
			var ue: Dictionary = est.ultima_eleccion  # por qué, por población y por regiones (cada región pesa según sus habitantes)
			if not (ue.get("regiones", []) as Array).is_empty():
				var hab := 0.0
				for f in ue["regiones"]:
					hab += float(f["habitantes_miles"]) if bool(f["gana_gobierno"]) else 0.0
				detalle += tr(" Ganaste en %d de %d regiones, donde vive el %d %% del país.") % [int(ue.get("regiones_ganadas", 0)), (ue["regiones"] as Array).size(), roundi(hab / maxf(1.0, float(ue.get("total_habitantes_miles", 1.0))) * 100.0)]
		"crisis":
			detalle = tr("Tu aprobación cayó a %s y el gobierno no resistió la crisis política en la semana %d.") % [Tema.pct(est.ind("aprobacion")), est.turno_actual]
		_ when ModoHistoria.id_de(est) != "":  # modo historia: el escenario es un año fijo; la nota del Art. 25 no viene al caso
			detalle = tr("Completaste el año del escenario «%s» con %s %% de aprobación.") % [Idioma.t(String(ModoHistoria.escenario(datos["leyes"], ModoHistoria.id_de(est)).get("nombre", ""))), Tema.dec(float(r.get("aprobacion", 0.0)))]
		_ when FinEpoca.antigua(motor):  # repaso 2 (G-G3): antes de 1990 no rige el art. 25 de hoy ni hay sucesión que anunciar
			detalle = tr("Completaste tu gobierno con %s %% de aprobación.") % Tema.dec(float(r.get("aprobacion", 0.0)))
		_:
			detalle = tr("Completaste %s con %s %% de aprobación.") % [tr("tu año de gobierno (partida corta)") if motor.mandato.es_corta() else (tr("los 4 años") if motor.mandato.turnos_mandato() == 208 else tr("tu mandato")), Tema.dec(float(r.get("aprobacion", 0.0)))]
			detalle += " " + nota_mandato(motor.mod.reeleccion.vigente()) + ReeleccionTextos.nota_fin(motor)  # §R19: tope y derogación
	if sobrio and FinLegitimidad.detalle(motor) != "":
		detalle = FinLegitimidad.detalle(motor)
	if not fh.is_empty():
		detalle = "%s %s" % [Idioma.t(String(fh["texto"])), tr("Fuente: %s") % TextosEpoca.fuente(String(fh["fuente"]))]
	col.add_child(Tema.etiqueta(detalle, 13, Tema.TEXTO_SUAVE))
	if motor.mandato.sucesion() != "" and not sobrio:  # R1-dictadura: «tu candidato ganó, el proyecto continúa» no corre para la Junta
		var su := Tema.etiqueta(tr("Sucesión: ") + Idioma.t(motor.mandato.sucesion()), 12, Tema.ORO)
		su.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(su)
		if SucesionCarrera.rompe(motor):
			col.add_child(Tema.etiqueta(tr("Tu sector gobierna: pasar a la oposición es romper con él y le cuesta cohesión a tu partido."), 12, Tema.TEXTO_SUAVE))
	if String(epi["texto"]) != "":
		var et := Tema.etiqueta(Idioma.t(String(epi["texto"])), 12, Tema.TEXTO)
		et.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(et)
	var lista := FilasUI.col(8)
	var reelige := est.etapa == "fin_mandato" and motor.mod.reeleccion.podra_postular()  # §R19: no si llegaste al tope o te la derogan
	var en_historia := ModoHistoria.id_de(est) != ""  # modo historia (ronda 13): el escenario termina con su año, sin carrera que seguir
	var cierra := en_historia or FinEpoca.termina(motor)  # repaso 2 (G-G3): un final histórico (golpe, renuncia) cierra la partida; seguir la carrera tras una época queda como estaba (lo decide el dueño)
	var a_carrera := motor.mod.expres.a_carrera()  # 27-dic: elegiste «Buscar otro cargo público» tras mirar desde fuera
	var retirado := motor.mod.expres.terminada() and not motor.mod.expres.vuelve() and not a_carrera  # §R21: elegiste qué ser fuera de la política
	var texto_principal := tr("Postularte a la reelección") if reelige else tr("Seguir tu carrera: pasar a la oposición")  # §R13: el único botón principal (el pie)
	if SucesionCarrera.rompe(motor):  # §R22: tu sector sigue en La Moneda: pasar a la oposición es romper con él
		texto_principal = tr("Seguir tu carrera: romper con tu sector")
	if cierra or retirado:
		texto_principal = tr("Volver al inicio")
	elif a_carrera:  # el pie lleva a la Carrera elegida; «Volver al inicio» (que borra la partida) queda como secundario
		texto_principal = tr("Buscar otro cargo público")
	if motor.mandato.puede_segundo_mandato() and not cierra and motor.mod.expres.estado().is_empty():  # §EF punto 1: reforma aprobada y aprobación alta: seguir gobernando sin campaña
		var bs := _secundario(Tema.boton("Seguir gobernando: segundo mandato", Tema.ORO, Tema.TINTA, 14, 48))
		bs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bs.name = "SegundoMandato"
		bs.pressed.connect(func() -> void:
			segundo = true
			continuar.emit())
		if horizontal:
			col.add_child(bs)
		else:
			lista.add_child(bs)
	var resumen: Control = null
	if en_historia:  # primero, las estrellas y los objetivos del escenario
		lista.add_child(ObjetivosHistoria.seccion_fin(motor, datos["leyes"]))
	lista.add_child(_compartir())  # ideas 8 y 11 del dueño: resultado del desafío de la semana e imagen para compartir
	var relato := FinLegitimidad.seccion(motor) if sobrio else SeccionDesenlace.epilogo(epi)  # 14-dic-2026: el resto del epílogo, qué fue de tus personajes y los logros para rejugar
	if relato != null:
		lista.add_child(relato)
	var logros := SeccionDesenlace.logros(motor, nuevos)
	lista.add_child(logros)
	_actos.logros(logros)
	var vida_sec := CarreraTarjetasVida.seccion_fin(est.partido, datos.get("carrera_vida", {}), est.etapa, not motor.mod.trucos.con_trucos())  # §R15c
	if vida_sec != null:
		lista.add_child(vida_sec)
	var historia := SeccionHistoria.crear(motor, _jugar_siguiente)  # §FD, «Cambiar la historia»: tu resultado frente a lo que vino después en la historia real
	if historia != null:
		lista.add_child(historia)
	if not est.carrera.is_empty():
		lista.add_child(FilasUI.titulo("Tu carrera política"))
		for c in est.carrera:
			lista.add_child(Tema.etiqueta(tr("· Periodo %d: %s (aprobación %.0f %%)") % [int(c["ciclo"]), String({"fin_mandato": tr("mandato completo"), "crisis": tr("gobierno caído"), "derrota_electoral": tr("derrota electoral")}.get(c["resultado"], c["resultado"])), float(c["aprobacion"])], 12, Tema.TEXTO))
	var recuerdo := SelectorRecuerdo.linea_fin(motor)
	if recuerdo != "":
		lista.add_child(Tema.etiqueta(recuerdo, 12, Tema.TEXTO_SUAVE))
	var leg := TarjetaLegado.fin(motor) if en_historia or not cierra else Control.new()  # §R15: «El Chile que dejaste», lo que hereda tu próximo gobierno y el sello del legado
	if leg.get_child_count() > 0:
		lista.add_child(leg)
	elif not cierra or en_historia:  # una época cerrada no tiene próximo gobierno ni próxima campaña (G-G3)
		for linea in lineas_legado(motor):
			lista.add_child(Tema.etiqueta(linea, 12, Tema.ORO))
	else:
		leg.free()
	if not motor.mod.habilidad.arbol().is_empty() and (en_historia or not cierra):  # V3-22: entre gobiernos se gastan o se olvidan los puntos de habilidad
		lista.add_child(SeccionHabilidades.crear(motor, est.etapa != "gobierno", false))
	var total_prom := est.promesas_campana.size()
	var leyes := leyes_aprobadas()
	var fila1 := HBoxContainer.new()
	fila1.add_theme_constant_override("separation", 8)
	fila1.add_child(_dato("Puntaje final", Tema.miles(int(r.get("puntaje", 0)))))
	var rh := ModoHistoria.resultado(motor, datos["leyes"]) if ModoHistoria.id_de(est) != "" else {}  # modo historia: sin campaña no hay promesas
	fila1.add_child(_dato("Promesas cumplidas", tr("%d de %d") % [total_prom - est.promesas_pendientes().size(), total_prom] if total_prom > 0 else tr("sin promesas")) if rh.is_empty() else _dato(Idioma.t("Objetivos cumplidos"), tr("%d de %d") % [int(rh["cumplidos"]), int(rh["total"])]))
	lista.add_child(fila1)
	var fila2 := HBoxContainer.new()
	fila2.add_theme_constant_override("separation", 8)
	fila2.add_child(_dato("Leyes aprobadas", str(leyes.size())))
	fila2.add_child(_dato("Obras terminadas", str(motor.mandato.obras_periodo())))  # R1: las del periodo, como el puntaje (revisión 16-dic, C3)
	lista.add_child(fila2)
	var desglose := DesglosePuntaje.crear(motor)  # R1: de dónde sale el puntaje, a la vista
	if desglose != null:
		lista.add_child(desglose)
	if not leyes.is_empty():
		lista.add_child(FilasUI.titulo("Leyes aprobadas"))
		for t in leyes.slice(0, 8):
			lista.add_child(Tema.etiqueta("· " + t, 12, Tema.TEXTO))
		if leyes.size() > 8:
			lista.add_child(Tema.etiqueta(tr("y %d más.") % (leyes.size() - 8), 11, Tema.TEXTO_SUAVE))
	if not est.lineas_jugador.is_empty() and not FinEpoca.antigua(motor):  # antes de 1990 el relato tampoco nombra el Metro (repaso del 29-dic)
		lista.add_child(FilasUI.titulo("Líneas que creaste"))
		for ln in est.lineas_jugador:
			var v2 := FilasUI.col(1)
			v2.add_child(Tema.etiqueta("%s · %s" % [ln["id"], TextosLinea.propia(ln)], 12, Tema.TEXTO, false, 600))
			v2.add_child(Tema.etiqueta(tr("%d estaciones · %s") % [(ln["nombres_estaciones"] as Array).size(), tr("operativa") if ln["estado"] == "operativa" else tr("en construcción al terminar el mandato")], 10, Tema.TEXTO_SUAVE))
			lista.add_child(FilasUI.tarjeta(v2, Tema.PANEL))
		var red := Tema.boton("Ver tus líneas y cómo crecieron", Tema.CREMA, Tema.TINTA, 14, 48)
		red.name = "VerRed"
		red.pressed.connect(func() -> void: add_child(PantallaRed.crear(motor)))
		lista.add_child(red)
	var lugares := VozCiudadanaLectura.nombres(motor)  # §VC
	if not lugares.is_empty():
		lista.add_child(FilasUI.titulo("Nombres que dejaste"))
		for x in lugares:
			lista.add_child(Tema.etiqueta("· " + TextosCiudadanos.lugar(motor, x), 12, Tema.TEXTO))
	var indultos := PanelIndulto.seccion_fin(motor)  # §IN: carpetas de indulto que el fin del gobierno dejó a medias (registro del 29-dic, 48)
	if indultos != null:
		lista.add_child(indultos)
	lista.add_child(FilasUI.titulo(tr("Tu legitimidad, semana a semana") if sobrio else tr("Tu aprobación, semana a semana")))
	lista.add_child(GraficoMandato.crear(motor))
	lista.add_child(Tema.etiqueta("Línea dorada: umbral de la elección. Puntos dorados: hitos de tu mandato.", 10, Tema.TEXTO_SUAVE))
	var hitos := motor.mandato.hitos()
	if not hitos.is_empty():
		lista.add_child(FilasUI.titulo("Hitos de tu mandato"))
		for h in hitos:
			var nota := " " + Idioma.t(String(h["nota"])) if String(h.get("nota", "")) != "" else ""  # §R9b: resultado conservado al migrar
			lista.add_child(Tema.etiqueta(tr("· Semana %d: %s") % [int(h["turno"]), Idioma.t(String(h["texto"])) + nota], 12, Tema.TEXTO))
	var actores := motor.eventos.relaciones_actores()
	if not actores.is_empty() and not FinEpoca.antigua(motor):  # antes de 1990 los actores son los de hoy (repaso del 29-dic)
		lista.add_child(FilasUI.titulo("Tu relación con los actores"))
		for a in actores.slice(0, 6):
			lista.add_child(Tema.etiqueta("· %s: %d/100" % [String(a["nombre"]), roundi(float(a["relacion"]))], 12, Tema.TEXTO))
	lista.add_child(FilasUI.titulo("Línea de tiempo: eventos reales que viviste"))
	var evs := eventos_reales()
	if evs.is_empty():
		lista.add_child(Tema.etiqueta("No viviste eventos con fecha real en esta partida.", 12, Tema.TEXTO_SUAVE))
	for e in evs:
		var v := FilasUI.col(1)
		v.add_child(Tema.etiqueta("%s · %s" % [FechaHistorica.texto(String(e["meta"]["fecha_real"]), true) if FechaHistorica.de_meta(e) else fecha_corta(String(e["meta"]["fecha_real"])), Idioma.t(String(e["titulo"])) if Idioma.t(String(e["titulo"])).length() <= 70 else Idioma.t(String(e["titulo"])).substr(0, 69) + "…"], 12, Tema.TEXTO, false, 600))
		v.add_child(Tema.etiqueta(tr("Fuente: ") + _fuente_texto(String(e.get("fuente", ""))), 10, Tema.TEXTO_SUAVE))
		var hecho := FilasUI.tarjeta(v, Tema.PANEL)
		lista.add_child(hecho)
		_actos.tarjeta_de_tiempo(hecho)
	lista.add_child(Tema.etiqueta(tr("Huella de la partida (para reproducirla): ") + est.calcular_huella().substr(0, 16), 10, Tema.TEXTO_SUAVE))
	var desliza: ScrollContainer = FilasUI.scroll(lista) if horizontal else null
	if horizontal:
		var der := PanelContainer.new()  # el resumen va en un panel translúcido: se lee sobre la ilustración, que ahora cubre la pantalla
		der.add_theme_stylebox_override("panel", Tema.caja(Color(Tema.OCEANO, 0.84), 18, Color(Tema.PANEL, 0.9), 1))
		der.add_child(desliza)
		resumen = der
		der.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		der.anchor_left = 0.4
		der.offset_left = 12
		der.offset_right = -20
		der.offset_top = 40
		der.offset_bottom = -113
		add_child(der)
	else:
		desliza = marco as ScrollContainer  # el marco ya se desplaza: es él el que dice qué está a la vista
	var sin_fiesta := sobrio or not fh.is_empty()  # legitimidad o final histórico (golpe, renuncia): ni confeti, ni golpe del título, ni sello
	if sin_fiesta:
		_actos.tono = "crisis"  # el título se asienta despacio
	_actos.titulo(titular)
	_actos.escalonar(col, 0.05, 0.05, 10, titular)
	if not horizontal:
		col.add_child(lista)  # después de escalonar la columna: la lista larga no se agranda entera, entran sus primeros bloques
	_actos.escalonar(lista, 0.2, 0.05, 6)
	if not sin_fiesta:
		_actos.celebrar()  # antes del sello: los papelitos pasan por detrás
		_actos.sellar(int(r.get("puntaje", 0)), marco.offset_top, 0.4 if horizontal else 1.0)
	_actos.vigilar(desliza, lista if horizontal else col)
	var derrota := est.etapa == "derrota_electoral"
	var b := FilasUI.boton_pie(texto_principal)  # §R13: un solo botón principal (antes, tres grandes compitiendo: rojo, amarillo y rojo)
	b.name = "SeguirCarrera"
	if b.text.length() > 28:  # texto largo (en inglés, o en 360 px de ancho): dos líneas y letra algo menor, sin cortarse
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(func() -> void:
		if a_carrera and not cierra:
			otro_cargo.emit()
		elif not (cierra or retirado) and HojaQueSer.aplica(motor):  # dejas La Moneda de verdad: «¿Qué quieres ser ahora?»
			var caminos := {"oposicion": continuar.emit, "mirar": vida_publica.emit, "inicio": otra_vez.emit}
			if CarreraMoneda.ofrece(motor):
				caminos["cargo"] = otro_cargo.emit
			add_child(HojaQueSer.crear(motor, caminos))
		else:
			(otra_vez if cierra or retirado else continuar).emit())
	add_child(b)
	if horizontal:  # escritorio: el botón queda bajo la columna del titular y el resumen baja hasta el pie (antes, un botón de 1240 px)
		b.anchor_right = 0.4
		b.offset_left = 20.0
		b.offset_right = -12.0
		resumen.offset_bottom = -53.0
	if cierra:
		return  # el pie ya vuelve al inicio: sin fila de secundarios
	marco.offset_bottom = -163.0
	var fila := HBoxContainer.new()  # los secundarios, discretos y lado a lado sobre el pie
	fila.add_theme_constant_override("separation", 8)
	fila.anchor_top = 1.0
	fila.anchor_bottom = 1.0
	fila.anchor_right = 0.4 if horizontal else 1.0
	fila.offset_left = 20.0 if horizontal else 16.0
	fila.offset_right = -12.0 if horizontal else -16.0
	fila.offset_top = -157.0
	fila.offset_bottom = -113.0
	var pares := [[tr("Intentar de nuevo"), reintentar]] if derrota else []
	if motor.mod.expres.disponible():  # §R21: la vida pública después del mandato (o volver a ella si quedó a medias)
		pares.append([tr("Ver tu vida pública") if motor.mod.expres.terminada() else tr("Mirar desde fuera"), vida_publica])
	if not en_historia and not retirado:  # ahí «Volver al inicio» ya es el principal
		pares.append([tr("Volver al inicio"), otra_vez])
	for par in pares:
		var sec := _secundario(Tema.boton(String(par[0]), Color.TRANSPARENT, Tema.TEXTO, 13, 44))
		sec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var senal: Signal = par[1]
		if senal == vida_publica:
			sec.name = "VidaPublica"
		sec.pressed.connect(func() -> void: senal.emit())
		fila.add_child(sec)
	add_child(fila)
	CinematicaLegado.una_vez(self, motor)  # dueño, 24-dic-2026: el legado se ve épico (una vez por gobierno cerrado; se salta con un toque)


static func _secundario(b: Button) -> Button:
	## §R13: botón secundario de la pantalla de fin: sin relleno, con borde fino (el principal es el del pie).
	for e in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:  # 27-dic: también al hacer clic y mientras se genera la imagen
		b.add_theme_stylebox_override(e, Tema.caja(Color(0, 0, 0, 0), 22, Color("#5D7A94", 0.5) if e == "disabled" else Color("#5D7A94"), 1))
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:  # 27-dic: sin esto, al pasar el puntero o con foco quedaba oscuro sobre oscuro
		b.add_theme_color_override(c, Tema.TEXTO)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return b


func _jugar_siguiente(gid: String) -> void:
	## La misma hoja que «Jugar» en la lista de épocas, sobre esta pantalla; «Cancelar» vuelve aquí.
	ListaEpocas.jugar_gobierno(self, datos, Epoca.epoca_de(gid), gid, func(c: Dictionary) -> void: jugar_siguiente.emit(c), _avisar)


func _avisar(t: String) -> void:
	if _aviso == null:
		_aviso = Toast.new()
		add_child(_aviso)
	move_child(_aviso, get_child_count() - 1)
	_aviso.mostrar(t)


func _compartir() -> Control:
	## Idea 8: si la partida es el desafío de la semana, el intento entra al ranking local y se ofrece el texto para itch.io.
	## Idea 11: «Guardar imagen para compartir» (ImagenFinal, 1080 × 1350).
	var v := FilasUI.col(8)
	if RankingDesafio.es_desafio(motor):
		v.add_child(FilasUI.titulo(Idioma.t("Desafío de la semana")))
		var r := RankingDesafio.registrar(motor, int(datos["leyes"]["desafio_semanal"]["ranking_max"]), datos)
		if r.is_empty():
			v.add_child(Tema.etiqueta(Idioma.t("Esta partida no entra a tu ranking (tiene trucos o no es el primer periodo)."), 12, Tema.TEXTO_SUAVE))
		else:
			v.add_child(Tema.etiqueta(Idioma.t("Quedó en el lugar %d de tus intentos de esta semana.") % int(r.get("lugar", 1)), 13, Tema.TEXTO))
			var cod := String(r["codigo"])
			var t := CodigoDesafio.texto_reddit(r, datos["leyes"], CodigoDesafio.titulo_escenario(String(r["semana"]), datos), cod)
			var vista := t.replace(cod, Idioma.t("%s… (%s KB)") % [cod.left(24), Tema.dec(float(cod.length()) / 1024.0)])  # el código entero va al copiar
			v.add_child(FilasUI.tarjeta(Tema.etiqueta(vista, 12, Tema.CREMA)))
			var cp := Tema.boton(Idioma.t("Copiar para Reddit"), Tema.PANEL, Tema.TEXTO, 14, 48)
			cp.name = "CopiarResultado"
			cp.pressed.connect(func() -> void:
				ReporteFallo.copiar(t)
				_avisar(Idioma.t("Resultado copiado: pégalo en Reddit, itch.io o un chat para comparar.")))
			v.add_child(cp)
			var cc := Tema.boton_secundario(Idioma.t("Copiar solo el código"), Tema.CREMA, 48.0)
			cc.name = "CopiarCodigo"
			cc.pressed.connect(func() -> void:
				ReporteFallo.copiar(cod)
				_avisar(Idioma.t("Código copiado: quien lo pegue en su tabla de la semana comprueba tu partida.")))
			v.add_child(cc)
			if CompartirEscenario.hay_nativo():
				var cn := Tema.boton_secundario(Idioma.t("Compartir con otra app"), Tema.CREMA, 48.0)
				cn.name = "CompartirDesafio"
				cn.pressed.connect(func() -> void:
					if CompartirEscenario.compartir(t, Idioma.t("Desafío de la semana")) == "copiado":
						_avisar(Idioma.t("Resultado copiado: pégalo en Reddit, itch.io o un chat para comparar.")))
				v.add_child(cn)
			v.add_child(FilasUI.nota(Idioma.t("Local: tu intento se guarda solo en este dispositivo y no se envía a ninguna parte. El código no lleva tu nombre ni el de tu partido.")))
	v.add_child(_secundario(ImagenFinal.boton(self, motor, datos, _avisar)))
	return v


static func lineas_legado(motor: MotorTurno) -> Array[String]:
	## Legado acumulado de la carrera, contando el periodo que acaba de cerrar: total de puntos y nivel, y con cuánta aprobación parte tu
	## próxima campaña. Vacío si todavía no has cerrado ningún gobierno.
	var est := motor.estado
	var carrera: Array = est.carrera.duplicate()
	if est.etapa in ["fin_mandato", "crisis"]:  # el periodo recién cerrado todavía no está en la lista
		carrera.append({"ciclo": est.ciclo, "resultado": est.etapa, "puntaje": int(est.resultado_final.get("puntaje", 0))})
	var r := LegadoCarrera.resumen(carrera, motor.catalogo_leyes["legado_carrera"])
	if int(r["gobiernos"]) == 0:
		return []
	var ultimo: Dictionary = r["filas"][int(r["gobiernos"]) - 1]
	var res: Array[String] = [Idioma.t("%s. Legado acumulado: %s puntos en %s · %s") % [Idioma.t(String(ultimo["nombre"])), Tema.miles(int(r["puntaje_total"])), Tema.cuantos(int(r["gobiernos"]), "gobierno", "gobiernos"), Idioma.t(String(r["nivel"]))]]
	var b := float(r["bono"])
	if not is_zero_approx(b):
		res.append(Idioma.t("Tu próxima campaña parte con %s%s de aprobación por tu legado.") % ["+" if b > 0.0 else "−", Tema.dec(absf(b))])
	return res
