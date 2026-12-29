class_name EnciclopediaCatalogo
extends RefCounted
## Índice de la enciclopedia (PantallaEnciclopedia): lee los datos que ya existen (cartas, instituciones, países, organismos, glosario y
## épocas) y los entrega como páginas. No inventa nada: cada página trae lo que dice su dato. Todo se arma la primera vez que se pide, nunca
## al arrancar el juego, y queda en memoria.
##
## Una página es {id: «carta:…», cat, grupo, titulo, sub, icono, color, dato}; `grupo` es el filtro de su categoría y, en las cartas,
## hay además `conj` (conjunto de época), `tema` y `cid` (id de la carta).
##
## Cartas por época, solo con datos: el conjunto «actual» son las cartas de data/cartas*.json; cada época de data/epocas/indice.json es un
## conjunto más y sus cartas son las de `escenario.propias.cartas`. Cada carta pertenece a un solo conjunto: el que diga su campo opcional
## `epoca` (id de la época) o, si no lo trae, la época con la que comparte más años (sin ninguna en común, la más cercana: no se pierde). Para sumar una época o cartas basta con agregarlas al índice.

const ACTUAL := "actual"
const CATEGORIAS := [["cartas", "Cartas", "card"], ["epocas", "Épocas de Chile", "star"], ["instituciones", "Instituciones", "capital"],
	["paises", "Países y organismos", "globe"], ["conceptos", "Conceptos", "escuela"], ["finales", "Finales y logros", "baul"]]
const TEMAS := {"vivienda": "Vivienda", "comite": "Comité", "energia": "Energía", "hacienda": "Hacienda", "salud": "Salud", "educacion": "Educación",
	"seguridad": "Seguridad", "transportes": "Transportes", "economia": "Economía", "social": "Social", "medioambiente": "Medio ambiente",
	"politica": "Política", "descentralizacion": "Descentralización", "obras": "Obras", "oposicion": "Oposición", "estado": "Estado"}
const GRUPOS := {"epocas": [["epoca", "Épocas"], ["gobierno", "Gobiernos"], ["figura", "Figuras"]],
	"instituciones": PanelInstituciones.PODERES, "paises": [["organismo", "Organismos"], ["América", "América"], ["Europa", "Europa"], ["Asia", "Asia"],
	["África", "África"], ["Oceanía", "Oceanía"]], "conceptos": [], "cartas": []}

const RARAS := {"à": "a", "â": "a", "ä": "a", "ã": "a", "å": "a", "è": "e", "ê": "e", "ë": "e", "ì": "i", "î": "i", "ï": "i", "ò": "o", "ô": "o", "ö": "o",
	"õ": "o", "ø": "o", "ù": "u", "û": "u", "ç": "c", "ý": "y", "š": "s", "ž": "z"}

static var _raras: RegEx
var indice: Dictionary = {}  # índice de épocas; las pruebas pueden inyectar otro
var leyes: Dictionary = {}
var vida: Array = []  # §R15c: logros de la vida del modo carrera, para la galería
var _base: Array = []  # cartas de data/cartas*.json
var _paginas: Dictionary = {}  # categoría -> [páginas]
var _por_id: Dictionary = {}  # id de página -> página (solo categorías ya armadas)
var _planos: Dictionary = {}  # id de página -> texto de búsqueda sin tildes, armado en la primera búsqueda
var _conjuntos: Array = []

static var _comun: EnciclopediaCatalogo  # el de los datos del juego, compartido entre aperturas
static var _idioma := ""  # idioma con que se armó: los títulos y el buscador van en el idioma elegido


static func comun(datos: Dictionary) -> EnciclopediaCatalogo:
	## El catálogo de los datos del juego. `datos`: los que Main ya cargó (vacío = se leen aquí).
	if _comun == null or _idioma != Idioma.actual:
		_idioma = Idioma.actual
		var d := datos if datos.has("cartas") else Datos.cargar_todo()
		_comun = EnciclopediaCatalogo.new(d["cartas"], d.get("leyes", {}), Epoca.indice())
		_comun.vida = d.get("carrera_vida", {}).get("logros", [])
	return _comun


