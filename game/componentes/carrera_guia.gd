class_name CarreraGuia
extends RefCounted
## La guía de la Carrera (registro de contenido perdido, entrada 29): una vecina que fue concejala te acompaña con un paso a la vez, en
## una tarjeta que se queda ahí hasta que lo haces, con el botón que lleva a hacerlo. El paso sale de tu vida (CarreraVida), no de una
## lista guardada: si ya lo hiciste, no aparece. Las situaciones que se viven por primera vez (campaña, primer cargo, oferta del gobierno,
## ministerio) se explican cuando llegan. «Ocultar la guía» la cierra (preferencia local, PrimeraVez); «Repetir tutorial» la devuelve.

const CLAVE := "carrera_guia"
const QUIEN := "Nora Valdivia"
const EDAD := 67
## Pasos en orden: [id, título, texto, hoja que abre («foco»: baja a la tarjeta de focos), rótulo del botón].
const PASOS := [
	["empezar", "Elige qué estudiar o en qué trabajar", "Estudiar abre mejores empleos y algunos cargos. En Empleo ganas plata desde ya. Puedes hacer las dos cosas, pero trabajar baja tus notas.", "estudios", "Ver estudios"],
	["semestre", "Pon tu tiempo en algo y pasa el semestre", "Elige uno en «Tu foco este semestre» y toca «Siguiente semestre». Si estudias, usa seguido «Estudiar a fondo»: si repruebas mucho, pierdes la carrera.", "foco", "Ver los focos"],
	["partido", "Busca un partido", "Sin partido juntas firmas con tu red. Con uno te nominan por tu apoyo adentro: son unos tres semestres de militancia.", "partido", "Ver partidos"],
	["candidatura", "Prepara tu primera candidatura", "Concejal es lo que menos pide para inscribirse. En Candidaturas ves qué te falta y a qué edad se abre la próxima inscripción.", "candidaturas", "Ver candidaturas"],
]
## Lo que se vive por primera vez: [id, título, texto].
const MOMENTOS := {
	"campana": ["Tu primera campaña", "Cada semana eliges una sola cosa que hacer. Mira la línea de votos: te dice cuánto te falta para ganar."],
	"lista": ["Tu primera campaña", "Cada semana eliges una sola cosa que hacer. Aquí se gana en lista: entras si tu puesto en ella cabe en los escaños que saca."],
	"oferta": ["Te llamaron del gobierno", "Es un cargo de confianza: te nombran y te sacan cuando quieren. Suma reputación, pero dejas lo que haces hoy, y salir mal te la resta."],
	"ministerio": ["Ahora gobiernas desde dentro", "Aquí también se avanza por semestres: eliges un foco del cargo y empujas un proyecto. Cuida la confianza: si cae mucho, te sacan."],
	"cargo": ["Ya tienes tu primer cargo", "Tus focos cambiaron: ahora son los del cargo. Lo que hagas en estos años pesa cuando busques el siguiente."],
	"moneda": ["La Moneda ya es posible", "Desde los 35 años puedes postular a la Presidencia. Llega con reputación, red y un partido que te apoye."],
	"notas": ["Tu carrera está en riesgo", "Si repruebas otro semestre, la pierdes. Elige «Estudiar a fondo» hasta que suban tus notas."],
}
## Un paso cumplido no vuelve, aunque después pierdas la carrera, el trabajo o la elección: se mira «Tu historia» (CarreraVida.cronica).
const HITOS := {"empezar": ["matricula", "trabajo"], "partido": ["afiliacion", "fundando"], "candidatura": ["candidatura"]}
const SIN_PARTIDO := 4  # semestres que insiste con el partido: quien quiere seguir como independiente pasa al paso siguiente

static var _visto_en: Dictionary = {}  # "semilla|título" → semestre en que salió: desde el siguiente va corta (solo esta sesión)


static func visible(v: CarreraVida) -> bool:
	return not PrimeraVez.visto(CLAVE) and not v.terminada() and not v.inicio.has(CarreraMoneda.CLAVE) and not CarreraLiceo.en_liceo(v)


static func momento(v: CarreraVida) -> String:
	## La situación de hoy que se vive por primera vez ("" si ninguna).
	if String(v.st["pendiente"]) != "" or String(v.st["votacion"]) != "":
		return ""  # hay algo que decidir: eso va primero y se explica solo
	var cargos: Array = v.st["cargos"]
	if CarreraPolitica.en_campana(v):
		if not cargos.is_empty() or not (v.st["resultado"] as Dictionary).is_empty():
			return ""
		return "lista" if CarreraPolitica.modo(v, String(v.st["candidatura"]["cargo"])) == "lista" else "campana"
	var de_gobierno := cargos.filter(func(c: Dictionary) -> bool: return CarreraGobierno.CARGOS.has(String(c["cargo"])))
	if not (v.st["oferta"] as Dictionary).is_empty():
		return "oferta" if de_gobierno.is_empty() and not _paso_por(v, ["rechaza_nombramiento"]) else ""
	var cargo := String(v.st["cargo"])
	# La jefatura de servicio se gana al cerrar el semestre anterior (CarreraAdp); los demás cargos, en este.
	if cargo != "" and int(v.st["t"]) - int(cargos.back()["t"]) <= (1 if cargo == "jefe_servicio" else 0):
		if de_gobierno.size() == 1 and CarreraGobierno.CARGOS.has(cargo):
			return "ministerio"
		if cargos.size() == 1:
			return "cargo"
	if v.estudiando() and int(v.st["estudio"]["reprobados"]) == int(v.cat["notas"]["reprobados_max"]):
		return "notas"
	return "moneda" if v.edad() == int(v.cat["cargos"][String(v.cat["orden_cargos"].back())]["edad_min"]) else ""


