class_name CabeceraPersonaje
extends RefCounted
## Cabecera de un evento que viene de un personaje del elenco ampliado (sim/agendas_elenco.gd; dueño, 14-dic-2026: «que tengan
## cara y textos»): su busto de pixel art a la izquierda y una burbuja crema con nombre, cargo y lo que dice. También arma la
## línea de su reacción para AvisoPersonaje tras tu decisión. El aspecto sale del nombre (PersonajePixel), el accesorio del grupo
## y el peinado de las pistas de `retrato`; el retrato completo queda en la meta «retrato» del busto (y en su propiedad
## `retrato` si el busto la tiene) para el sistema de caras. Solo presentación.

const ESCALA := 3  # px por pixel del busto: 60 × 72 px
## Accesorio de PersonajePixel según el grupo del personaje.
const ROL_DE_GRUPO := {"oposicion": "oposicion", "prensa": "vocera", "empresarios": "ministro", "sindicatos": "oposicion",
	"alcaldes": "congreso", "asesores": "asistente", "partido": "jefe_gabinete", "estudiantes": "redes",
	"iglesia_sociedad_civil": "mundo", "academia": "hacienda", "exterior": "presidente"}
## Peinado de PersonajePixel (índice de PEINADOS) según retrato.pelo.
const PEINADO := {"corto": 0, "largo": 1, "ondulado": 1, "tomado": 2, "rizado": 3, "calvo": 4, "rapado": 0}


## Rol de PersonajePixel (accesorio) de un grupo del elenco ampliado.
static func rol_de(grupo: String) -> String:
	return String(ROL_DE_GRUPO.get(grupo, "ministro"))


## Busto del personaje `pj` ({nombre, grupo, retrato}) con su emoción.
static func busto(pj: Dictionary, emocion: String = "neutral") -> PersonajePixel:
	var b := PersonajePixel.new()
	b.name = "Busto"
	b.escala = ESCALA
	b.nombre = String(pj.get("nombre", pj.get("quien", "")))
	b.rol = rol_de(String(pj.get("grupo", "")))
	var r: Dictionary = pj.get("retrato", {})
	if PEINADO.has(String(r.get("pelo", ""))):
		b.peinado = int(PEINADO[String(r["pelo"])])
	b.set_meta("retrato", r)
	if "retrato" in b:
		b.set("retrato", r)
	b.emocion(emocion)
	return b


## Fila con el busto y la burbuja: nombre, cargo y `linea` (si viene vacía, solo nombre y cargo).
static func crear(pj: Dictionary, linea: String, emocion: String = "preocupado") -> Control:
	var fila := HBoxContainer.new()
	fila.name = "CabeceraPersonaje"
	fila.add_theme_constant_override("separation", 8)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var soporte := Control.new()
	soporte.custom_minimum_size = Vector2(PersonajePixel.COLUMNAS * ESCALA, PersonajePixel.FILAS * ESCALA)
	soporte.size_flags_vertical = Control.SIZE_SHRINK_END
	soporte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	soporte.add_child(busto(pj, emocion))
	fila.add_child(soporte)
	var burbuja := PanelContainer.new()
	burbuja.name = "Burbuja"
	burbuja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	burbuja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := Tema.caja(Tema.CREMA, 14, Tema.OCEANO.lerp(Color.BLACK, 0.45), 2)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 8
	burbuja.add_theme_stylebox_override("panel", sb)
	fila.add_child(burbuja)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	burbuja.add_child(v)
	var nombre := Tema.etiqueta(String(pj.get("nombre", "")), 12, Tema.ROJO.lerp(Color.BLACK, 0.25), true)
	nombre.name = "Nombre"
	v.add_child(nombre)
	var cargo := Tema.etiqueta(String(pj.get("rol", "")), 11, Tema.GRIS_CLARO)
	cargo.name = "Cargo"
	v.add_child(cargo)
	if linea != "":
		var t := Tema.etiqueta("«%s»" % Idioma.t(linea), 13, Tema.TINTA, false, 600)
		t.name = "Linea"
		v.add_child(t)
	return fila


## Línea para AvisoPersonaje con la reacción del personaje (MotorTurno.mod.agendas.reaccion); {} si no hay. «voz» es su id.
static func linea_aviso(re: Dictionary) -> Dictionary:
	if re.is_empty() or String(re.get("texto", "")) == "":
		return {}
	return {"quien": re["quien"], "rol": rol_de(String(re.get("grupo", ""))), "cargo": re.get("cargo", ""), "texto": Idioma.t(String(re["texto"])),
			"emocion": re.get("emocion", "neutral"), "retrato": re.get("retrato", {}), "grupo": re.get("grupo", ""),
			"voz": String(re.get("personaje", ""))}  # su voz propia (Voces.PERSONAJES) o silencio, nunca la del rol del grupo