func _init(cartas: Array, p_leyes: Dictionary, p_indice: Dictionary) -> void:
	_base = cartas
	leyes = p_leyes
	indice = p_indice


static func plano(t: String) -> String:
	## Sin mayúsculas ni tildes, para buscar «educacion» y encontrar «Educación».
	var s := t.to_lower().strip_edges()
	for par in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"], ["ñ", "n"]]:
		s = s.replace(par[0], par[1])
	if _raras == null:
		_raras = RegEx.create_from_string("[%s\\x{0300}-\\x{036f}]" % "".join(RARAS.keys()))
	if _raras.search(s) != null:  # apellidos y nombres de otros idiomas, y la tilde suelta («e» + marca) que mandan algunos teclados
		for k: String in RARAS:
			s = s.replace(k, RARAS[k])
		s = _raras.sub(s, "", true)
	return s


# --- Conjuntos de cartas por época ---

func conjuntos() -> Array:
	## [{id, titulo, cartas: [cartas], anios: {id de carta: [desde, hasta]}}]: «2025 en adelante» primero y después las épocas del índice.
	if not _conjuntos.is_empty():
		return _conjuntos
	_conjuntos = [{"id": ACTUAL, "titulo": "2025 en adelante", "cartas": _base, "anios": {}}]
	var por_epoca := {}
	for e in indice.get("epocas", []):
		var c := {"id": String(e["id"]), "titulo": String(e.get("titulo", e["id"])), "cartas": [], "anios": {}}
		por_epoca[c["id"]] = c
		_conjuntos.append(c)
	var propias: Dictionary = (indice.get("escenario", {}) as Dictionary).get("propias", {})
	for p in propias.get("cartas", []):
		var casa := _casa_de(p)
		if por_epoca.has(casa):
			(por_epoca[casa]["cartas"] as Array).append(p["carta"])
			por_epoca[casa]["anios"][String(p["carta"]["id"])] = [EpocaPropias.anio(p.get("desde", 0)), EpocaPropias.anio(p.get("hasta", 0))]
	return _conjuntos


func _casa_de(p: Dictionary) -> String:
	## `comunes` negativo = años que la separan de la época: una carta de fechas sin época, o con una `epoca` que no existe, va a la más cercana.
	var mejor := ""
	var mas := -100000
	for e in indice.get("epocas", []):
		if String(e["id"]) == String(p.get("epoca", "")):
			return String(e["id"])
		var per: Dictionary = e.get("periodo", {})
		var comunes := mini(EpocaPropias.anio(p.get("hasta", 0)), _anio(per.get("hasta"))) - maxi(EpocaPropias.anio(p.get("desde", 0)), _anio(per.get("desde"))) + 1
		if comunes > mas:
			mas = comunes
			mejor = String(e["id"])
	return mejor


static func _anio(v: Variant) -> int:
	return int(String(v).left(4)) if v is String else 0


func conjunto(id: String) -> Dictionary:
	for c in conjuntos():
		if String(c["id"]) == id:
			return c
	return {}


func avance(conj: String = "") -> Vector2i:
	## (descubiertas, total) de un conjunto, o de todas las cartas si `conj` está vacío.
	var r := Vector2i.ZERO
	var vistas: Dictionary = EnciclopediaColeccion.datos()["cartas"]
	for c in conjuntos():
		if conj != "" and String(c["id"]) != conj:
			continue
		r.y += (c["cartas"] as Array).size()
		for k in c["cartas"]:
			r.x += 1 if vistas.has(String(k["id"])) else 0
	return r


