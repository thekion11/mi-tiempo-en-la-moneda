class_name PantallaExpresidente
extends Control
## «Después de La Moneda» (§R21): 8 trimestres de vida pública tras el mandato. Arriba, tu reputación, tu influencia y la presión de la
## investigación si la hay; en el cuerpo, el foco del trimestre, la decisión de cierre pendiente o, al final, qué ser al dejar La Moneda.
## Toda regla vive en sim/expresidente.gd; aquí solo se muestra y se elige.

signal cambio  # una decisión quedó anotada: Main guarda
signal volver  # volver a la pantalla de fin
signal competir  # elegiste volver a competir: la carrera sigue
signal otro_cargo  # 26-dic-2026: elegiste buscar otro cargo público: la Carrera sigue (FlujoCarrera.desde_moneda)

var motor: MotorTurno
var _lista: VBoxContainer
var _aviso: Toast


static func abrir(main: Node) -> PantallaExpresidente:
	## Abre la etapa desde la pantalla de fin y la conecta con Main (guardar, volver al fin, seguir la carrera).
	var p := PantallaExpresidente.new()
	p.motor = main.motor
	p.motor.mod.expres.iniciar()
	p.cambio.connect(main.guardar)
	p.volver.connect(main.mostrar_fin)
	p.competir.connect(func() -> void:
		if bool(p.motor.continuar_carrera()["ok"]):
			p.motor.iniciar_turno()
			UrbanoBase.reiniciar()
			main.guardar()
			main.mostrar_dia())
	p.otro_cargo.connect(func() -> void: FlujoCarrera.desde_moneda(main))
	main.guardar()
	main._cambiar(p)
	return p


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(FilasUI.capa_opaca())
	_lista = FilasUI.col(10)
	var sc := FilasUI.scroll(_lista)
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.offset_left = 16.0
	sc.offset_right = -16.0
	sc.offset_top = 24.0
	sc.offset_bottom = -16.0
	add_child(sc)
	_aviso = Toast.new()
	add_child(_aviso)
	_armar()


func _armar() -> void:
	for h in _lista.get_children():
		h.queue_free()
	var ex := motor.mod.expres
	var st := ex.estado()
	var cfg := ex.cfg()
	var tit := Tema.etiqueta(tr("Después de La Moneda"), 22, Tema.ORO, true)
	tit.name = "Titulo"
	_lista.add_child(tit)
	var t := int(st.get("t", 0))
	var n := int(cfg.get("trimestres", 8))
	_lista.add_child(Tema.etiqueta(tr("Trimestre %d de %d · dos años de vida pública") % [mini(t + 1, n), n] if t < n else tr("Tus dos años de vida pública terminaron"), 13, Tema.TEXTO_SUAVE))
	var gob := Tema.etiqueta(tr("Gobierna tu sector: %s") % ExpresidenteTextos.gobierno(motor) if SucesionCarrera.sector_propio(motor) else tr("Gobierna el otro sector: %s") % ExpresidenteTextos.gobierno(motor), 12, Tema.TEXTO)
	gob.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lista.add_child(gob)
	var dieta := _nota(tr("Terminaste tu mandato: recibes la dieta de expresidente. Se suspende si asumes un cargo pagado con fondos públicos, salvo la docencia.") if motor.estado.etapa == "fin_mandato" else tr("Tu gobierno no llegó al final: no hay dieta de expresidente y la gente lo recuerda."))
	dieta.name = "Dieta"
	_lista.add_child(dieta)
	_lista.add_child(_cifras(st))
	if t > 0:
		var nt := ex.noticia(t)
		if not nt.is_empty():
			var v := FilasUI.col(2)
			v.add_child(Tema.etiqueta(tr("Mientras tanto"), 11, Tema.ORO))
			v.add_child(_nota(Idioma.t(String(nt["texto"])).replace("{ley}", Idioma.t(String(nt["ley"]))).replace("{obra}", Idioma.t(String(nt["obra"])))))
			_lista.add_child(FilasUI.tarjeta(v, Tema.PANEL.darkened(0.15)))
	if ex.terminada():
		_final(ex)
	elif ex.pide_cierre() != "":
		_cierre(ex, ex.pide_cierre())
	elif t < n:
		_focos(ex, st)
	else:
		_destinos(ex)
	var atras := PantallaFin._secundario(Tema.boton(tr("Ver el resumen del mandato"), Color.TRANSPARENT, Tema.TEXTO, 13, 44))
	atras.name = "VerResumen"
	atras.pressed.connect(func() -> void: volver.emit())
	_lista.add_child(atras)


func _cifras(st: Dictionary) -> Control:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var datos := [[tr("Reputación"), float(st.get("rep", 0.0)), Tema.ORO], [tr("Influencia"), float(st.get("inf", 0.0)), Tema.CELESTE]]
	if not (st.get("esq", []) as Array).is_empty() and not (st.get("cierres", {}) as Dictionary).has("investigacion"):
		datos.append([tr("Presión judicial"), float(st.get("presion", 0.0)), Tema.BAJA])
	for d in datos:
		var v := FilasUI.col(4)
		v.add_child(Tema.etiqueta("%d" % roundi(float(d[1])), 20, d[2], true))
		v.add_child(Tema.etiqueta(String(d[0]), 11, Tema.TEXTO_SUAVE))
		v.add_child(FilasUI.chip_barra(float(d[1]), d[2]))
		var tj := FilasUI.tarjeta(v)
		tj.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(tj)
	return fila


