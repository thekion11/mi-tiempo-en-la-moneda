class_name MapaVivo
extends RefCounted
## Capa viva del mapa de Chile (se redibuja sola, barata): regiones que suben o bajan laten en verde o coral, el bastión
## tiene un pulso dorado, las obras se mecen, las propuestas laten y los fuegos de obra terminada. Separada de MapaChile
## para no acercarse al tope de 450 líneas; sigue al zoom y a la cámara del mapa.


static func dibujar(m: MapaChile, v: Control) -> void:
	## Mapa vivo (dirección visual v4): regiones con tendencia laten en verde o coral, el bastión tiene un pulso
	## dorado, las obras se mecen y las propuestas laten. Todo sigue al golpe de cámara.
	v.draw_set_transform_matrix(m._cam())
	var pulso := 0.5 + 0.5 * sin(m._t * 3.2)
	var clave := Vector4(m.size.x, m.size.y, m.x_centro_rel, m.estirar_x if m.colores.is_empty() else -m.estirar_x)
	if clave != m._segs_clave or not is_same(m._segs_de, m._tendencia):  # los segmentos solo cambian con el tamaño o la tendencia, no cada cuadro
		m._segs_clave = clave
		m._segs_de = m._tendencia
		m._segs_pendientes = {}
		for sg in [1, -1]:
			var acum := PackedVector2Array()
			for id in m._tendencia.keys() if m.colores.is_empty() else []:  # el latido es de la aprobación: con otra capa confunde
				if int(m._tendencia[id]) == sg:
					for pts in m._contornos(id):
						if pts.size() >= 9:
							acum.append_array(m._segmentos(pts))
			if not acum.is_empty():
				m._segs_pendientes[sg] = acum
				v.draw_multiline(acum, _color_tendencia(sg, pulso), 2.0 + 1.5 * pulso, false)
			if m._trazos.has(sg):
				(m._trazos[sg] as TrazoTendencia).visible = false
		if not m._segs_pendientes.is_empty():
			v.queue_redraw.call_deferred()  # al armarse un panel el tamaño cambia varias veces: la malla espera a que se repita
	else:
		for sg: int in m._segs_pendientes:
			if not m._trazos.has(sg):
				m._trazos[sg] = TrazoTendencia.crear(v)
			(m._trazos[sg] as TrazoTendencia).poner(m._segs_pendientes[sg])
		m._segs_pendientes = {}
		for signo: int in m._trazos:  # regiones que suben y que bajan: una malla por color, el latido solo cambia grosor y opacidad
			(m._trazos[signo] as TrazoTendencia).latir(m._cam(), _color_tendencia(signo, pulso), 2.0 + 1.5 * pulso)
	if m.bastion != "" and m._banda_y.has(m.bastion):
		var cb := m.centro(m.bastion) + Vector2(0.0, 12.0)
		var k := fmod(m._t, 2.2) / 2.2
		v.draw_arc(cb, 5.0 + 16.0 * k, 0.0, TAU, 32, Color(Tema.ORO, 0.8 * (1.0 - k)), 2.0, true)
		v.draw_circle(cb, 3.5 + 0.8 * pulso, Tema.ORO)
		v.draw_arc(cb, 3.5 + 0.8 * pulso, 0.0, TAU, 20, Tema.OCEANO, 1.2, true)
	v.draw_set_transform_matrix(Transform2D.IDENTITY)  # obras a tamaño fijo (nítidas a cualquier zoom), con el ícono de su tipo (§FB #128)
	for id in m.obras.keys():
		var n := int(m.obras[id])
		if n > 0 and m._banda_y.has(id):
			var c := m._cam() * m.centro(id) + Vector2(10.0, -2.0 * sin(m._t * 2.4 + float(id.length())))
			v.draw_circle(c, 15.5, Tema.OCEANO)  # ronda 12: anillo de avance de la obra más avanzada de la región (de arriba, en el sentido del reloj)
			var f := clampf(float(m.obra_avance.get(id, 0.0)), 0.0, 1.0)
			v.draw_arc(c, 13.4, 0.0, TAU, 32, Color(Tema.CREMA, 0.3), 3.4, true)
			if f > 0.0:
				v.draw_arc(c, 13.4, -PI / 2.0, -PI / 2.0 + TAU * f, maxi(4, roundi(32.0 * f)), Tema.bien(), 3.6, true)
			if m.obra_hito.has(id):  # una obra de la región cambió de etapa esta semana: onda dorada
				var k := fmod(m._t, 1.8) / 1.8
				v.draw_arc(c, 16.0 + 12.0 * k, 0.0, TAU, 32, Color(Tema.ORO, 0.85 * (1.0 - k)), 2.0, true)
			v.draw_circle(c, 11.0, Tema.ORO)
			Icono.dibujar_en(v, String(m.obra_tipo.get(id, "building")), Tema.TINTA, Rect2(c - Vector2(8.0, 8.0), Vector2(16.0, 16.0)))
			if n > 1:  # más de una obra en la región: la cifra en una pastilla
				v.draw_circle(c + Vector2(12.0, -11.0), 7.5, Tema.OCEANO)
				v.draw_string(Tema.fuente_titulo(), c + Vector2(5.0, -7.0), str(n), HORIZONTAL_ALIGNMENT_CENTER, 14.0, 10, Tema.CREMA)
	v.draw_set_transform_matrix(m._cam())
	for id in m.propuestas.keys():
		if bool(m.propuestas[id]) and m._banda_y.has(id):
			var c2 := m.centro(id) + Vector2(-12.0, -2.0)
			var e := 1.0 + 0.12 * pulso
			v.draw_circle(c2, 11.0 * e, Tema.CREMA)
			v.draw_circle(c2, 9.5 * e, Tema.ROJO)
			v.draw_colored_polygon(PackedVector2Array([c2 + Vector2(-5, 1), c2 + Vector2(0, -5), c2 + Vector2(5, 1)]), Tema.TEXTO)
			v.draw_rect(Rect2(c2 + Vector2(-3.5, 1), Vector2(7, 5)), Tema.TEXTO)
	m._fuegos = FuegosMapa.dibujar(v, m._fuegos, m._t, m.centro)  # obras terminadas (fuegos_mapa.gd)
	v.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _color_tendencia(signo: int, pulso: float) -> Color:
	return Color(Tema.bien() if signo > 0 else Tema.mal(), 0.25 + 0.55 * pulso)
