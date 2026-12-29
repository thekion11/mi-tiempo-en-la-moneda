class_name CarreraCabecera
extends RefCounted
## Cabecera del modo «Carrera desde cero»: tu retrato (el mismo pixel art del resto del juego, que envejece contigo), nombre, cargo, edad y
## la línea de tu vida. Solo presentación.


static func rostro(nombre: String, edad: int, escala: int, encuadre: String = "medio", animo: String = "neutral") -> PersonajePixel:
	## La cara sale del nombre, como la del jugador en la ficha y en la televisión (misma semilla).
	var r := PersonajePixel.new()
	r.nombre = nombre
	if edad > 3:
		r.pistas = {"retrato": {"edad": edad}}
	r.escala = escala
	r.encuadre = encuadre
	r.emocion(animo)
	return r


static func animo(v: CarreraVida) -> String:
	var b := float(v.st["bienestar"])
	return "preocupado" if b < 30.0 else ("contento" if b >= 65.0 else "neutral")


static func marco(r: PersonajePixel, destacado: bool) -> PanelContainer:
	## Retrato en su marco: dorado si tienes un cargo.
	var p := PanelContainer.new()
	p.name = "Retrato"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := Tema.caja(Tema.PANEL.lightened(0.1), 14, Tema.ORO if destacado else Tema.PANEL.lightened(0.3), 2)
	sb.set_content_margin_all(4)
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_child(r)
	return p


static func crear(p: PantallaCarrera) -> Array[Control]:
	## [identidad, línea de vida].
	var v := p.vida
	var baja := Tema.pantalla_baja() or Disposicion.activa()
	var cargo := String(v.st["cargo"])
	var fila := HBoxContainer.new()
	fila.name = "Identidad"
	fila.add_theme_constant_override("separation", 12)
	var nombre := String(v.inicio["nombre"])
	fila.add_child(marco(rostro("jugador|" + nombre, v.edad(), 2 if baja else 3, "medio", animo(v)), cargo != ""))
	var col := FilasUI.col(1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(Tema.etiqueta(nombre if nombre != "" else Idioma.t("Tu carrera"), 20 if baja else 22, Tema.TEXTO, true))
	var oficio := HBoxContainer.new()
	oficio.add_theme_constant_override("separation", 6)
	oficio.add_child(CarreraIcono.crear(String(CarreraIcono.DE.get(cargo, "personas")) if cargo != "" else ("estudios" if v.estudiando() else "trabajo"), Tema.ORO if cargo != "" else Tema.CREMA, 16.0))
	var et := Tema.etiqueta(ocupacion(v), 13, Tema.ORO if cargo != "" else Tema.CREMA, false, 600)
	et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oficio.add_child(et)
	col.add_child(oficio)
	var sem := Tema.etiqueta(CarreraTextos.semestre(v), 12, Tema.TEXTO_SUAVE)
	sem.name = "Semestre"
	col.add_child(sem)
	fila.add_child(col)
	var linea := CarreraLinea.new()
	linea.name = "LineaVida"
	linea.poner(v)
	return [fila, linea]


static func ocupacion(v: CarreraVida) -> String:
	## Qué eres hoy, en una línea: tu cargo, tu carrera o tu trabajo.
	var c := String(v.st["cargo"])
	if v.terminada():
		return Idioma.t("Candidatura presidencial") if String(v.st["fin"]) == "presidencia" else Idioma.t("En retiro")
	if c != "":
		var m: Dictionary = v.st["mandato"]
		if c in ["ministro", "subsecretario"] and String(m.get("cartera", "")) != "":
			var t := CarreraHistoria3.cargo_gobierno(v, c, String(m["cartera"]))
			return t.substr(0, 1).to_upper() + t.substr(1)
		return CarreraTextos.nombre_cargo(v, c)
	if CarreraPolitica.en_campana(v):
		return CarreraTextos.tr_f("En campaña por la %s", [CarreraTextos.nombre_cargo(v, String(v.st["candidatura"]["cargo"])).to_lower()])
	if v.estudiando():
		return CarreraTextos.tr_f("Estudias %s", [CarreraTextos.nombre_carrera(v, String(v.st["estudio"]["carrera"]))])
	var w := String(v.st["trabajo"])
	return Idioma.t(String(v.trabajo(w)["nombre"])) if w != "" else Idioma.t("Sin trabajo")
