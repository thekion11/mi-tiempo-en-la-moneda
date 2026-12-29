class_name CachePanel
extends RefCounted
## Mejora #236 de docs/MEJORAS_PRUEBA_03DIC.md: PantallaDia._abrir_panel liberaba y rehacía el panel entero en cada apertura,
## aunque nada hubiera cambiado (volver a tocar la misma pestaña, ir al mapa y volver). Ahora el panel armado lleva una
## huella barata de todo lo que lo define y, si al reabrirlo la huella es la misma, se reutiliza tal cual.
##
## La huella junta: qué panel y con qué opciones se abrió (vista de Nación, región elegida, carta tocada en Congreso, pestaña de
## Gestión y lo demás que la interfaz fija por fuera, ver _de_interfaz),
## el formato de la pantalla y los ajustes que cambian el dibujo (letra, colores, entrada gradual), y el estado del motor que
## cualquier acción mueve: entradas del guardado, registro de acciones, semana, día, etapa, movimientos, mano e indicadores.
## Toda acción del jugador queda en `entradas` (guardado por eventos), así que tras cualquier acción el panel se rehace igual que antes.
##
## FPS (29-dic-2026, docs/DECISIONES.md §FPS-paneles): se guardan hasta tres paneles armados a la vez, Congreso, Gabinete y Nación,
## ocultos en la zona de paneles mientras se mira otro (antes solo uno: pasar de Congreso a Gabinete botaba Congreso y volver
## costaba armarlo entero, ~300 ms). Lo oculto no se dibuja y lo que tiene _process se detiene solo (ProcesoVisible, #228); no se
## pausa el nodo, porque un tween de entrada pausado a la mitad quedaría sin terminar (tests/test_animaciones_completas.gd). Un
## panel guardado cuya huella ya no calza no se volverá a usar: se libera al pasar a otro, para no ocupar memoria de balde
## (Congreso ~19 MB, Gabinete ~7 y Nación ~5; los tres, ~31). El Comité no se guarda así (su vista 3D es pesada); se libera como siempre,
## igual que cualquier hoja abierta encima de un panel.

const META := "huella_panel"
const GUARDAR_OCULTO := ["congreso", "gabinete", "nacion"]


static func huella(d: PantallaDia, cual: String) -> int:
	var e := d.motor.estado
	var sel := String(e.mano[d._sel].get("id", "")) if cual == "congreso" and d._mano_tocada and d._sel < e.mano.size() else ""  # solo Congreso la usa
	return [cual, int(d.get_meta("vista_nacion", 0)), d._region, sel, _de_interfaz(cual), Disposicion.activa(), d.get_viewport_rect().size,
			Ajustes.escala_texto(), Ajustes.dislexia, Ajustes.daltonico, Ajustes.mostrar_todo, Ajustes.modo_simple,
			e.entradas.size(), e.registro_acciones.size(), e.turno_actual, e.dia_actual, e.etapa, e.ciclo, e.pa_actual, e.mano.size(),
			e.indicadores.hash(), e.semilla].hash()


static func _de_interfaz(cual: String) -> Array:
	## Lo que la interfaz fija fuera del panel y el panel lee al armarse: quien lo fija y luego abre el panel (el Despacho, el atajo
	## de promesas) o un botón que abre o cierra una sección y lo rehace (bancadas, currículums) espera verlo, no el guardado de antes.
	match cual:
		"congreso":
			return [SeccionBancadas.abierto, PanelCargos._abierto]
		"gabinete":
			return [PanelGestion.pestana, PanelCanjePromesa.destacada]
		"nacion":
			return [PanelPrensa.pestana_inicial]  # se usa una vez: al armarse vuelve a 0 y la huella se toma después
	return []


static func remarcar(n: Node) -> void:
	## Un panel guardado que se rehizo por dentro (PanelGestion al cambiar de pestaña): su huella vuelve a ser la de lo que muestra.
	var p := n
	while p != null and not p.has_meta(META):
		p = p.get_parent()
	var d: Node = p
	while d != null and not d is PantallaDia:
		d = d.get_parent()
	if d != null and is_same((d as PantallaDia)._zona_panel, p.get_parent()):
		marcar(d, String(p.get_meta("panel", "")), p)


static func _vivos(d: PantallaDia) -> Array:
	return d._zona_panel.get_children().filter(func(h: Node) -> bool: return not h.is_queued_for_deletion())


static func guardados(d: PantallaDia) -> Array:
	## Los paneles armados que siguen en la zona (el visible y los ocultos).
	return _vivos(d).filter(func(h: Node) -> bool: return h.has_meta(META))


static func vigente(d: PantallaDia) -> Control:
	## El panel que se ve (o null).
	for h: Node in _vivos(d):
		if h.has_meta(META) and (h as Control).visible:
			return h
	return null


static func ordenar(d: PantallaDia, cual: String) -> Control:
	## Deja la zona lista para abrir `cual`: devuelve el panel guardado que sirve tal cual (a la vista) o null si hay que armarlo.
	## Los demás de Congreso, Gabinete y Nación cuya huella sigue vigente quedan ocultos; todo lo demás se libera (el Comité,
	## Internos y otras pestañas de Gestión que no son la guardada, las hojas abiertas encima, los guardados ya viejos).
	var sirve: Control = null
	for h: Node in _vivos(d):
		var nombre := String(h.get_meta("panel", ""))
		var vigente_aun := h.has_meta(META) and int(h.get_meta(META)) == huella(d, nombre)
		if nombre == cual and vigente_aun and sirve == null:
			sirve = h
			(h as Control).visible = true
		elif GUARDAR_OCULTO.has(nombre) and vigente_aun and nombre != cual:
			(h as Control).visible = false
		else:
			h.queue_free()
	return sirve


static func marcar(d: PantallaDia, cual: String, panel: Control) -> void:
	## El panel recién armado: su nombre y su huella.
	panel.set_meta("panel", cual)
	panel.set_meta(META, huella(d, cual))
