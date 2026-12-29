class_name PantallaDesafio
extends Control
## «Desafío de la semana» (idea 8 del dueño, 15-dic-2026; v2 del 24-dic-2026, docs/DECISIONES.md › «Desafío de la semana v2»), capa
## sobre el menú: cuenta regresiva al próximo desafío (lunes a las 00:00 de Chile), racha de semanas jugadas, la ficha de la semana (país y
## escenario, crisis central, modificador) y sus reglas fijas, el botón para jugarlo, la tabla de la semana (tus intentos y los códigos de
## amigos, comprobados aquí), el reto de transporte (FichaReto) y tus semanas anteriores. Sin servidor ni cuentas: todo vive en este dispositivo.

signal jugar(partido: Dictionary, semilla: int)

var datos: Dictionary = {}
var hay_guardado: bool = false
var semana: Dictionary = {}  # DesafioSemanal.semana_iso; vacío = la de hoy en Chile (las pruebas fijan otra)
var ahora: int = -1  # instante (unix) para la cuenta regresiva; -1 = el reloj del sistema (las pruebas fijan otro)
var _cuenta: Label
var _tabla: VBoxContainer
var _aviso: Toast


func _hora() -> Dictionary:
	return datos["leyes"]["desafio_semanal"].get("hora_chile", {})


func _ready() -> void:
	set_meta("atras", queue_free)  # botón Atrás de Android y Esc
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Tema.OCEANO  # el mismo fondo que la galería, los informes y las capas de gestión
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	Tapa.cubrir(self, false)
	if semana.is_empty():
		semana = DesafioSemanal.semana_de_hoy(_hora())
	var clave := String(semana["clave"])
	var cond := DesafioSemanal.condiciones(clave, datos["leyes"], datos["regiones"], datos["ideologia"])
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, roundi(Disposicion.lado(20.0, 760.0)))
	mc.add_theme_constant_override("margin_top", roundi(maxf(40.0, Tema.margen_superior() + 8.0)))
	mc.add_theme_constant_override("margin_bottom", 24)
	add_child(mc)
	var col := FilasUI.col(10)
	mc.add_child(col)
	col.add_child(Tema.etiqueta(Idioma.t("DESAFÍO DE LA SEMANA"), 11, Tema.ORO, true))
	col.add_child(Tema.etiqueta(Idioma.t("Semana %d de %d") % [int(semana["semana"]), int(semana["anio"])], FilasUI.TAM_TITULO_PANTALLA, Tema.TEXTO, true))
	_cuenta = Tema.etiqueta("", 12, Tema.TEXTO_SUAVE)
	_cuenta.name = "CuentaRegresiva"
	col.add_child(_cuenta)
	_actualizar_cuenta()
	var reloj := Timer.new()
	reloj.wait_time = 1.0
	reloj.autostart = true
	reloj.timeout.connect(_actualizar_cuenta)
	add_child(reloj)
	var lista := FilasUI.col(10)
	col.add_child(FilasUI.scroll(lista))
	lista.add_child(_racha(clave))
	lista.add_child(_ficha(cond))
	lista.add_child(_reglas(cond))
	if hay_guardado:
		lista.add_child(Tema.etiqueta(Idioma.t("Jugar el desafío reemplaza la partida guardada en esta ranura."), 12, Tema.CREMA))
	var b := Barras.boton_jugar()
	b.text = Idioma.t("Jugar el desafío")
	b.name = "JugarDesafio"
	b.pressed.connect(func() -> void: jugar.emit(DesafioSemanal.partido(cond, datos), int(cond["semilla"])))
	lista.add_child(b)
	lista.add_child(FichaReto.crear(datos, clave))
	_tabla = FilasUI.col(6)
	_tabla.name = "TablaSemana"
	lista.add_child(FilasUI.tarjeta(_tabla))
	refrescar_tabla()
	lista.add_child(_ranking(clave))
	lista.add_child(FilasUI.nota(Idioma.t("Todo es local: tus intentos y la tabla se guardan solo en este dispositivo y no se envía nada a ninguna parte. Para comparar, al terminar copia tu resultado (trae un código) y pégalo en Reddit, itch.io o un chat; quien lo pegue aquí lo comprueba reproduciendo tu partida.")))
	var cerrar := Tema.boton_secundario(Idioma.t("Cerrar"), Tema.CREMA, 48.0)  # un solo botón rojo por pantalla: el de jugar
	cerrar.name = "CerrarDesafio"
	if Disposicion.activa():
		cerrar.custom_minimum_size.x = 360.0
		cerrar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cerrar.pressed.connect(queue_free)
	col.add_child(cerrar)
	Movimiento.escalonar(lista, 0.0, 0.04)


