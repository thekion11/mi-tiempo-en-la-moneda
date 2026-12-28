class_name FrasesSim
extends Translation
## Frases que sim/ arma en español con cifras y nombres adentro y guarda en el estado (avisos del plebiscito, hitos del mandato) o
## devuelve al jugar (el Corrector de la caja fiscal). sim/ sigue puro y en español: el estado, el guardado y la huella no cambian con el
## idioma. Aquí cada frase se reconoce por su plantilla (ErroresEscenario.traducir), la plantilla se traduce con game/i18n/en.po y se
## vuelve a llenar: los nombres con su traducción (el título de la carta, el tipo de plebiscito, la obra), las cifras con el formato del
## idioma («52,3» -> «52.3»). También la cola que la mecánica de época agrega a una opción de evento («… (Polarización −1,5)», sim/
## epoca_mecanica.gd): la opción y el rótulo se traducen por separado. Se registra como una Translation más, después de la exacta y antes
## de las plantillas de datos (IdiomaDatos.cargar), que con «Llamar a {x}» leerían mal una opción con cola: toda etiqueta, tr() e
## Idioma.t() la usan sin cambios. Solo presentación.
## Si sim/ cambia una de estas frases, hay que cambiarla aquí y en en.po (tests/test_textos_ingles_pantalla.gd las juega y las revisa).

## Frases con marcas, tal como las escribe sim/ (sim/plebiscito.gd › eventos_semana, sim/motor_legal.gd › _presupuesto,
## sim/motor_mandato.gd › hitos).
const PLANTILLAS: Array[String] = [
	"Gana el Sí: %s",
	"Gana el No: %s",
	"%s: el Sí obtiene %s %%. %s",
	"Plebiscito: el Sí marca %s %% en las encuestas",
	"Faltan %d semanas para votar %s. Puedes hacer una acción de campaña por semana en el Congreso.",
	"La caja fiscal tiene %s puntos y esta acción pide %s.",
	"La caja fiscal tiene %s puntos y esta acción pide %s. Te propongo una versión viable: el %d %% de la carta, lo que la caja alcanza a pagar.",
	"Ganaste la elección con %s %% de apoyo.",
	"Pasaste a segunda vuelta con %s %%.",
	"Perdiste la elección con %s %% de apoyo.",
	"Se inauguró: %s.",
]
## Frases fijas de los mismos lugares: se traducen enteras con en.po (aquí para que tools/i18n_cobertura.py las cuente).
const FIJAS: Array[String] = [
	"Se promulga como reforma constitucional.",
	"La ley vuelve al Congreso con el impulso de las urnas.",
	"La medida se retira y tu capital político lo resiente.",
	"Juega antes cartas sin costo fiscal o que recauden, o espera a que la caja se recupere.",
	"Primera ley aprobada en el Congreso.",
	"Un partido aliado rompió con tu gobierno.",
	"Escándalo ministerial.",
	"Cumpliste una meta interna.",
]
const _SIN_PIEZAS: Array[String] = []

static var _dentro := false  # al traducir las piezas se vuelve a consultar el servidor de traducciones: esta no se llama a sí misma
static var _fijos: Array[String] = []  # el trozo fijo más largo de cada plantilla: filtro rápido antes de probar las expresiones
static var _cola := RegEx.create_from_string("^(.+) \\(([^()]+) ([+−])(\\d+(?:,\\d+)?)\\)$")  # «texto (Rótulo −1,5)»


func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var s := String(src_message)
	if _dentro or s.length() < 8 or s.contains("%s") or s.contains("%d") or s.contains("%%"):
		return &""  # la plantilla misma la traduce en.po
	_dentro = true
	var r := _frase(s)
	_dentro = false
	return StringName(r) if r != "" and r != s else &""


static func _frase(s: String) -> String:
	if _fijos.is_empty():
		for p in PLANTILLAS:
			var mejor := ""
			for trozo in p.replace("%d", "%s").split("%s"):
				if trozo.replace("%%", "%").length() > mejor.length():
					mejor = trozo.replace("%%", "%")
			_fijos.append(mejor)
	for f in _fijos:
		if s.contains(f):
			var r := ErroresEscenario.traducir(s, PLANTILLAS, _SIN_PIEZAS, true)
			if r != s:
				return r
			break
	return _opcion_epoca(s)


static func _opcion_epoca(s: String) -> String:
	## «Firmar el Estatuto de Garantías (Polarización −8)» -> «Sign the Statute of Guarantees (Polarization −8)». Sin traducción de la
	## opción, nada (se ve en español, como antes).
	if not s.ends_with(")"):
		return ""
	var m := _cola.search(s)
	if m == null:
		return ""
	var opcion := Idioma.t(m.get_string(1))
	if opcion == m.get_string(1):
		return ""
	return "%s (%s %s%s)" % [opcion, Idioma.t(m.get_string(2)), m.get_string(3), Idioma.cifras_ingles(m.get_string(4))]