func nuevas() -> int:
	## Cartas descubiertas y sin leer que existen en el catálogo: un id retirado de los datos, o la carta propia de un escenario, no tiene página.
	var n := 0
	var marcadas: Dictionary = EnciclopediaColeccion.datos()["nuevas"]
	if not marcadas.is_empty():
		for c in conjuntos():
			for k in c["cartas"]:
				n += 1 if marcadas.has(k["id"]) else 0
	return n


# --- Páginas ---

func paginas(cat: String) -> Array:
	if not _paginas.has(cat):
		var r: Array = []
		match cat:
			"cartas": r = _de_cartas()
			"epocas": r = _de_epocas()
			"instituciones": r = _de_instituciones()
			"paises": r = _de_paises()
			"conceptos": r = _de_conceptos()
		_paginas[cat] = r
		for p in r:
			_por_id[String(p["id"])] = p
	return _paginas[cat]


func pagina(id: String) -> Dictionary:
	## Página por id («carta:…», «epoca:…», «gobierno:…», «figura:…», «institucion:…», «pais:…», «organismo:…», «concepto:…»); {} si no existe.
	const DE := {"carta": "cartas", "epoca": "epocas", "gobierno": "epocas", "figura": "epocas", "institucion": "instituciones", "pais": "paises",
		"organismo": "paises", "concepto": "conceptos"}
	if not _por_id.has(id):
		paginas(String(DE.get(id.get_slice(":", 0), "")))
	return _por_id.get(id, {})


func _de_cartas() -> Array:
	var r: Array = []
	for c in conjuntos():
		var epoca := Idioma.t(String(c["titulo"]))
		var subs := {}  # «época · tema» es el mismo texto para cientos de cartas
		for k: Dictionary in c["cartas"]:
			var tema := String(k.get("categoria", ""))
			if not subs.has(tema):
				subs[tema] = "%s · %s" % [epoca, nombre_tema(tema)]
			r.append({"id": "carta:" + String(k["id"]), "cid": String(k["id"]), "cat": "cartas", "grupo": "carta", "conj": c["id"], "tema": tema, "titulo": Idioma.t(String(k.get("titulo", ""))),
				"sub": subs[tema], "icono": "card", "color": CartaUI.COLORES_CATEGORIA.get(tema, Tema.PANEL), "dato": k})
	return r


static func nombre_tema(t: String) -> String:
	return Idioma.t(String(TEMAS.get(t, t.capitalize())))


static func anios(per: Dictionary) -> String:
	return "%s-%s" % [String(per.get("desde", "")).left(4), String(per.get("hasta", "")).left(4)]


func _de_epocas() -> Array:
	var eps: Array = []
	var gobs: Array = []
	for e: Dictionary in indice.get("epocas", []):
		eps.append({"id": "epoca:" + String(e["id"]), "cat": "epocas", "grupo": "epoca", "titulo": Idioma.t(String(e.get("titulo", e["id"]))), "sub": anios(e.get("periodo", {})),
			"icono": "star", "color": Tema.ORO, "dato": e})
		for g: Dictionary in e.get("gobiernos", []):
			gobs.append({"id": "gobierno:" + String(g["id"]), "cat": "epocas", "grupo": "gobierno", "titulo": String(g.get("gobernante", "")), "sub": "%s · %s" % [anios(g), Idioma.t(String(e.get("titulo", "")))],
				"icono": "capital", "color": Tema.TEXTO_SUAVE, "dato": g, "epoca": String(e["id"])})
	var figs: Array = []
	for grupo in EpocaFiguras.por_epoca():
		for f: Dictionary in grupo["figuras"]:
			figs.append({"id": "figura:" + String(f["figura"]), "cat": "epocas", "grupo": "figura", "titulo": String(f["nombre"]), "sub": "%s · %s" % [EpocaFiguras.vida(f), Idioma.t(String(grupo["epoca"]["titulo"]))],
				"icono": "person", "color": Tema.TEXTO_SUAVE, "dato": f, "epoca": String(grupo["epoca"]["id"])})
	return eps + gobs + figs