func _actualizar_cuenta() -> void:
	if not is_instance_valid(_cuenta):
		return
	var unix := ahora if ahora >= 0 else int(Time.get_unix_time_from_system())
	_cuenta.text = Idioma.t("Iguales para todos, %s. Nuevo desafío en %s (lunes a las 00:00, hora de Chile).") % [rango(semana), cuenta(DesafioSemanal.segundos_al_cambio(unix, _hora()))]


static func cuenta(seg: int) -> String:
	## «3 d 4 h», «5 h 12 min» o «12 min»: lo que falta para el próximo desafío.
	var d := seg / 86400
	var h := (seg % 86400) / 3600
	var m := (seg % 3600) / 60
	if d > 0:
		return Idioma.t("%d d %d h") % [d, h]
	if h > 0:
		return Idioma.t("%d h %d min") % [h, m]
	return Idioma.t("%d min") % maxi(1, m)


func _racha(clave: String) -> Control:
	var r := RankingDesafio.racha(clave)
	var v := FilasUI.col(4)
	v.name = "Racha"
	var actual := int(r["actual"])
	v.add_child(Tema.etiqueta(Idioma.t("Racha: %s seguidas") % Tema.cuantos(actual, "semana", "semanas") if actual > 0 else Idioma.t("Racha: todavía ninguna"), 16, Tema.ORO, true))
	var t := Idioma.t("Esta semana ya cuenta.") if bool(r["esta_semana"]) else (Idioma.t("Juega antes del lunes para no cortarla.") if actual > 0 else Idioma.t("Juega esta semana para empezar una."))
	if int(r["mejor"]) > actual:
		t += " " + Idioma.t("Tu mejor racha: %s.") % Tema.cuantos(int(r["mejor"]), "semana", "semanas")
	v.add_child(Tema.etiqueta(t, 12, Tema.TEXTO))
	return FilasUI.tarjeta(v, Tema.PANEL, Tema.ORO)


func _ficha(cond: Dictionary) -> Control:
	## País y escenario, crisis central y modificador: lo que todos enfrentan esta semana.
	var v := FilasUI.col(6)
	v.name = "Ficha"
	v.add_child(Tema.etiqueta(Idioma.t("LA SEMANA"), 10, Tema.ORO, true))
	_fila(v, Idioma.t("País"), Idioma.t("Chile"))
	_fila(v, Idioma.t("Escenario"), CodigoDesafio.titulo_escenario(String(cond["clave"]), datos))
	var cr := DesafioSemanal.crisis_de_la_semana(cond, datos, DesafioSemanal.escenario(cond, datos))  # la que cabe en la época
	if not cr.is_empty():
		_fila(v, Idioma.t("Crisis"), Idioma.t("%s, en la semana %d de gobierno") % [CodigoDesafio.nombre_crisis(String(cr["tipo"]), datos["leyes"]), int(cr["semana"])])
	var mod: Dictionary = cond["modificador"]
	_fila(v, Idioma.t("Modificador"), Idioma.t(String(mod["nombre"])))
	v.add_child(Tema.etiqueta(Idioma.t(String(mod["descripcion"])), 12, Tema.TEXTO_SUAVE))
	return FilasUI.tarjeta(v)


