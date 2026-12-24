extends SceneTree
## R1-pantallas (22-dic-2026, evaluación de interfaz §Inglés): recorre las pantallas en inglés (RecorridoUI, más el menú con la
## bienvenida de la asistente, la pantalla del día con avisos armados en código y la pantalla final) y falla si en un texto
## visible aparecen palabras típicas del español. Atrapa los textos que se arman con «%» antes de traducirse o que nunca pasan
## por tr(). Fuera de alcance (huecos conocidos de datos, docs/DECISIONES.md R1-pantallas): títulos de cartas_reales.json
## dentro de las cartas y las épocas de data/epocas; por eso no se miran los textos dentro de CartaUI ni de la ficha de carta.

## Palabras que en inglés no aparecen (las de una o dos letras como «la», «en» o «el» chocan con nombres propios).
const MARCAS := ["de", "del", "que", "por", "para", "con", "una", "las", "los", "es", "y", "se", "su", "sus", "al", "semana", "semanas",
	"aprobación", "nacional", "región", "punto", "puntos", "suma", "resta", "gobierno", "elección", "votación", "pequeño",
	"grande", "mediano", "impacto", "cuesta", "movimientos", "mov", "también", "más", "según", "sin", "hasta", "desde", "tu", "tus",
	"está", "como", "pero", "voto", "obligatorio", "ganaste", "hola", "soy", "asistente", "meta", "senadores", "diputados", "partido"]
## Nombres propios y textos de relleno del recorrido que no son fugas.
const PERMITIDOS := ["Mis Años en La Moneda", "La Moneda", "Movimiento Cívico Austral", "Una", "Otra", "Debate presidencial final",
	"Viña del Mar", "Torres del Paine", "Los Lagos", "Los Ríos", "Isla de Pascua", "Juan Fernández", "Región de", "Arica y Parinacota",
	"Magallanes y de la Antártica", "Aysén del General Carlos Ibáñez del Campo", "Libertador General Bernardo O'Higgins", "Biobío",
	"Carabineros de Chile"]
## Nombres propios que vienen de data/ y se dejan en español a propósito: alias satíricos de los ministros, medios ficticios,
## partidos y proyectos reales de SECTRA (se llenan al primer paso del recorrido).
static var nombres_datos: Array[String] = []

var _fallos: Array[String] = []
var _vistos := {}
var _palabras := {}


func _init() -> void:
	for p in MARCAS:
		_palabras[p] = true
	_correr.call_deferred()


static func sospechosas(texto: String, palabras: Dictionary) -> Array[String]:
	## Palabras marcadas del español en `texto` (sin los nombres permitidos).
	var t := texto
	for p in nombres_datos:
		t = t.replacen(p, " ")
	for p in PERMITIDOS:
		t = t.replacen(p, " ")
	var r: Array[String] = []
	var limpio := ""
	for i in t.length():
		var c := t[i]
		limpio += c if (c.to_lower() != c.to_upper() or c == "'") else " "
	for w in limpio.split(" ", false):
		if palabras.has(w.to_lower()) and not r.has(w):
			r.append(w)
	return r


func _dentro_de_carta(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is CartaUI or p is FichaAmpliada:
			return true
		p = p.get_parent()
	return false


static func _juntar(o: Variant, claves: Array, out: Array[String]) -> void:
	if o is Dictionary:
		for k in o:
			if claves.has(k) and o[k] is String and String(o[k]).length() > 3:
				out.append(String(o[k]))
			else:
				_juntar(o[k], claves, out)
	elif o is Array:
		for x in o:
			_juntar(x, claves, out)


func _revisar(raiz: Node, paso: String) -> void:
	if nombres_datos.is_empty() and raiz.get("datos") is Dictionary:
		var d: Dictionary = raiz.get("datos")
		for k in ["ministros", "prensa", "coalicion", "sectra", "partidos"]:
			if d.has(k):
				_juntar(d[k], ["alias", "nombre"], nombres_datos)
		_juntar(Datos.leer_json("res://data/prensa.json").get("medios", {}), ["nombre"], nombres_datos)  # medios ficticios
		nombres_datos.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	for n in raiz.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree():
			continue
		var t := ""
		if c is Label:
			t = c.atr((c as Label).text)  # lo que se ve: las etiquetas se traducen solas al dibujarse
		elif c is Button:
			t = c.atr((c as Button).text)
		elif c is RichTextLabel:
			t = (c as RichTextLabel).get_parsed_text()
		if t.strip_edges() == "" or _vistos.has(t) or _dentro_de_carta(c):
			continue
		_vistos[t] = true
		var s := sospechosas(t.replace(ProjectSettings.globalize_path("user://"), " "), _palabras)  # la carpeta de datos («…/tmp.8Y4…/Presidente de Chile/») no es texto
		if s.size() >= 2 or (s.size() == 1 and t.split(" ", false).size() <= 3):  # dos palabras del español, o una en un rótulo corto
			_fallos.append("[%s] %s  ← %s" % [paso, t.replace("\n", " / ").left(160), ", ".join(s)])


func _correr() -> void:
	Ajustes.cargar()
	Ajustes.idioma = "en"
	Ajustes.guardar()  # main.tscn vuelve a leer los ajustes al abrirse
	Idioma.aplicar("en")
	AvisoPersonaje.en_pruebas = true
	# 1. Bienvenida de la asistente (primera apertura)
	for l in PrimeraVez.lineas_bienvenida():
		var s := sospechosas(String(l["texto"]), _palabras)
		if s.size() >= 2:
			_fallos.append("[bienvenida] %s ← %s" % [l["texto"], ", ".join(s)])
	# 2. Pantallas del recorrido
	await RecorridoUI.recorrer(self, func(main: Node, nombre: String) -> void:
		_revisar(main, nombre)
		for capa in root.get_children():
			if capa != main and capa is Control:
				_revisar(capa, nombre))
	# 3. Avisos del día armados en código y textos de la elección
	var avisos: Array[String] = [AvisoTextos.promesa("", 1.8), AvisoTextos.promesa("Valparaíso", 1.8), FichaCarta.linea({"efectos": [{"ind": "aprobacion", "delta": 1.0}]}, {"impacto_carta": {"pequeno": 2, "mediano": 5}}), AvisoTextos.movs(1), PantallaEleccion.nota_umbral(51.0), PantallaEleccion.nota_umbral(49.0),
		Idioma.t(PantallaEleccion.NOTA_VOTO)]
	for a in avisos:
		var s := sospechosas(a, _palabras)
		if not s.is_empty():
			_fallos.append("[avisos] %s ← %s" % [a, ", ".join(s)])
	Ajustes.idioma = "es"
	Ajustes.guardar()
	for f in _fallos:
		print("ESPAÑOL EN INGLÉS: ", f)
	print("Textos revisados: %d · fugas: %d" % [_vistos.size(), _fallos.size()])
	if _fallos.is_empty():
		print("INGLES SIN ESPAÑOL OK")
	quit(0 if _fallos.is_empty() else 1)