func _de_instituciones() -> Array:
	var r: Array = []
	var lista: Variant = Datos.leer_json("res://data/instituciones.json")
	var poderes := {}
	for par in PanelInstituciones.PODERES:
		poderes[par[0]] = Idioma.t(String(par[1]))
	for i: Dictionary in (lista if lista is Array else []):
		r.append({"id": "institucion:" + String(i["id"]), "cat": "instituciones", "grupo": String(i["poder"]), "titulo": Idioma.t(String(i["nombre"])), "sub": String(poderes.get(i["poder"], "")), "icono": "capital", "color": Tema.ORO, "dato": i})
	return r


var _mundo: Dictionary = {}


func mundo() -> Dictionary:
	if _mundo.is_empty():
		var m: Variant = Datos.leer_json("res://data/mundo.json")
		_mundo = m if m is Dictionary else {"paises": [], "organismos": []}
	return _mundo


func _de_paises() -> Array:
	var r: Array = []
	for o: Dictionary in mundo().get("organismos", []):
		r.append({"id": "organismo:" + String(o["id"]), "cat": "paises", "grupo": "organismo", "titulo": "%s · %s" % [o["sigla"], o["nombre"]] if String(o.get("sigla", "")) not in ["", String(o["nombre"])] else String(o["nombre"]),
			"sub": Idioma.t("Chile: %s") % PanelDiplomacia.texto_estado(o, String(o["estado_chile"])), "icono": "people", "color": Tema.ORO, "dato": o})
	var ps: Array = []
	for p: Dictionary in mundo().get("paises", []):
		ps.append({"id": "pais:" + String(p["iso"]), "cat": "paises", "grupo": String(p["continente"]), "titulo": Idioma.t(String(p["nombre"])), "sub": Idioma.t(String(p["subregion"])), "icono": "globe", "color": Tema.TEXTO_SUAVE,
			"dato": p, "orden": plano(Idioma.t(String(p["nombre"])))})
	ps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["orden"]) < String(b["orden"]))
	return r + ps


func _de_conceptos() -> Array:
	var r: Array = []
	for t: Array in Glosario.TERMINOS:
		var def := Glosario.texto(t, leyes)
		r.append({"id": "concepto:" + plano(String(t[0])), "cat": "conceptos", "grupo": "concepto", "titulo": Idioma.t(String(t[0])), "sub": def, "icono": "escuela", "color": Tema.ORO, "dato": t})
	return r


# --- Búsqueda ---

func buscar(cat: String, texto: String, filtro: Dictionary = {}) -> Array:
	## Páginas de `cat` («» = todas las categorías) que contienen todas las palabras de `texto`, con tildes o sin ellas. `filtro`: {grupo, conj,
	## tema, nuevas}. Las cartas por descubrir van después de las descubiertas y solo se encuentran por su época y su tema (el título no se revela).
	var palabras := plano(texto).split(" ", false)
	var cats: Array = [cat] if cat != "" else ["epocas", "instituciones", "conceptos", "paises", "cartas"]
	var r: Array = []
	var ocultas: Array = []
	var vistas: Dictionary = EnciclopediaColeccion.datos()["cartas"]
	var con_filtro := filtro.values().any(func(v: Variant) -> bool: return v is bool and v or v is String and v != "")
	var pistas := {}  # «época · tema» -> si calza: las cartas por descubrir de un mismo grupo se buscan por el mismo texto
	for c in cats:
		for p: Dictionary in paginas(c):
			if con_filtro and not _pasa(p, filtro):
				continue
			var tapada: bool = c == "cartas" and not vistas.has(p["cid"])
			if tapada and cat == "":
				continue  # en la búsqueda general solo sale lo que se puede leer
			if tapada:
				var k: String = p["sub"]
				if not pistas.has(k):
					pistas[k] = _contiene(plano(k), palabras)
				if not pistas[k]:
					continue
			elif not palabras.is_empty() and not _contiene(_plano_de(p), palabras):
				continue
			if tapada:
				ocultas.append(p)
			else:
				r.append(p)
	return r + ocultas


