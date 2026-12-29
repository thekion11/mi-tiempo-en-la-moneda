class_name PantallaCongresoElecto
extends RefCounted
## Resultado de la elección parlamentaria conjunta con la 1ª vuelta (etapa 2 de docs/DISENO_CONGRESO_ELECCION.md,
## docs/DECISIONES.md §DR). Lee estado.extra["congreso"] (sim/eleccion_parlamentaria.gd) y rearma, con el mismo D'Hondt y
## la misma configuración, cuántos escaños sacan las listas rivales: solo lectura, no cambia ningún resultado.
## Se ve a pantalla completa tras la 1ª vuelta y, después, dentro de la pestaña «Congreso».

const LISTAS := ["Tu lista", "Lista rival A", "Lista rival B", "Lista rival C"]  # sin partida (o sin catálogo de partidos); con partida, ListasRivales
const GRIS := Color("#9AA9C0")


static func colores() -> Array:
	return [Tema.ORO, Tema.mal(), GRIS, Tema.PANEL.lightened(0.35)]


static func _ciclo(motor: MotorTurno, cong: Dictionary) -> int:
	## Ciclo en que se votó: el grupo del Senado guardado dice su paridad (tras asumir, el ciclo de la partida puede ser otro).
	var c := int(motor.estado.ciclo)
	if EleccionParlamentaria.grupo_senado(c) != String(cong.get("grupo", EleccionParlamentaria.grupo_senado(c))):
		c -= 1
	return maxi(1, c)


static func _votos(voto_lista: float, rivales: Array) -> Array:
	var v: Array = [voto_lista]
	for w in rivales:
		v.append((100.0 - voto_lista) * float(w))
	return v


static func resumen(motor: MotorTurno) -> Dictionary:
	## {camara: [propios, A, B, C], senado: [...], total_camara, total_senado, regiones: [{id, nombre, camara: [...], senado: [...], renovado, voto_lista}]}.
	## Vacío si todavía no hubo elección parlamentaria.
	var cong: Dictionary = motor.estado.extra.get("congreso", {})
	var cfg: Dictionary = motor.catalogo_leyes.get("congreso_electo", {})
	if cong.is_empty() or cfg.is_empty() or (cong.get("por_region", {}) as Dictionary).is_empty():
		return {}  # sin elección (o con la bancada fija de un escenario que empieza en el gobierno, §FD) no hay resultado que mostrar
	var rivales: Array = cfg["reparto_rivales"]
	var n := rivales.size() + 1
	var dip_cfg: Dictionary = EleccionParlamentaria.diputados_del_ciclo(cfg, _ciclo(motor, cong))
	var sen_cfg: Dictionary = cfg["senadores_por_region"]
	var camara: Array = []
	var senado: Array = []
	camara.resize(n)
	camara.fill(0)
	senado.resize(n)
	senado.fill(0)
	var filas: Array = []
	var no_votados := 0
	var por_region: Dictionary = cong.get("por_region", {})
	for id in por_region:
		var r: Dictionary = por_region[id]
		var votos := _votos(float(r["voto_lista"]), rivales)
		var d: Array = Array(EleccionParlamentaria.dhondt(votos, int(dip_cfg.get(id, 0))))
		var s: Array = []
		var ns := int(sen_cfg.get(id, 0))
		if bool(r["renovado"]):
			s.assign(EleccionParlamentaria.dhondt(votos, ns))
		elif int(r["senadores"]) > 0:  # elegidos en la elección anterior: los rivales se reparten el resto según su peso
			s = [int(r["senadores"])]
			s.append_array(EleccionParlamentaria.dhondt(rivales, ns - int(r["senadores"])))
		else:
			no_votados += ns
		if r.has("distritos"):  # etapa 6 (§EC): la suma de los 28 distritos reales, ya repartidos en sim/
			d = _suma_distritos(r["distritos"], n)
		elif int(d[0]) > int(r["diputados"]):  # lista con menos candidatos que escaños (etapa previa, §DZ): el resto va a los rivales
			d = _con_tope(int(r["diputados"]), rivales, int(dip_cfg.get(id, 0)))
		if bool(r["renovado"]) and int(s[0]) > int(r["senadores"]):
			s = _con_tope(int(r["senadores"]), rivales, ns)
		for i in n:
			camara[i] += d[i]
			if not s.is_empty():
				senado[i] += int(s[i])
		filas.append({"id": id, "nombre": PantallaEleccion._nombre(motor.regiones.catalogo, String(id)), "camara": Array(d), "senado": s,
			"renovado": bool(r["renovado"]), "voto_lista": float(r["voto_lista"]), "total_dip": int(dip_cfg.get(id, 0)), "total_sen": ns,
			"distritos": r.get("distritos", [])})
	if no_votados > 0:  # primera elección: la mitad que no se votó conserva sus escaños (los tuyos, según la afiliación)
		var hered := mini(int(cong.get("heredado", 0)), no_votados)
		senado[0] += hered
		var resto := EleccionParlamentaria.dhondt(rivales, no_votados - hered)
		for i in rivales.size():
			senado[i + 1] += resto[i]
	filas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["total_dip"]) > int(b["total_dip"]))
	var tc := 0
	var ts := 0
	for i in n:
		tc += int(camara[i])
		ts += int(senado[i])
	return {"camara": camara, "senado": senado, "total_camara": tc, "total_senado": ts, "regiones": filas,
		"propios_camara": int(cong["diputados"]), "propios_senado": int(cong["senadores"]), "heredado": int(cong.get("heredado", 0))}


