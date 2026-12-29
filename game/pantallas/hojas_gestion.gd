class_name HojasGestion
extends RefCounted
## Menús propios de sistemas que antes estaban enterrados (dueño, «si a todo»): una fila de tres botones arriba de la pestaña
## «Gestión» abre hojas a pantalla completa, sin sumar botones a la barra inferior (el mapa sigue ocupando más de un tercio y el
## botón principal no se mueve):
## - «Hacienda»: impuestos, Ley de Presupuestos, subsidios, fondos a ministerios, Empresas del Estado y el último informe económico.
## - «Mundo»: países, organismos, Consejo de Seguridad y acuerdos (el mismo PanelMundo que sigue también en Nación).
## - «Partido»: tu partido, el legado de la carrera, «Tu personaje» (FichaPersonaje) y el árbol de habilidades (solo lectura).
## - «Vitrina»: lo invertido en deporte, ciencia y cultura y lo que dejó (PanelVitrina, docs/VITRINA.md).
## - «Indicadores»: todos los indicadores de la partida agrupados, con su tendencia y el cambio en tu gobierno (PanelIndicadores).
## Solo presentación: cada acción llama al mismo motor que antes, sin reglas nuevas.

const HOJAS := [["indicadores", "Indicadores"], ["vitrina", "Vitrina"], ["hacienda", "Hacienda"], ["mundo", "Mundo"], ["partido", "Partido"]]
const ICONOS := {"indicadores": "up", "vitrina": "escuela", "hacienda": "bars", "mundo": "globe", "partido": "star"}


static func disponibles(motor: MotorTurno) -> Array:
	## Las hojas que tienen contenido en esta etapa: Hacienda no existe en la oposición.
	return HOJAS.filter(func(h: Array) -> bool: return not (h[0] == "indicadores" and not motor.mod.indices.hay()) and not (h[0] == "vitrina" and not motor.mod.vitrina.hay()) and not (h[0] == "hacienda" and (motor.estado.etapa == "oposicion" or not Desbloqueos.visible(motor, "fondos")) or (h[0] == "mundo" and not Desbloqueos.visible(motor, "mundo"))))  # §DW, §EG


