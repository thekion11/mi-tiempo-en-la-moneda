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
const NO_SE_OFRECE := {"ropa": ["uniforme"]}  # puede venir con el nombre («Teniente…») y se conserva
const FIJOS := {"separacion": [0, 1], "color_lentes": [0, 1, 2]}  # no se eligen: van con el resto para que la cara sea la misma en todas partes
const EXTRAS: Array[String] = ["aros", "collar", "pecas", "lunar"]  # se suman: ninguno, uno o varios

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
	for k: String in OPCIONES.keys() + FIJOS.keys():
		var valores: Array = OPCIONES.get(k, FIJOS.get(k, [])) + NO_SE_OFRECE.get(k, [])
		var v: Variant = (x as Dictionary).get(k)
		if v is float:  # así vuelven los números de un JSON
			v = int(v)
		if v != null and typeof(v) == typeof(valores[0]) and v in valores:
			res[k] = v
	if (x as Dictionary).get("extras") is Array:
		res["extras"] = EXTRAS.filter(func(e: String) -> bool: return e in x["extras"])
	return res


static func semilla(nombre: String) -> String:
	return PREFIJO + _clave(nombre)


static func _clave(nombre: String) -> String:
	## Como lo limpia el juego: «Ana  Pérez» y «Ana Pérez» son la misma persona.
	return LineasJugador.limpiar_nombre(nombre, 80)


static func de(nombre: String) -> Dictionary:
	## Lo elegido para ese nombre; {} si su cara sale del nombre.
	return limpiar(_todas().get(_clave(nombre), {}))


static func de_la_partida() -> Dictionary:
	## La de quien juega la partida abierta. Un gobernante de la época conserva la de su personaje, aunque alguien haya usado ese nombre.
	## La partida rápida, sin personaje creado, tampoco hereda ninguna.
	var m := Animo.motor()
	if m != null and m.estado != null and (EscenarioModos.nombre_jugador(m.estado.partido) != "" or not m.estado.partido.has("personaje")):
		return {}
	return de(Animo.nombre_jugador())


static func guardar(nombre: String, cara: Dictionary) -> void:
	## {} vuelve a la cara que sale del nombre.
	var t := _todas()
	var n := _clave(nombre)
	t.erase(n)  # al final: la última que se usó
	var limpia := limpiar(cara)
	if not limpia.is_empty():
		t[n] = limpia
	while t.size() > MAXIMO:
		t.erase(t.keys()[0])
	var f := FileAccess.open(ruta + ".tmp", FileAccess.WRITE)  # aparte y se renombra: un corte no deja el archivo a medias
	if f != null:
		f.store_string(JSON.stringify(t))
		f.close()
		DirAccess.rename_absolute(ProjectSettings.globalize_path(ruta + ".tmp"), ProjectSettings.globalize_path(ruta))


static func al_empezar(partido: Dictionary) -> void:
	## Empieza una partida: la cara elegida al crear el personaje (viaja con él hasta aquí) se guarda con su nombre, o el de su partido si no
	## lo escribió, y sale de los datos de la partida.
	var pj: Dictionary = partido.get("personaje", {})
	if not pj.has("cara"):
		return
	var n := _clave(String(pj.get("nombre", "")))
	guardar(n if n != "" else String(partido.get("nombre", "")), pj["cara"] if pj["cara"] is Dictionary else {})
	partido["personaje"] = pj.duplicate(true)
	(partido["personaje"] as Dictionary).erase("cara")


static func vestir(rasgos: Dictionary, elegida: Dictionary, por_edad: bool) -> Dictionary:
	## Los rasgos con lo elegido encima. `por_edad`: la edad es la de la partida (modo carrera), así que sus canas se respetan.
	var r := rasgos.duplicate(true)
	r.merge(elegida, true)
	if por_edad and int(rasgos.get("edad", 1)) == 2 and int(rasgos.get("color_pelo", 0)) >= 6 and elegida.has("color_pelo"):
		r["color_pelo"] = maxi(int(rasgos["color_pelo"]), int(r["color_pelo"]))
	return r


static func completa(rasgos: Dictionary) -> Dictionary:
	## Todo lo que se ve de una cara: al elegir una cosa se guardan todas, para que sea la misma en cualquier parte del juego.
	return limpiar(rasgos)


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