static func mayoria(total: int) -> int:
	## Mayoría absoluta de la cámara: más de la mitad de sus miembros.
	return total / 2 + 1


static func texto_mayoria(propios: int, total: int) -> String:
	var m := mayoria(total)
	if propios >= m:
		return Idioma.t("Tu bancada tiene mayoría propia: %d de %d (mayoría: %d).") % [propios, total, m]
	if m - propios == 1:
		return Idioma.t("Sin mayoría propia: te falta 1 para %d de %d. Necesitas aliados.") % [m, total]
	return Idioma.t("Sin mayoría propia: te faltan %d para %d de %d. Necesitas aliados.") % [m - propios, m, total]


static func _camara(titulo: String, bloques: Array, total: int, compacto: bool, listas: Array = LISTAS) -> VBoxContainer:
	var col := FilasUI.col(4)
	var fila := HBoxContainer.new()
	var t := Tema.etiqueta_corta(titulo, 15, Tema.TEXTO, true)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # 27-dic-2026: «Cámara de Diputadas y Diputados» + «155 escaños» pedía 403 px en 390
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(t)
	fila.add_child(Tema.etiqueta_corta(Idioma.t("%d escaños") % total, 11, Tema.TEXTO_SUAVE))
	col.add_child(fila)
	var cols := colores()
	if compacto:  # pestaña Congreso: una barra apilada (los hemiciclos de la bancada ya están arriba)
		var barra := HBoxContainer.new()
		barra.add_theme_constant_override("separation", 1)
		barra.custom_minimum_size.y = 14
		for i in bloques.size():
			if int(bloques[i]) <= 0:
				continue
			var tramo := ColorRect.new()
			tramo.color = cols[i]
			tramo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tramo.size_flags_stretch_ratio = float(bloques[i])
			barra.add_child(tramo)
		_crecer(barra)
		col.add_child(barra)
	else:
		var h := Hemiciclo.new()
		h.custom_minimum_size = Vector2(0, 150 if total < 100 else 170)
		var b: Array = []
		for i in bloques.size():
			b.append([int(bloques[i]), cols[i]])
		h.configurar_bloques(total, b, int(bloques[0]), Idioma.t("tu bancada"))
		col.add_child(h)
		h.animar(0.8, true)  # los escaños se ocupan lista por lista y al final brilla tu bancada
	var ley := HFlowContainer.new()
	ley.add_theme_constant_override("h_separation", 10)
	for i in bloques.size():
		var par := HBoxContainer.new()
		par.add_child(Icono.crear("dot", cols[i], 12.0))
		par.add_child(Tema.etiqueta_corta("%s %d" % [Idioma.t(String(listas[i])) if i < listas.size() else Idioma.t("Otra"), int(bloques[i])], 11, Tema.TEXTO_SUAVE))
		ley.add_child(par)
	col.add_child(ley)
	col.add_child(Tema.etiqueta(texto_mayoria(int(bloques[0]), total), 12, Tema.bien() if int(bloques[0]) >= mayoria(total) else Tema.ORO, false, 600))
	return col