func _focos(ex: Expresidente, st: Dictionary) -> void:
	_lista.add_child(FilasUI.titulo(tr("¿En qué pones tu tiempo este trimestre?")))
	for k in ex.caminos():
		var v := FilasUI.col(6)
		v.add_child(Tema.etiqueta(ExpresidenteTextos.camino(k), 15, Tema.TEXTO, true))
		var d := Tema.etiqueta(ExpresidenteTextos.descripcion(k, int(st["foco"][k]), int(ex.cfg()["focos_cierre"])), 12, Tema.TEXTO_SUAVE)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(d)
		if k == "sucesor" and String(st["sucesor"]) == "":
			v.add_child(Tema.etiqueta(tr("¿A quién bendices?"), 12, Tema.ORO))
			for c in ex.candidatos():
				var nom := String(c["nombre"]) if String(c["id"]) != "partido" else tr("Alguien de tu partido")
				var b := Tema.boton(nom, Tema.PANEL.lightened(0.1), Tema.TEXTO, 13, 44)
				b.name = "Sucesor_" + String(c["id"])
				var cid := String(c["id"])
				b.pressed.connect(func() -> void: _hacer(ex.enfocar("sucesor", cid)))
				v.add_child(b)
		else:
			var b := Tema.boton(tr("Este trimestre, esto"), Tema.ORO, Tema.TINTA, 14, 44)
			b.name = "Foco_" + k
			var kk := String(k)
			b.pressed.connect(func() -> void: _hacer(ex.enfocar(kk)))
			v.add_child(b)
		_lista.add_child(FilasUI.tarjeta(v))
	if ex.caminos().has("investigacion"):
		_lista.add_child(_nota(tr("Si no atiendes la investigación, avanza sola cada trimestre.")))


func _cierre(ex: Expresidente, camino: String) -> void:
	_lista.add_child(FilasUI.titulo(ExpresidenteTextos.pregunta_cierre(camino)))
	for op in (ex.cfg()["caminos"][camino]["cierre"] as Dictionary):
		var v := FilasUI.col(6)
		v.add_child(Tema.etiqueta(ExpresidenteTextos.opcion(String(op)), 15, Tema.TEXTO, true))
		var d := Tema.etiqueta(ExpresidenteTextos.efecto_opcion(String(op)), 12, Tema.TEXTO_SUAVE)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(d)
		var b := Tema.boton(tr("Decidir así"), Tema.ORO, Tema.TINTA, 14, 44)
		b.name = "Cierre_" + String(op)
		var o := String(op)
		b.pressed.connect(func() -> void: _hacer(ex.cerrar_camino(o)))
		v.add_child(b)
		_lista.add_child(FilasUI.tarjeta(v))


func _epilogo(ex: Expresidente) -> void:
	var ep := ex.epilogo()
	_lista.add_child(Tema.etiqueta(Idioma.t(String(ep["titulo"])), 17, Tema.ORO, true))
	for l in ep["lineas"]:
		_lista.add_child(_nota("· " + Idioma.t(String(l))))


func _destinos(ex: Expresidente) -> void:
	_epilogo(ex)
	_lista.add_child(FilasUI.titulo(tr("¿Qué ser al dejar La Moneda?")))
	for d in ex.destinos():
		var v := FilasUI.col(6)
		v.add_child(Tema.etiqueta(Idioma.t(String(d["nombre"])), 15, Tema.TEXTO if bool(d["ok"]) else Tema.TEXTO_SUAVE, true))
		v.add_child(_nota(Idioma.t(String(d["texto"]))))
		if bool(d["ok"]):
			var b := Tema.boton(tr("Ser esto"), Tema.ORO, Tema.TINTA, 14, 44)
			b.name = "Destino_" + String(d["id"])
			var id := String(d["id"])
			b.pressed.connect(func() -> void: _hacer(ex.elegir_destino(id)))
			v.add_child(b)
		else:
			v.add_child(Tema.etiqueta(ExpresidenteTextos.falta(String(d["falta"])), 12, Tema.BAJA_TEXTO))
		_lista.add_child(FilasUI.tarjeta(v))


func _final(ex: Expresidente) -> void:
	_epilogo(ex)
	var st := ex.estado()
	for d in ex.destinos():
		if String(d["id"]) == String(st["destino"]):
			_lista.add_child(Tema.etiqueta(Idioma.t(String(d["nombre"])), 15, Tema.TEXTO, true))
			_lista.add_child(_nota(Idioma.t(String(d["texto"]))))
	_lista.add_child(Tema.etiqueta(ExpresidenteTextos.legado(float(st["bono"])), 13, Tema.ORO))
	if ex.vuelve():
		var b := Tema.boton(tr("Volver a competir"), Tema.ORO, Tema.TINTA, 15, 52)
		b.name = "Competir"
		b.pressed.connect(func() -> void: competir.emit())
		_lista.add_child(b)
	if ex.a_carrera():
		var c := Tema.boton(tr("Buscar otro cargo público"), Tema.ORO, Tema.TINTA, 15, 52)
		c.name = "OtroCargo"
		c.pressed.connect(func() -> void: otro_cargo.emit())
		_lista.add_child(c)


func _nota(texto: String) -> Label:
	var l := Tema.etiqueta(texto, 12, Tema.TEXTO_SUAVE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _hacer(r: Dictionary) -> void:
	if not bool(r.get("ok", false)):
		_aviso.mostrar(Razones.texto(r))
		return
	if r.has("resultado"):
		_aviso.mostrar(Idioma.t(String(ExpresidenteTextos.linea(motor.mod.expres.cfg(), String(r["resultado"])))))
	cambio.emit()
	_armar()
