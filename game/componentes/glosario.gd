class_name Glosario
extends RefCounted
## Glosario corto (§FB, docs/MEJORAS_PRUEBA_03DIC.md #80 y #256; decisión del dueño: «pantalla nueva en la pausa»). Se abre desde el menú de
## pausa (Windows), desde Ajustes y desde Gestión › Partido (en el teléfono no hay menú de pausa). Como el tutorial (Tutorial.PASOS), los textos
## de ayuda viven aquí; las cifras del juego salen de data/leyes.json y cada término real cita su fuente de data/fuentes.json.
## Solo presentación: no toca el motor.

## [término, definición, id de fuente (vacío = término del juego)]. {pa}, {tope} y {critico} se llenan con data/leyes.json.
const TERMINOS := [
	["Movimientos (antes PA)", "Las acciones de tu semana (antes «puntos de acción», PA). Cada carta cuesta de 1 a 3 movimientos; recibes {pa} por semana y los que no usas se guardan, hasta {tope}.", ""],
	["Capital político", "Tu margen para negociar y empujar proyectos. Lo gastan las reformas y las decisiones difíciles, se recupera de a poco cada semana y, junto con la cohesión, suma apoyo a tus proyectos en el Congreso.", ""],
	["Cohesión", "Qué tan unida está tu coalición. Baja con el desgaste del gobierno y con los aliados molestos; con cohesión baja tus proyectos reúnen menos votos.", ""],
	["TC (Tribunal Constitucional)", "Tribunal de 10 miembros (3 los designa el Presidente, 4 el Congreso y 3 la Corte Suprema) que vela por que las leyes respeten la Constitución. Revisa siempre las leyes orgánicas constitucionales antes de su promulgación (control preventivo) y puede declarar inaplicable una norma en un caso concreto (arts. 92 y 93 de la Constitución).", "cpr_leychile_2026"],
	["Quórum", "Votos que necesita una norma para aprobarse (art. 66 de la Constitución). Simple: la mayoría de los diputados y senadores presentes. Absoluto: la mayoría de los en ejercicio, estén o no en la sala. Calificado: mayoría absoluta de los en ejercicio, para las materias que la Constitución señala. LOC (orgánica constitucional): también mayoría absoluta de los en ejercicio, y además pasa por el control preventivo del TC. Una reforma constitucional necesita 4/7 de los en ejercicio en cada Cámara (art. 127).", "cpr_leychile_2026"],
	["FEES", "Fondo de Estabilización Económica y Social: fondo soberano creado en 2007 bajo la Ley 20.128 donde el Fisco guarda sus excedentes, para cubrir déficits y pagar deuda en los años malos sin recortar el gasto de golpe. En el juego, lo que la caja fiscal recibe sobre 100 va al FEES y este la repone si cae.", "hacienda_fees"],
	["SECTRA", "Programa de Vialidad y Transporte Urbano del Ministerio de Transportes y Telecomunicaciones: estudia el transporte de las ciudades y propone planes maestros y proyectos con su evaluación social. Su panel en el juego muestra proyectos reales.", "sectra_planes"],
	["Ley de Presupuestos", "Ley anual que fija los ingresos y gastos del sector público. El Presidente la presenta al menos 3 meses antes de que rija; si el Congreso no la despacha en 60 días, rige el proyecto del Ejecutivo. El Congreso solo puede reducir gastos, salvo los fijados por ley permanente (art. 67 de la Constitución).", "cpr_leychile_2026"],
	["Veto", "Observaciones del Presidente a un proyecto ya aprobado por el Congreso, dentro de 30 días. Si las Cámaras las rechazan, pueden insistir en su texto con dos tercios de sus miembros presentes y el Presidente debe promulgarlo (art. 73 de la Constitución).", "cpr_leychile_2026"],
	["Urgencia", "Plazo que el Presidente fija a una Cámara para despachar un proyecto (art. 74 de la Constitución y Ley 18.918 del Congreso): simple, 30 días; suma, 15 días; discusión inmediata, 6 días.", "ley_18918_loc_congreso"],
	["Balance estructural", "Regla fiscal chilena: el gasto se fija según los ingresos que el Fisco tendría con la economía en su tendencia y con el cobre a su precio de largo plazo. Cada gobierno publica su meta dentro de 90 días de asumir (Ley 20.128). Bajo {critico} de caja fiscal, en el juego la aprobación cae.", "ley_20128_responsabilidad_fiscal"],
	["Cuenta Pública", "Cada 1 de junio el Presidente da cuenta al país del estado administrativo y político de la Nación ante el Congreso Pleno (art. 24 de la Constitución).", "cpr_leychile_2026"],
]


