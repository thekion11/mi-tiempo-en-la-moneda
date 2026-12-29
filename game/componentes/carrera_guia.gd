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
	["empezar", "Elige qué estudiar o en qué trabajar", "Estudiar abre mejores empleos y algunos cargos. Trabajar te deja ahorros desde ya. Puedes hacer las dos cosas, pero cansa.", "estudios", "Ver estudios"],
	["semestre", "Pon tu tiempo en algo y pasa el semestre", "Más abajo está «Tu foco este semestre». Cada foco sube algo y descuida otra cosa. Si tu bienestar cae mucho, descansa.", "foco", "Ver los focos"],
	["partido", "Busca un partido", "Sin partido también se puede, pero con uno es más fácil que te nominen. Afíliate y dedica un semestre a militar: así sube tu apoyo.", "partido", "Ver partidos"],
	["candidatura", "Prepara tu primera candidatura", "Concejal es la puerta más fácil. En Candidaturas ves qué te falta y a qué edad se abre la próxima inscripción.", "candidaturas", "Ver candidaturas"],
]
## Lo que se vive por primera vez: [id, título, texto].
const MOMENTOS := {
	"campana": ["Tu primera campaña", "Cada semana eliges una sola cosa que hacer. Mira la línea de votos: te dice cuánto te falta para ganar."],
	"oferta": ["Te llamaron del gobierno", "Es un cargo de confianza: te nombran y te sacan cuando quieren. Suma mucha reputación, y el sueldo ayuda, pero dejas tu trabajo."],
	"ministerio": ["Ahora gobiernas desde dentro", "Aquí también se avanza por semestres: eliges un foco del cargo y empujas un proyecto. Si pierdes la confianza o te interpelan mal, te vas."],
	"cargo": ["Ya tienes tu primer cargo", "Tus focos cambiaron: ahora son los del cargo. Lo que hagas en estos años pesa cuando busques el siguiente."],
	"moneda": ["La Moneda ya es posible", "Desde los 35 años puedes postular a la Presidencia. Llega con reputación, red y un partido que te apoye."],
}


static func visible(v: CarreraVida) -> bool:
	return not PrimeraVez.visto(CLAVE) and not v.terminada() and not v.inicio.has(CarreraMoneda.CLAVE) and not CarreraLiceo.en_liceo(v)


static func momento(v: CarreraVida) -> String:
	## La situación de hoy que se vive por primera vez ("" si ninguna).
	if String(v.st["pendiente"]) != "" or String(v.st["votacion"]) != "":
		return ""  # hay algo que decidir: eso va primero y se explica solo
	var cargos: Array = v.st["cargos"]
	if CarreraPolitica.en_campana(v):
		return "campana" if cargos.is_empty() and (v.st["resultado"] as Dictionary).is_empty() else ""
	var de_gobierno := cargos.filter(func(c: Dictionary) -> bool: return CarreraTarjetasVida.GOBIERNO.has(String(c["cargo"])))
	if not (v.st["oferta"] as Dictionary).is_empty():
		return "oferta" if de_gobierno.is_empty() else ""
	if String(v.st["cargo"]) != "" and int(cargos.back()["t"]) == int(v.st["t"]):
		if de_gobierno.size() == 1 and CarreraTarjetasVida.GOBIERNO.has(String(v.st["cargo"])):
			return "ministerio"
		if cargos.size() == 1:
			return "cargo"
	return ""


static func hechos(v: CarreraVida) -> Array[bool]:
	## Qué pasos ya hiciste, en el orden de PASOS.
	var con_cargo := not (v.st["cargos"] as Array).is_empty()
	return [v.estudiando() or not (v.st["titulos"] as Array).is_empty() or String(v.st["trabajo"]) != "" or con_cargo,
		int(v.st["t"]) > 0,
		String(v.st["partido"]) != "" or con_cargo,
		con_cargo or not (v.st["candidatura"] as Dictionary).is_empty() or not (v.st["resultado"] as Dictionary).is_empty()]


static func tarjeta(p: PantallaCarrera) -> Array:
	## Contenido de la tarjeta ([] si hoy no hay nada que decir).
	var v := p.vida
	if not visible(v):
		return []
	var m := momento(v)
	if m != "":
		return _armar(p, String(MOMENTOS[m][0]), String(MOMENTOS[m][1]), "", "", -1)
	if v.bloqueo() != "":
		return []
	var h := hechos(v)
	for i in range(PASOS.size()):
		if not h[i]:
			var s: Array = PASOS[i]
			return _armar(p, String(s[1]), String(s[2]), String(s[3]), String(s[4]), i)
	var c := String(v.cat["orden_cargos"].back())
	if v.edad() == int(v.cat["cargos"][c]["edad_min"]):
		return _armar(p, String(MOMENTOS["moneda"][0]), String(MOMENTOS["moneda"][1]), "candidaturas", "Ver candidaturas", -1)
	return []


static func _armar(p: PantallaCarrera, titulo: String, texto: String, hoja: String, rotulo: String, paso: int) -> Array:
	var r := CarreraCabecera.rostro(QUIEN, EDAD, 2, "busto", "contento")
	r.pistas = {"fem": 1, "retrato": {"edad": EDAD, "canas": true}}
	var cara := CarreraCabecera.marco(r, false)
	var quien := Idioma.t("%s, exconcejala y vecina") % QUIEN
	var hijos: Array = [CarreraTarjetas.titular("red", quien, Idioma.t(titulo), Tema.ORO, cara), Tema.etiqueta(Idioma.t(texto), 13, Tema.TEXTO)]
	if paso >= 0:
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
