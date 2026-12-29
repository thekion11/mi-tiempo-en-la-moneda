class_name CaraJugador
extends RefCounted
## La cara que eliges para tu personaje (dueño, 4-dic-2026: «y que sea mas profundo»; docs/DECISIONES.md «Elegir la cara»). Sin elegir nada,
## sale de tu nombre, como siempre; lo elegido se guarda por nombre en user://caras.json, así la misma persona se ve igual en la carrera, la
## campaña, La Moneda y la televisión. Solo presentación: no entra al guardado, a la repetición ni a la huella.

const MAXIMO := 40  # nombres que se recuerdan
const PREFIJO := "jugador|"  # semilla de la cara de quien juega (PersonajePixel, CarreraCabecera.rostro)
## Lo que se puede elegir: rasgo -> valores. El orden es el de las cartas.
const OPCIONES := {
	"pelo": ["corto", "raya", "atras", "copete", "rapado", "entradas", "coronilla", "calvo", "rizado", "despeinado", "melena", "largo", "tomate", "cola", "ondulado", "pixie", "flequillo", "rizado_largo"],
	"color_pelo": [0, 1, 2, 3, 4, 5, 6, 7], "piel": [0, 1, 2, 3, 4, 5],
	"forma": ["ovalada", "redonda", "cuadrada", "alargada", "corazon", "mofletuda"],
	"ojos": ["punto", "almendra", "grandes", "chicos", "cansados"], "cejas": ["rectas", "gruesas", "finas", "arqueadas", "pobladas"],
	"nariz": ["boton", "recta", "ancha", "aguilena", "larga"], "boca": ["normal", "ancha", "fina", "gruesa"],
	"lentes": ["", "redondos", "rectos", "gruesos", "medialuna"], "barba": ["", "bigote", "barba", "candado", "sombra", "bigotazo", "patillas"],
	"ropa": ["traje", "blusa", "sueter", "camiseta", "chaleco", "bata"], "color_ropa": [0, 1, 2, 3, 4, 5, 6, 7],
}
const EXTRAS: Array[String] = ["aros", "collar", "pecas", "lunar"]  # se suman: ninguno, uno o varios

static var en_espera := {}  # la elegida al crear el personaje, hasta que la partida empieza y se sabe con qué nombre
static var ruta := "user://caras.json"  # solo lo cambian las pruebas
static var _caras := {}  # nombre -> rasgos elegidos
static var _leida := ""  # la ruta ya leída


static func _todas() -> Dictionary:
	if _leida != ruta:
		_leida = ruta
		var d: Variant = Datos.leer_json(ruta) if FileAccess.file_exists(ruta) else null
		_caras = d if d is Dictionary else {}
	return _caras


static func limpiar(x: Variant) -> Dictionary:
	## Solo rasgos y valores que existen (el archivo puede venir dañado o de otra versión).
	var res := {}
	if not x is Dictionary:
		return res
	for k: String in OPCIONES:
		var v: Variant = (x as Dictionary).get(k)
		if v is float:  # así vuelven los números de un JSON
			v = int(v)
		if v != null and typeof(v) == typeof(OPCIONES[k][0]) and v in OPCIONES[k]:
			res[k] = v
	if (x as Dictionary).get("extras") is Array:
		res["extras"] = EXTRAS.filter(func(e: String) -> bool: return e in x["extras"])
	return res


static func de(nombre: String) -> Dictionary:
	## Lo elegido para ese nombre; {} si su cara sale del nombre.
	return limpiar(_todas().get(nombre.strip_edges(), {}))


static func guardar(nombre: String, cara: Dictionary) -> void:
	## {} vuelve a la cara que sale del nombre.
	var t := _todas()
	var n := nombre.strip_edges()
	t.erase(n)  # al final: la última que se usó
	var limpia := limpiar(cara)
	if not limpia.is_empty():
		t[n] = limpia
	while t.size() > MAXIMO:
		t.erase(t.keys()[0])
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(t))


static func al_empezar(partido: Dictionary, directo: bool) -> void:
	## Empieza una partida: la cara elegida al crear el personaje queda con su nombre (o el de su partido, si no lo escribió). `directo`:
	## partida rápida, sin haber creado a nadie.
	var n := String((partido.get("personaje", {}) as Dictionary).get("nombre", ""))
	if not directo and not en_espera.is_empty():
		guardar(n if n.strip_edges() != "" else String(partido.get("nombre", "")), en_espera)
	en_espera = {}


static func vestir(rasgos: Dictionary, elegida: Dictionary) -> Dictionary:
	## Los rasgos con lo elegido encima. Las canas que llegan con la edad (modo carrera) se respetan.
	var r := rasgos.duplicate(true)
	r.merge(elegida, true)
	if int(rasgos.get("edad", 1)) == 2 and int(rasgos.get("color_pelo", 0)) >= 6 and not elegida.is_empty():
		r["color_pelo"] = maxi(int(rasgos["color_pelo"]), int(r["color_pelo"]))
	return r


static func al_azar() -> Dictionary:
	var c := {}
	for k: String in OPCIONES:
		c[k] = (OPCIONES[k] as Array).pick_random()
	if randf() < 0.55:
		c["lentes"] = ""
	if randf() < 0.55:
		c["barba"] = ""
	c["extras"] = EXTRAS.filter(func(_e: String) -> bool: return randf() < 0.2)
	return c