static func oculta(p: Dictionary) -> bool:
	return String(p.get("cat", "")) == "cartas" and not EnciclopediaColeccion.descubierta(String(p["cid"]))


static func _pasa(p: Dictionary, f: Dictionary) -> bool:
	if String(f.get("grupo", "")) != "" and String(p["grupo"]) != String(f["grupo"]):
		return false
	if String(p["cat"]) != "cartas":
		return true
	if String(f.get("conj", "")) != "" and String(p["conj"]) != String(f["conj"]):
		return false
	if String(f.get("tema", "")) != "" and String(p["tema"]) != String(f["tema"]):
		return false
	return not bool(f.get("nuevas", false)) or EnciclopediaColeccion.es_nueva(String(p["cid"]))


func _plano_de(p: Dictionary) -> String:
	if not _planos.has(p["id"]):
		var extra := String((p["dato"] as Dictionary).get("nombre_oficial", "")) if p["dato"] is Dictionary else ""
		_planos[p["id"]] = plano("%s %s %s" % [p["titulo"], p["sub"], extra])
	return _planos[p["id"]]


static func _contiene(t: String, palabras: PackedStringArray) -> bool:
	for w in palabras:
		if not t.contains(w):
			return false
	return true


# --- Relaciones entre páginas ---

func relacionadas(p: Dictionary, maximo: int = 8) -> Array:
	## Páginas a las que enlaza `p`: su época, los gobiernos y figuras, los conceptos que menciona y otras cartas ya descubiertas del mismo tema.
	var r: Array = []
	match String(p["grupo"]):
		"carta":
			if String(p["conj"]) != ACTUAL:
				r.append(pagina("epoca:" + String(p["conj"])))
			r.append_array(_conceptos_en("%s %s" % [p["titulo"], Idioma.t(String((p["dato"] as Dictionary).get("sabor", "-")))]))
			var n := 0
			for o: Dictionary in paginas("cartas"):
				if n < 3 and o["conj"] == p["conj"] and o["tema"] == p["tema"] and o["id"] != p["id"] and not oculta(o):
					r.append(o)
					n += 1
		"epoca":
			for o: Dictionary in paginas("epocas"):
				if String(o.get("epoca", "")) == String(p["dato"]["id"]) and String(o["grupo"]) == "gobierno":
					r.append(o)
			return r.filter(func(x: Dictionary) -> bool: return not x.is_empty())
		"gobierno":
			r.append(pagina("epoca:" + String(p["epoca"])))
			for o: Dictionary in paginas("epocas"):
				if String(o["grupo"]) == "figura" and (o["dato"]["jugable"] as Array).any(func(j: Dictionary) -> bool: return String(j["gobierno"]) == String(p["dato"]["id"])):
					r.append(o)
		"figura":
			r.append(pagina("epoca:" + String(p["epoca"])))
			for j: Dictionary in p["dato"]["jugable"]:
				var g := pagina("gobierno:" + String(j["gobierno"]))
				if g not in r:
					r.append(g)
		_:
			if String(p["cat"]) == "instituciones":
				r.append_array(_conceptos_en("%s %s" % [p["titulo"], " ".join((p["dato"].get("funciones", []) as Array).map(func(x: Variant) -> String: return Idioma.t(String(x))))]))
	return r.filter(func(x: Dictionary) -> bool: return not x.is_empty()).slice(0, maximo)


func _conceptos_en(texto: String) -> Array:
	## Conceptos del glosario que nombra un texto (sin contar lo que va entre paréntesis en el término).
	var t := " " + plano(texto) + " "
	var r: Array = []
	for c: Dictionary in paginas("conceptos"):
		var nombre := plano(String(c["titulo"]).get_slice(" (", 0))
		for borde in [" ", ",", ".", ")", ";", ":"]:
			if t.contains(" " + nombre + borde):
				r.append(c)
				break
	return r