static func _paso_por(v: CarreraVida, hitos: Array) -> bool:
	return (v.st["historia"] as Array).any(func(h: Dictionary) -> bool: return hitos.has(String(h["k"])))


static func hechos(v: CarreraVida) -> Array[bool]:
	## Qué pasos ya hiciste, en el orden de PASOS.
	var candidato := not (v.st["cargos"] as Array).is_empty() or _paso_por(v, HITOS["candidatura"])
	return [candidato or _paso_por(v, HITOS["empezar"]), int(v.st["t"]) > 0,
		candidato or String(v.st["partido"]) != "" or _paso_por(v, HITOS["partido"]) or int(v.st["t"]) > SIN_PARTIDO, candidato]


static func tarjeta(p: PantallaCarrera) -> Array:
	## Contenido de la tarjeta ([] si hoy no hay nada que decir).
	var v := p.vida
	if not visible(v):
		return []
	var m := momento(v)
	if m != "":
		var ir: Array = {"moneda": ["candidaturas", "Ver candidaturas"], "notas": ["foco", "Ver los focos"]}.get(m, ["", ""])
		return _armar(p, String(MOMENTOS[m][0]), String(MOMENTOS[m][1]), String(ir[0]), String(ir[1]), -1)
	if v.bloqueo() != "":
		return []
	var i := hechos(v).find(false)
	return [] if i < 0 else _armar(p, String(PASOS[i][1]), String(PASOS[i][2]), String(PASOS[i][3]), String(PASOS[i][4]), i)


static func _armar(p: PantallaCarrera, titulo: String, texto: String, hoja: String, rotulo: String, paso: int) -> Array:
	var clave := "%d|%s" % [p.vida.semilla, titulo]
	if not _visto_en.has(clave):
		_visto_en[clave] = int(p.vida.st["t"])
	var corta := paso >= 0 and int(p.vida.st["t"]) > int(_visto_en[clave])  # el mismo paso, otro semestre: ya lo leíste
	var cara: Control = null
	if not corta:
		var r := CarreraCabecera.rostro(QUIEN, EDAD, 2, "busto", "contento")
		r.pistas = {"fem": 1, "retrato": {"edad": EDAD, "canas": true}}
		cara = CarreraCabecera.marco(r, false)
	var arriba := Idioma.t("Paso %d de %d") % [paso + 1, PASOS.size()] if corta else Idioma.t("%s, exconcejala y vecina") % QUIEN
	var hijos: Array = [CarreraTarjetas.titular("red", arriba, Idioma.t(titulo), Tema.ORO, cara)]
	if not corta:
		hijos.append(Tema.etiqueta(Idioma.t(texto), 13, Tema.TEXTO))
	if paso >= 0 and not corta:
		var f := HBoxContainer.new()
		f.add_theme_constant_override("separation", 10)
		f.add_child(FilasUI.puntos(paso, PASOS.size()))
		f.add_child(Tema.etiqueta_corta(Idioma.t("Paso %d de %d") % [paso + 1, PASOS.size()], 11, Tema.TEXTO_SUAVE))
		hijos.append(f)
	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", 8)
	if hoja != "":
		var b := Tema.boton(rotulo, Tema.ORO, Tema.TINTA, 13, 44)
		b.name = "GuiaIr"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_ir_a_foco.bind(p) if hoja == "foco" else p.abrir_hoja.bind(hoja))
		botones.add_child(b)
	var q := Tema.boton_secundario("Ocultar la guía", Tema.TEXTO_SUAVE)
	q.name = "GuiaOcultar"
	q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q.pressed.connect(func() -> void:
		PrimeraVez.marcar_panel(CLAVE)
		p.redibujar())
	botones.add_child(q)
	hijos.append(botones)
	return hijos


static func _ir_a_foco(p: PantallaCarrera) -> void:
	## Baja hasta «Tu foco este semestre»: queda arriba, a la vista entera.
	var f := p._cuerpo.find_child("Foco_*", true, false) as Control
	if f != null:
		p._desliza.scroll_vertical = maxi(0, int(f.global_position.y - p._cuerpo.global_position.y) - 60)
