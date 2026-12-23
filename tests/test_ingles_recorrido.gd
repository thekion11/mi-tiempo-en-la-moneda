extends SceneTree
## §R13: jugando en inglés no debe aparecer español en pantalla. Recorre las pantallas y paneles (RecorridoUI) con el idioma en inglés y
## busca en cada texto visible, tal como se dibuja (con su traducción automática), palabras españolas de una lista. Antes salían
## «to the Chamber of Deputies happens», «Senado (chamber of origin)», «La Doctora de Antofagasta», «Metropolitana de Santiago» y
## «Diario de papel». Los nombres propios (personas, partidos, lugares) no se traducen: las palabras de la lista no los tocan.

## Palabras de interfaz en español que no pueden quedar en inglés (palabra completa).
const ESPANOL := ["Cámara", "Senado", "Diario", "Metropolitana", "Diputadas", "Diputados", "Gobierno", "Aprobación", "Semana", "semanas",
	"Campaña", "Elección", "elección", "Presidente", "Continuar", "Volver", "Pasa", "happens", "Medio", "Televisión", "regional", "Ley", "ley",
	"Doctora", "Tu ", "tu ", "Tus ", "del", "las", "los", "para", "con", "por", "una", "que"]
## Textos de datos que son nombres propios (no se traducen): se ignoran si contienen una palabra de la lista.
const PROPIOS := ["Los Ríos", "Los Lagos", "La Moneda", "Las Condes", "Los Andes", "Arrau", "Ley N°", "Lo Prado", "Los Ángeles", "Las Heras"]

var _fallos := 0
var _vistos := 0
var _re: RegEx


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO INGLÉS: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _texto(n: Control) -> String:
	## El texto tal como se ve: con la traducción automática de la etiqueta (atr) si la tiene.
	var t := ""
	if n is Label:
		t = (n as Label).text
	elif n is Button:
		t = (n as Button).text
	elif n is RichTextLabel:
		return (n as RichTextLabel).get_parsed_text()
	return String(n.atr(t)) if t != "" else ""


func _auditar(raiz: Node, donde: String) -> void:
	for n in raiz.find_children("*", "Control", true, false):
		if not (n is Label or n is Button or n is RichTextLabel) or not (n as Control).is_visible_in_tree():
			continue
		var t := _texto(n)
		if t.strip_edges() == "":
			continue
		_vistos += 1
		var limpio := t
		for p in PROPIOS:
			limpio = limpio.replace(p, "")
		var m := _re.search(limpio)
		if m != null:
			_check(false, "%s: «%s» tiene «%s»" % [donde, t.replace("\n", " ").left(90), m.get_string(1)])


func _correr() -> void:
	_re = RegEx.create_from_string("(?<![\\p{L}])(" + "|".join(ESPANOL).replace(" ", "\\s") + ")(?![\\p{L}])")
	Ajustes.idioma = "en"  # Main carga los ajustes y aplica su idioma al arrancar
	Idioma.aplicar("en")
	await RecorridoUI.recorrer(self, func(raiz: Node, donde: String) -> void: _auditar(raiz, donde))
	Ajustes.idioma = "es"
	Idioma.aplicar("es")
	_check(_vistos > 300, "se revisaron textos (%d)" % _vistos)
	print("INGLÉS EN PANTALLA: %d textos, %s" % [_vistos, "OK" if _fallos == 0 else "%d fallos" % _fallos])
	quit(1 if _fallos > 0 else 0)