func _reglas(cond: Dictionary) -> Control:
	var leyes: Dictionary = datos["leyes"]
	var region := String(cond["region"])
	for r in datos["regiones"]:
		if String(r["id"]) == region:
			region = String(r["nombre"])
	var v := FilasUI.col(6)
	v.name = "Reglas"
	v.add_child(Tema.etiqueta(Idioma.t("REGLAS FIJAS"), 10, Tema.ORO, true))
	if String(cond.get("inicio", "")) == "gobierno":
		_fila(v, Idioma.t("Empiezas"), Idioma.t("En La Moneda, semana 1 de gobierno"))
	_fila(v, Idioma.t("Duración"), Idioma.t("%d semanas de gobierno") % int(leyes["partida_corta"]["semanas_gobierno"]) if String(cond["duracion"]) == "corta" else Idioma.t(String(leyes["partida_corta"]["nombre_completa"])))
	_fila(v, Idioma.t("Partido"), "%s (%s)" % [Idioma.t(String(cond["nombre"])), String(cond["sigla"])])
	_fila(v, Idioma.t("Bastión"), Idioma.t(region))
	_fila(v, Idioma.t("Dificultad"), Idioma.t(String(leyes["dificultad"]["niveles"][cond["dificultad"]]["nombre"])))
	_fila(v, Idioma.t("Habilidad"), Idioma.t(String(leyes["habilidades"]["opciones"][cond["habilidad"]].get("nombre", cond["habilidad"]))))
	_fila(v, Idioma.t("Trucos"), Idioma.t("No: una partida con trucos no entra a la tabla"))
	v.add_child(Tema.etiqueta(Idioma.t("Puntaje: el del legado de tu periodo (aprobación, promesas cumplidas, obras, caja y capital). La semilla es la misma para todos."), 12, Tema.TEXTO_SUAVE))
	return FilasUI.tarjeta(v)


