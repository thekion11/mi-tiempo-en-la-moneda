class_name BuscadorCartas
extends RefCounted
## Mejora #32 (dueño, 9-dic-2026): buscador de cartas por texto. Busca en el título y la descripción de todas las cartas
## de la partida (sin importar tildes ni mayúsculas) y dice dónde está cada una: en tu mano, en el mazo, ya jugada o
## bloqueada y por qué. SOLO LECTURA: no llama a ninguna acción del motor. Se abre con la lupa de cartas del mapa.

const MAXIMO := 30  # resultados a la vista (más que eso: pide afinar la búsqueda)
const MINIMO_LETRAS := 2


## Cartas cuyo título o descripción contienen `texto`; primero las de tu mano, luego las del mazo, luego el resto.
static func buscar(motor: MotorTurno, texto: String) -> Array[Dictionary]:
	var t := PantallaCartera._sin_tildes(texto.strip_edges())
	var r: Array[Dictionary] = []
	if t.length() < MINIMO_LETRAS:
		return r
	for c in motor.catalogo_cartas:
		var donde := PantallaCartera._sin_tildes("%s %s" % [String(c.get("titulo", "")), String(c.get("descripcion", ""))])
		if donde.contains(t):
			r.append(c)
	var est := motor.estado
	var peso := func(c: Dictionary) -> int:
		var id := String(c["id"])
		if est.mano.any(func(m: Dictionary) -> bool: return String(m["id"]) == id):
			return 0
		return 1 if est.mazo.has(id) else 2
	r.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: int = peso.call(a)
		var pb: int = peso.call(b)
		return pa < pb if pa != pb else String(a.get("titulo", "")) < String(b.get("titulo", "")))
	return r


## Dónde está la carta en la partida: [texto, color].
static func estado(motor: MotorTurno, c: Dictionary) -> Array:
	var est := motor.estado
	var id := String(c["id"])
	if est.mano.any(func(m: Dictionary) -> bool: return String(m["id"]) == id):
		return [Idioma.t("En tu mano ahora"), Tema.ORO]
	if est.cartas_ejecutadas.has(id):
		return [Idioma.t("Ya jugada en esta partida"), Tema.bien()]
	var mot := BloqueoCarta.motivo(motor, c)
	if mot != "":
		return [Idioma.t("Bloqueada · ") + mot, FilasUI.ROJO_TEXTO]
	return [Idioma.t("En tu mazo: puede salir en la mano") if est.mazo.has(id) else Idioma.t("Aún no entra a tu mazo"), Tema.TEXTO]


static func crear(motor: MotorTurno) -> Control:
	var raiz := FilasUI.capa_opaca()
	raiz.name = "BuscadorCartas"
	var cerrar := func() -> void: raiz.queue_free()
	raiz.set_meta("atras", cerrar)  # Atrás de Android y Esc cierran
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		m.add_theme_constant_override("margin_" + lado, roundi(Disposicion.lado(16.0, 960.0)))
	m.add_theme_constant_override("margin_top", roundi(Tema.margen_superior(24.0)))
	m.add_theme_constant_override("margin_bottom", 120)  # pie: botón Volver
	raiz.add_child(m)
	var v := FilasUI.col(8)
	m.add_child(v)
	v.add_child(Tema.etiqueta("BUSCAR CARTAS", 10, Tema.ORO, true))
	v.add_child(Tema.etiqueta("Escribe parte del nombre o del tema. Mantén presionada una carta para ver su ficha. Mirar no gasta movimientos.", 11, Tema.TEXTO_SUAVE))
	var campo := Tema.campo(Idioma.t("Buscar (ej. metro, salud, pensiones)"), 40)
	campo.name = "CampoBuscar"
	v.add_child(campo)
	var lista := FilasUI.col(6)
	lista.name = "Resultados"
	var sc := FilasUI.scroll(lista)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	var pintar := func(t: String) -> void:
		for h in lista.get_children():
			h.queue_free()
		var res := buscar(motor, t)
		if t.strip_edges().length() < MINIMO_LETRAS:
			lista.add_child(Tema.etiqueta(Idioma.t("Escribe al menos %d letras.") % MINIMO_LETRAS, 12, Tema.TEXTO_SUAVE))
			return
		if res.is_empty():
			lista.add_child(Tema.etiqueta(Idioma.t("Ninguna carta coincide con «%s».") % t.strip_edges(), 12, Tema.TEXTO_SUAVE))
			return
		for i in range(mini(res.size(), MAXIMO)):
			var c: Dictionary = res[i]
			var col := FilasUI.col(1)
			col.add_child(Tema.etiqueta(String(c.get("titulo", "")), 13, Tema.TEXTO, true))
			col.add_child(Tema.etiqueta(Idioma.t("%s · cuesta %s") % [BloqueoCarta.nombre_cat(String(c.get("categoria", ""))), AvisoTextos.movs(motor.costo_carta(c, ""))], 11, Tema.TEXTO_SUAVE))
			var e := estado(motor, c)
			col.add_child(Tema.etiqueta(String(e[0]), 11, e[1], false, 600))
			var tj := FilasUI.tarjeta(col)
			PulsacionLarga.enganchar(tj, c, motor)  # #24: mantener el dedo muestra la ficha completa
			lista.add_child(tj)
		if res.size() > MAXIMO:
			lista.add_child(FilasUI.nota(Idioma.t("Hay %d cartas más: escribe algo más preciso.") % (res.size() - MAXIMO)))
	campo.text_changed.connect(pintar)
	pintar.call("")
	var volver := FilasUI.boton_pie(Idioma.t("Volver"), 960.0)
	volver.pressed.connect(cerrar)
	raiz.add_child(volver)
	return raiz