static func fila(motor: MotorTurno, avisar: Callable, cambio: Callable) -> Control:
	## Fila de accesos (44 px de alto) que va arriba de las pestañas de Gestión; se desliza de lado si no cabe.
	var f := HBoxContainer.new()
	f.name = "FilaHojasGestion"
	f.add_theme_constant_override("separation", 4)
	var grande := Ajustes.escala_boton() > 1.0  # con letra grande: un punto menos y sin «›», para que los cuatro nombres quepan enteros
	var tam := 11 if grande else 12
	var hab := Tema.boton("Hablar", Tema.ORO, Tema.TINTA, tam, 44)  # §FB: la charla con el equipo también desde Gestión
	hab.name = "HablarEquipo"
	hab.tooltip_text = "Despacho: cada área te dice lo suyo y te lleva a su menú"
	hab.pressed.connect(func() -> void:
		var p: Node = f
		while p != null and not (p is PantallaDia):
			p = p.get_parent()
		if p != null:
			Despacho.abrir(p as PantallaDia))
	f.add_child(hab)
	for h in disponibles(motor):
		var b := Tema.boton(("%s" if grande else "%s  ›") % Idioma.t(String(h[1])), Tema.OCEANO, Tema.ORO, tam, 44)
		Tema.colorear(b, FilasUI.HONDO, Tema.ORO, 18, Color("#3F739B"), 1)  # con filo: abre una hoja; las pestañas de abajo son lisas
		b.name = "Hoja_" + String(h[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not grande:
			b.custom_minimum_size.x = 0.0
		b.pressed.connect(func() -> void: abrir(f, String(h[0]), motor, avisar, cambio))
		f.add_child(b)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var d := ScrollContainer.new()  # con «Indicadores» la fila ya no cabe a 390 px en inglés: se desliza de lado, como las pestañas
	d.name = "DeslizaHojasGestion"
	d.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	d.custom_minimum_size.y = 48.0
	d.add_child(f)
	return d


static func montar(desde: Node, vista: Control) -> Control:
	## Pone la vista encima de la pantalla del día (o de la raíz si no hay una).
	var p: Node = desde
	while p != null and not (p is PantallaDia):
		p = p.get_parent()
	if p != null:
		(p as PantallaDia)._capa.add_child(vista)
	else:
		desde.get_tree().root.add_child(vista)
	return vista


static func abrir(desde: Node, cual: String, motor: MotorTurno, avisar: Callable, cambio: Callable) -> Control:
	return montar(desde, crear(cual, motor, avisar, cambio))


static func crear(cual: String, motor: MotorTurno, avisar: Callable, cambio: Callable) -> Control:
	var titulos := {"hacienda": [[["gobierno", Idioma.t("Gobierno")], ["hacienda", Idioma.t("Hacienda")]], Idioma.t("Hacienda")], "mundo": [[["gobierno", Idioma.t("Gobierno")], ["mundo", Idioma.t("Mundo")]], Idioma.t("Mundo")],
			"partido": [[["carrera", Idioma.t("Carrera")], ["partido", Idioma.t("Partido")]], Idioma.t("Partido y personaje")],
			"indicadores": [[["gobierno", Idioma.t("Gobierno")], ["indicadores", Idioma.t("Indicadores")]], Idioma.t("Indicadores del país")],
			"vitrina": [[["gobierno", Idioma.t("Gobierno")], ["vitrina", Idioma.t("Vitrina")]], Idioma.t("Deporte, ciencia y cultura")]}
	var capa := ColorRect.new()
	capa.name = "Hoja" + cual.capitalize()
	capa.color = Tema.OCEANO
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.mouse_filter = Control.MOUSE_FILTER_STOP
	Tapa.cubrir(capa)  # botón Atrás de Android: cierra la hoja
	var col := FilasUI.col(8)
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = Disposicion.lado(16.0, 760.0)
	col.offset_right = -Disposicion.lado(16.0, 760.0)
	col.offset_top = Tema.margen_superior() + 8.0
	col.offset_bottom = -12.0 - Tema.margen_inferior()
	capa.add_child(col)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 10)
	cab.add_child(FilasUI.medallon(ICONOS[cual]))
	var tit := VBoxContainer.new()
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_theme_constant_override("separation", -2)
	var migas := Migas.crear(titulos[cual][0])  # #17: «Gobierno › Mundo › América › Perú» (PanelMundo agrega lo suyo)
	capa.set_meta("migas", migas)
	tit.add_child(migas)
	var nombre := Tema.etiqueta_corta(String(titulos[cual][1]), FilasUI.TAM_TITULO_PANTALLA, Tema.TEXTO, true)
	nombre.clip_text = true  # «Partido y personaje» con letra ×1,5: antes que empujar «Volver» fuera del lienzo, se recorta con «…»
	nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tit.add_child(nombre)
	cab.add_child(tit)
	var volver := Tema.boton_secundario("Volver", Tema.CREMA, 44)
	volver.name = "BotonVolverHoja"
	volver.pressed.connect(capa.queue_free)
	cab.add_child(volver)
	col.add_child(cab)
	col.add_child(FilasUI.separador())
	var cuerpo := Control.new()
	cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(cuerpo)
	_armar(cuerpo, cual, capa, motor, avisar, cambio)
	TransicionVista.entrar(col, Vector2(0.0, TransicionVista.ALZA_HOJA))  # la hoja sube; al cerrarse baja (TransicionVista.vigilar)
	PrimeraVez.panel(capa, "hoja_" + cual, Despacho.nombre_ministro(motor, "hacienda") if cual == "hacienda" else "")  # #81: ayuda de primera vez
	return capa


static func _armar(cuerpo: Control, cual: String, capa: Control, motor: MotorTurno, avisar: Callable, cambio: Callable) -> void:
	## Llena (o rehace) el cuerpo de la hoja. Sin closures que se referencien a sí mismas: un ciclo así nunca se libera (test_fuga_pantallas).
	for h in cuerpo.get_children():
		h.queue_free()
	var tras := func() -> void:  # tras una acción: guardar, refrescar el día y rehacer la hoja con el estado nuevo
		cambio.call()
		if is_instance_valid(cuerpo):
			_armar(cuerpo, cual, capa, motor, avisar, cambio)
	var c: Control
	match cual:
		"hacienda":
			c = _hacienda(capa, motor, avisar, tras)
		"indicadores":
			c = PanelIndicadores.crear(motor, capa)
		"vitrina":
			c = PanelVitrina.crear(motor, capa)
		"mundo":
			c = PanelMundo.crear(motor, func(t: String) -> void:
				avisar.call(t)
				cambio.call())
		_:
			c = _partido(capa, motor, avisar, cambio)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	cuerpo.add_child(c)
	GlosarioContextual.marcar.call_deferred(c)  # R2-interfaz: siglas y términos tocables (FEES, DIPRES, balance estructural…)


static func _hacienda(capa: Control, motor: MotorTurno, avisar: Callable, tras: Callable) -> Control:
	var c := FilasUI.col(8)
	var accesos := HBoxContainer.new()
	accesos.add_theme_constant_override("separation", 6)
	var emp := Tema.boton_secundario("Empresas del Estado  ›", Tema.CREMA, 44)  # V3-05: su pantalla propia
	emp.name = "BotonEmpresasEstado"
	emp.visible = Desbloqueos.visible(motor, "empresas")  # §DV: entrada gradual
	emp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	emp.pressed.connect(func() -> void: PantallaEmpresas.abrir(capa, motor))
	accesos.add_child(emp)
	var inf := Tema.boton_secundario("Informe económico  ›", Tema.CREMA, 44)  # el último informe trimestral (§CL), a pedido
	inf.name = "BotonInformeEconomico"
	inf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hay := (motor.estado.economia.get("serie", []) as Array).size() > 1  # se publica cada economia › semanas_informe semanas: antes no hay informe
	var sem_inf := int(motor.catalogo_leyes["economia"]["semanas_informe"])  # auditoría 14-dic: la cifra sale de los datos, no del texto
	inf.disabled = not hay
	inf.visible = motor.economia.informe_visible()  # una época anterior a 1960 no publica el informe (EscenarioEconomia)
	inf.tooltip_text = "" if hay else Idioma.t("El primer informe trimestral llega a las %d semanas.") % sem_inf
	inf.pressed.connect(func() -> void: capa.add_child(TransicionVista.vigilar_salida(informe(motor))))
	accesos.add_child(inf)
	c.add_child(accesos)
	var hito := Hitos.texto(motor)  # #37: próximo hito del calendario (Cuenta Pública, Ley de Presupuestos, elecciones…)
	if hito != "":
		var lh := Tema.etiqueta(hito, 11, Tema.ORO, false, 600)
		lh.name = "ProximoHito"
		c.add_child(lh)
	var ctx := motor.economia.contexto()  # economía de la época con su fuente (escenarios de época; solo texto)
	if ctx != "":
		var nc := FilasUI.nota(Idioma.t("La economía de la época: %s") % EconomiaEpocaTexto.texto(ctx))
		nc.name = "ContextoEconomico"
		c.add_child(nc)
	if not hay and inf.visible:
		c.add_child(FilasUI.nota(Idioma.t("El informe económico sale cada trimestre; el primero llega a las %d semanas.") % sem_inf))
	if motor.estado.etapa != "gobierno":
		var n := Tema.etiqueta("Los impuestos, la Ley de Presupuestos, los subsidios y los fondos a ministerios se manejan al gobernar.", 12, Tema.TEXTO_SUAVE)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(n)
		return c
	var fees := motor.mod.fondo.resumen()  # §FB: el fondo de excedentes (FEES), visible como colchón (MEJORAS #177)
	var arriba := FilasUI.col(8)  # R2-interfaz: gráfico, fondo e impuestos se desplazan juntos (en 390×693 no caben quietos sobre el presupuesto)
	var desliza := FilasUI.scroll(arriba)
	desliza.name = "HaciendaArriba"
	desliza.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.add_child(desliza)
	arriba.add_child(GraficoHacienda.crear(motor))  # R2-interfaz: caja, deuda, recaudación y balance de las últimas 26 semanas
	if bool(fees.get("activo", false)) and Desbloqueos.visible(motor, "fees"):  # R2-interfaz: sin sigla a secas, «¿Qué es esto?» plegable; R2: sin FEES antes de 2007
		var nf := Plegable.crear(Idioma.t("Fondo de reserva (%s): %s puntos guardados.") % [String(fees["sigla"]), Tema.dec(float(fees["monto"]), 1)], Idioma.t("¿Qué es esto?"),
				Idioma.t("Es el ahorro del Fisco para los años malos. Lo que la caja recibe sobre 100 va aquí, y si la caja baja de %d el fondo la repone sola.") % int(fees["rescate_bajo"]))
		nf.name = "NotaFEES"
		arriba.add_child(nf)
	arriba.add_child(AccionesRapidas.panel_impuestos(motor, avisar, tras))  # impuestos arriba (§DF) y el presupuesto debajo
	var pp := PanelPresupuesto.crear(motor, avisar, tras)  # Ley de Presupuestos, subsidios y presupuesto extra a ministerios
	pp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pp.size_flags_stretch_ratio = 1.3
	c.add_child(pp)
	return c


static func abre_informe(capa: Control, motor: MotorTurno) -> Callable:
	## Destino del aviso breve del informe (Toast): lo abre sobre la pantalla del día.
	return func() -> void: capa.add_child(informe(motor))


static func informe(motor: MotorTurno) -> Control:
	## El último informe trimestral publicado, en una capa con «Volver» (Atrás también la cierra).
	var capa := FilasUI.capa_opaca()
	capa.name = "HojaInformeEconomico"
	Tapa.cubrir(capa)
	var col := FilasUI.col(8)
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = Disposicion.lado(16.0, 760.0)
	col.offset_right = -Disposicion.lado(16.0, 760.0)
	col.offset_top = Tema.margen_superior() + 8.0
	col.offset_bottom = -12.0 - Tema.margen_inferior()
	capa.add_child(col)
	col.add_child(FilasUI.scroll(InformeEconomico.crear(motor.economia.informe())))
	var volver := Tema.boton("Volver", Tema.PANEL, Tema.TEXTO, 15, 48)
	volver.name = "BotonVolverInforme"
	volver.pressed.connect(capa.queue_free)
	col.add_child(volver)
	TransicionVista.entrar(col, Vector2(0.0, TransicionVista.ALZA_HOJA))
	return capa


static func _partido(capa: Control, motor: MotorTurno, avisar: Callable, cambio: Callable) -> Control:
	var col := FilasUI.col(8)
	var p: Dictionary = motor.estado.partido
	var lineas: Array[String] = []
	if String(p.get("nombre", "")) != "":
		lineas.append("%s (%s)" % [String(p["nombre"]), String(p.get("sigla", ""))])
	if String(p.get("lema", "")) != "":
		lineas.append(Idioma.t("Lema: «%s»") % String(p["lema"]))
	if String(p.get("base_social", "")) != "":
		lineas.append(Idioma.t("Base social: %s") % String(p["base_social"]))
	if not lineas.is_empty():
		var l := Tema.etiqueta("\n".join(lineas), 13, Tema.TEXTO)
		l.name = "FichaPartido"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(FilasUI.tarjeta(l))
	var leg := PantallaFin.lineas_legado(motor)
	var tl := Tema.etiqueta(" ".join(leg) if not leg.is_empty() else Idioma.t("Legado de la carrera: todavía no cierras ningún gobierno."), 12, Tema.TEXTO_SUAVE)
	tl.name = "LegadoCarrera"
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var vl := HBoxContainer.new()
	vl.add_theme_constant_override("separation", 10)
	vl.add_child(FilasUI.medallon("building", 32.0))
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vl.add_child(tl)
	col.add_child(FilasUI.tarjeta(vl, FilasUI.HONDO))
	if motor.estado.etapa == "gobierno" and motor.catalogo_leyes.has("legado_gobierno"):  # §R15: el legado en curso y lo heredado
		col.add_child(TarjetaLegado.gobierno(motor))
	if motor.catalogo_leyes.has("personaje"):  # V3-20: la ficha del personaje (en el teléfono no hay menú de pausa)
		var bp := Tema.boton("Tu personaje  ›", Tema.ORO, Tema.TINTA, 14, 48)
		bp.name = "AbrirFichaPersonaje"
		EstiloBoton.con_icono(bp, "person", Tema.TINTA)
		bp.pressed.connect(func() -> void: capa.add_child(FichaPersonaje.crear(motor, avisar, cambio)))
		col.add_child(bp)
	var glo := Tema.boton_secundario("Glosario  ›", Tema.CREMA, 44)  # §FB #80 y #256: en el teléfono no hay menú de pausa
	glo.name = "AbrirGlosario"
	glo.pressed.connect(func() -> void: Glosario.abrir(capa, motor.catalogo_leyes))
	col.add_child(PantallaEnciclopedia.junto(glo, capa))
	if not motor.mod.habilidad.arbol().is_empty():  # V3-22: árbol de habilidades; se compra entre gobiernos (pantalla final)
		col.add_child(SeccionHabilidades.crear(motor, false))
	return FilasUI.scroll(col)