static func _fila(v: VBoxContainer, k: String, valor: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var e := Tema.etiqueta(k, 12, Tema.TEXTO_SUAVE)
	Ajustes.fijar_ancho(e, 96.0)
	e.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	h.add_child(e)
	var val := Tema.etiqueta(valor, 13, Tema.TEXTO, false, 600)
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(val)
	v.add_child(h)


func refrescar_tabla() -> void:
	## Tabla de la semana: tu mejor intento y los resultados de amigos ya comprobados, con el botón para agregar otro.
	for h in _tabla.get_children():
		_tabla.remove_child(h)
		h.queue_free()
	var clave := String(semana["clave"])
	_tabla.add_child(FilasUI.titulo(Idioma.t("Tabla de la semana")))
	var filas := TablaDesafio.filas(clave)
	if filas.is_empty():
		_tabla.add_child(Tema.etiqueta(Idioma.t("Vacía. Juega el desafío o pega el código de un amigo para comparar."), 12, Tema.TEXTO_SUAVE))
	for i in range(filas.size()):
		var f: Dictionary = filas[i]
		var h := HBoxContainer.new()
		h.name = "Fila_%d" % i
		h.add_theme_constant_override("separation", 6)
		var cal := String(f.get("crisis", ""))
		var t := Tema.etiqueta(Idioma.t("%d. %s · %s puntos · %s · %s %%") % [i + 1, String(f["alias"]), Tema.miles(int(f["puntaje"])),
			Idioma.t(String(CodigoDesafio.FINALES.get(String(f["final"]), f["final"]))), Tema.dec(float(f["aprobacion"]))]
			+ ((" · " + Idioma.t("crisis %s") % Idioma.t(String(CodigoDesafio.CALIDAD[cal]))) if CodigoDesafio.CALIDAD.has(cal) else ""), 13, Tema.ORO if bool(f.get("propia", false)) else Tema.TEXTO)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		if not bool(f.get("propia", false)):
			var q := Tema.boton_secundario(Idioma.t("Quitar"), Tema.CREMA, 44.0)
			q.name = "Quitar"
			var hu := String(f["huella"])
			q.pressed.connect(func() -> void:
				TablaDesafio.quitar(clave, hu)
				refrescar_tabla.call_deferred())
			h.add_child(q)
		_tabla.add_child(h)
	var ag := Tema.boton_secundario(Idioma.t("Agregar el código de un amigo"), Tema.ORO, 48.0)
	ag.name = "AgregarCodigo"
	ag.pressed.connect(func() -> void: add_child(HojaTablaDesafio.crear(self)))
	_tabla.add_child(ag)


func avisar(t: String) -> void:
	if _aviso == null:
		_aviso = Toast.new()
		add_child(_aviso)
	move_child(_aviso, get_child_count() - 1)
	_aviso.mostrar(t)


func _ranking(clave: String) -> Control:
	## Tus intentos de esta semana (los 10 mejores) y tu mejor resultado de las semanas anteriores.
	var v := FilasUI.col(6)
	v.add_child(FilasUI.titulo(Idioma.t("Tus intentos de esta semana")))
	var intentos := RankingDesafio.de_semana(clave)
	if intentos.is_empty():
		v.add_child(Tema.etiqueta(Idioma.t("Todavía no juegas el desafío de esta semana."), 12, Tema.TEXTO_SUAVE))
	for i in range(intentos.size()):
		var x: Dictionary = intentos[i]
		v.add_child(Tema.etiqueta(Idioma.t("%d. %s puntos · %s · %s %% · %s") % [i + 1, Tema.miles(int(x["puntaje"])),
			Idioma.t(String(RankingDesafio.RESULTADOS.get(String(x["resultado"]), x["resultado"]))), Tema.dec(float(x["aprobacion"])), String(x["fecha"])], 13, Tema.TEXTO if i > 0 else Tema.ORO))
	if not intentos.is_empty() and String(intentos[0].get("codigo", "")).begins_with(AlmacenEscenarios.PREFIJO_CODIGO):
		var cp := Tema.boton_secundario(Idioma.t("Copiar mi mejor resultado"), Tema.CREMA, 48.0)
		cp.name = "CopiarMejor"
		var mejor: Dictionary = intentos[0]
		cp.pressed.connect(func() -> void:
			ReporteFallo.copiar(CodigoDesafio.texto_reddit(mejor, datos["leyes"], CodigoDesafio.titulo_escenario(clave, datos), String(mejor["codigo"])))
			avisar(Idioma.t("Resultado copiado: pégalo en Reddit, itch.io o un chat para comparar.")))
		v.add_child(cp)
	var antes := RankingDesafio.mejores_semanas(clave)
	if not antes.is_empty():
		v.add_child(FilasUI.titulo(Idioma.t("Tus semanas anteriores")))
		for x in antes:
			var mod := DesafioSemanal.modificador(datos["leyes"], String(x["modificador"]))
			v.add_child(Tema.etiqueta(Idioma.t("%s · %s: %s puntos") % [String(x["semana"]), Idioma.t(String(mod.get("nombre", x["modificador"]))), Tema.miles(int(x["puntaje"]))], 12, Tema.TEXTO))
	return v


static func rango(info: Dictionary) -> String:
	## La semana en palabras en el idioma activo: como DesafioSemanal.texto_rango (sim/, en español), con las plantillas y los meses por
	## Idioma.t («del 14 al 20 de diciembre de 2026» / «14–20 December 2026»).
	var a := String(info["lunes"]).split("-")
	var b := String(info["domingo"]).split("-")
	var ma := Idioma.t(String(DesafioSemanal.MESES[int(a[1]) - 1]))
	var mb := Idioma.t(String(DesafioSemanal.MESES[int(b[1]) - 1]))
	if a[0] != b[0]:
		return Idioma.t("del %d de %s de %s al %d de %s de %s") % [int(a[2]), ma, a[0], int(b[2]), mb, b[0]]
	if a[1] != b[1]:
		return Idioma.t("del %d de %s al %d de %s de %s") % [int(a[2]), ma, int(b[2]), mb, b[0]]
	return Idioma.t("del %d al %d de %s de %s") % [int(a[2]), int(b[2]), mb, b[0]]