static func texto(t: Array, leyes: Dictionary) -> String:
	## Definición con las cifras del juego (desde data/leyes.json, nunca fijas).
	var mano: Dictionary = leyes.get("mano", {})
	return Idioma.t(String(t[1])).format({"pa": int(mano.get("pa_por_turno", 5)), "tope": int(mano.get("tope_ahorro", 10)), "critico": int(leyes.get("dinamica", {}).get("fiscal_critico", 30))})


static func nombre_fuente(id: String, lista: Array) -> String:
	## «Fuente: institución» para el término real; «Término del juego» si no tiene fuente.
	if id == "":
		return Idioma.t("Término del juego")
	for f in lista:
		if f is Dictionary and String(f.get("id", "")) == id:
			return Idioma.t("Fuente: %s") % String(f["institucion"])
	return ""


static var _fuentes: Array = []  # data/fuentes.json, leído una vez al abrir el glosario


static func fuentes() -> Array:
	if _fuentes.is_empty():
		var f: Variant = Datos.leer_json("res://data/fuentes.json")
		_fuentes = f if f is Array else []
	return _fuentes


static func leyes_de(padre: Node) -> Dictionary:
	## data/leyes.json ya cargado por Main (escena actual); si no está a mano (pruebas, otra raíz), se lee del archivo.
	var esc: Node = padre.get_tree().current_scene if padre.is_inside_tree() else null
	var d: Variant = esc.get("datos") if esc != null else null
	if d is Dictionary and (d as Dictionary).get("leyes") is Dictionary:
		return d["leyes"]
	var l: Variant = Datos.leer_json("res://data/leyes.json")
	return l if l is Dictionary else {}


static func abrir(padre: Node, leyes: Dictionary = {}) -> Control:
	## Capa opaca con el glosario y «Volver» (Atrás o Esc también la cierran).
	if leyes.is_empty():
		leyes = leyes_de(padre)
	var capa := FilasUI.capa_opaca()
	capa.name = "Glosario"
	Tapa.cubrir(capa)
	var col := FilasUI.col(8)
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = Disposicion.lado(16.0, 760.0)
	col.offset_right = -Disposicion.lado(16.0, 760.0)
	col.offset_top = Tema.margen_superior() + 8.0
	col.offset_bottom = -12.0 - Tema.margen_inferior()
	capa.add_child(col)
	col.add_child(Tema.etiqueta_corta("AYUDA", 10, Tema.TEXTO_SUAVE, false, 700))
	col.add_child(Tema.etiqueta_corta("Glosario", 22, Tema.TEXTO, true))
	var lista := FilasUI.col(8)
	for t: Array in TERMINOS:
		var v := FilasUI.col(2)
		v.add_child(Tema.etiqueta(String(t[0]), 14, Tema.ORO, true))
		v.add_child(Tema.etiqueta(texto(t, leyes), 13, Tema.TEXTO))
		var fu := nombre_fuente(String(t[2]), fuentes())
		if fu != "":
			v.add_child(FilasUI.nota(fu))
		lista.add_child(FilasUI.tarjeta(v))
	col.add_child(FilasUI.scroll(lista))
	var volver := Tema.boton("Volver", Tema.PANEL, Tema.TEXTO, 15, 48)
	volver.name = "BotonVolverGlosario"
	volver.pressed.connect(capa.queue_free)
	col.add_child(volver)
	padre.add_child(capa)
	Movimiento.aparecer(col)
	return capa