static func _crecer(barra: Control) -> void:
	## La barra apilada se extiende desde la izquierda (con «Reducir movimiento», solo se funde). Los números van en la leyenda de abajo.
	if not Movimiento.activo():
		return
	var intenso := Movimiento.intenso()
	barra.modulate.a = 0.0
	barra.create_tween().tween_method(func(t: float) -> void:
		barra.modulate.a = minf(1.0, t * 3.0)
		if intenso:
			barra.scale.x = t, 0.0, 1.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func detalle_region(f: Dictionary, listas: Array = LISTAS) -> String:
	## Texto del detalle que se abre al tocar una región.
	var d: Array = f["camara"]
	var partes: Array = []
	for i in d.size():
		partes.append("%s %d" % [Idioma.t(String(listas[i])), int(d[i])])
	var t := Idioma.t("Tu lista sacó %s de los votos. Diputados (%d): %s.") % [Tema.pct(float(f["voto_lista"])), int(f["total_dip"]), ", ".join(partes)]
	var s: Array = f["senado"]
	if bool(f["renovado"]):
		var ps: Array = []
		for i in s.size():
			ps.append("%s %d" % [Idioma.t(String(listas[i])), int(s[i])])
		t += Idioma.t(" Senado (se renovó, %d): %s.") % [int(f["total_sen"]), ", ".join(ps)]
	elif not s.is_empty():
		t += Idioma.t(" Senado: no se votó; conservas %d de %d senadores.") % [int(s[0]), int(f["total_sen"])]
	else:
		t += Idioma.t(" Senado: no se votó esta vez; sus %d senadores siguen de la elección anterior.") % int(f["total_sen"])
	for x in f.get("distritos", []):
		t += Idioma.t("\nDistrito %d (%d): tú %d · %s · %d candidatos") % [int(x["numero"]), int(x["escanos"]), int(x["listas"][0]), Tema.pct(float(x["voto_lista"])), int(x["candidatos"])]
	return t


static func _suma_distritos(ds: Array, n: int) -> Array:
	var d: Array = []
	d.resize(n)
	d.fill(0)
	for x in ds:
		for i in n:
			d[i] += int(x["listas"][i])
	return d


static func _fila_region(f: Dictionary, listas: Array = LISTAS) -> VBoxContainer:
	var caja := FilasUI.col(2)
	var d: Array = f["camara"]
	var s: Array = f["senado"]
	var sen := (Idioma.t("%d de %d sen.") % [int(s[0]), int(f["total_sen"])]) if not s.is_empty() else Idioma.t("Senado no votó")
	var b := FilasUI.fila_boton([[String(f["nombre"]), 12, Tema.TEXTO, false], [Idioma.t("%d de %d dip. · %s · ver detalle") % [int(d[0]), int(f["total_dip"]), sen], 11, Tema.TEXTO_SUAVE]], Tema.PANEL, 52.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.name = "Region_" + String(f["id"])
	caja.add_child(b)
	var det := Tema.etiqueta(detalle_region(f, listas), 11, Tema.TEXTO)
	det.visible = false
	det.name = "Detalle"
	caja.add_child(det)
	b.pressed.connect(func() -> void:
		det.visible = not det.visible
		Feedback.sonar("toque"))
	return caja


static func vista(motor: MotorTurno, compacto: bool = false, a: ArmadoPorPartes = null) -> VBoxContainer:
	## Contenido de la elección parlamentaria: cámaras por lista, mayoría y regiones tocables. Null si no hubo elección. Con `a`, cada
	## región es una pieza del armado por partes del Congreso (FPS 29-dic-2026).
	var r := resumen(motor)
	if r.is_empty():
		return null
	var nombres: Dictionary = motor.catalogo_leyes["congreso"]["nombres"]
	var col := FilasUI.col(10)
	col.name = "CongresoElecto"
	if compacto:
		col.add_child(Tema.etiqueta("Elección parlamentaria", 15, Tema.TEXTO, true))
	var camaras: BoxContainer = col
	if Disposicion.activa() and not compacto:  # escritorio horizontal: las dos cámaras lado a lado
		camaras = HBoxContainer.new()
		camaras.add_theme_constant_override("separation", 24)
		col.add_child(camaras)
	var listas := ListasRivales.nombres(motor)  # §R13: las listas rivales con los partidos y el bloque de la partida
	var c1 := _camara(Idioma.t(String(nombres["camara"])), r["camara"], int(r["total_camara"]), compacto, listas)
	var c2 := _camara(Idioma.t("%s (renovación parcial)") % Idioma.t(String(nombres["senado"])), r["senado"], int(r["total_senado"]), compacto, listas)
	for c in [c1, c2]:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		camaras.add_child(FilasUI.tarjeta(c) if not compacto else c)
	var nota := Idioma.t("En la 1ª vuelta se votaron los %d diputados y la mitad del Senado que tocaba; reparto D'Hondt por distrito (Cámara) y por región (Senado).") % int(r["total_camara"])
	if int(r["heredado"]) > 0:
		nota += Idioma.t(" En las regiones que no votaron senadores conservas %d escaños de tu partido.") % int(r["heredado"])
	col.add_child(Tema.etiqueta(nota, 11, Tema.TEXTO_SUAVE))
	col.add_child(FilasUI.titulo("Por región (toca una para ver el detalle)"))
	var lista := FilasUI.col(6)
	lista.name = "Regiones"
	for f in r["regiones"]:
		ArmadoPorPartes.en(a, lista, func() -> Node: return _fila_region(f, listas))
	col.add_child(lista)
	col.add_child(FilasUI.nota("Partidos ficticios o del escenario; el reparto entre listas rivales es ilustrativo."))
	return col


static func crear(motor: MotorTurno, al_continuar: Callable) -> Control:
	## Pantalla completa tras la 1ª vuelta, con el mismo marco que la de la elección presidencial.
	var raiz := FilasUI.capa_opaca()
	raiz.name = "PantallaCongresoElecto"
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", roundi(Disposicion.lado(24.0, 900.0)))
	m.add_theme_constant_override("margin_right", roundi(Disposicion.lado(24.0, 900.0)))
	m.add_theme_constant_override("margin_top", roundi(maxf(36.0, Tema.margen_superior())))
	m.add_theme_constant_override("margin_bottom", 113)  # deja libre el botón principal del pie
	raiz.add_child(m)
	var v := FilasUI.col(8)
	m.add_child(v)
	v.add_child(Tema.etiqueta("ELECCIÓN PARLAMENTARIA · 1ª VUELTA", 10, Tema.ORO, true))
	var r := resumen(motor)
	var propios := int(r.get("camara", [0])[0]) if not r.is_empty() else 0
	v.add_child(Tema.etiqueta(Idioma.t("Tu bancada: %d diputados y %d senadores") % [propios, int(r.get("senado", [0])[0]) if not r.is_empty() else 0], 22, Tema.TEXTO, true))
	var cuerpo := vista(motor)
	if cuerpo != null:
		v.add_child(FilasUI.scroll(cuerpo))
	var b := FilasUI.boton_pie(Idioma.t("Seguir"), 900.0)
	b.pressed.connect(func() -> void:
		raiz.queue_free()
		al_continuar.call())
	raiz.add_child(b)
	raiz.set_meta("atras", "Toca el botón de abajo para seguir.")
	return Tapa.cubrir(raiz, false)


static func tras_vuelta(capa: Control, motor: MotorTurno, ronda: int, seguir: Callable) -> void:
	## Tras la 1ª vuelta (pantalla de la elección presidencial), el Congreso que salió de ella; si no hubo, sigue de largo.
	if ronda == 1 and motor.estado.extra.has("congreso"):
		capa.add_child(crear(motor, seguir))
	else:
		seguir.call()


static func _con_tope(propios: int, rivales: Array, total: int) -> Array:
	## Reparto de una región cuando tu lista gana menos escaños de los que su voto daría: los tuyos y el resto por D'Hondt entre los rivales.
	var r: Array = [propios]
	r.append_array(EleccionParlamentaria.dhondt(rivales, total - propios))
	return r
