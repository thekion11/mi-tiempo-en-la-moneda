extends SceneTree
## Corrector de realismo (CLAUDE.md §4.6): ningún rechazo del motor llega al jugador como un «no» seco. Toda `razon` que devuelve sim/ tiene texto propio en
## game/componentes/razones.gd, y todos dicen qué hacer después.

const SIN_PISTA: Array[String] = []  # desde el 1-dic-2026 ninguna razón queda exenta: todas dicen qué hacer  # estados o datos inválidos: informan, no hay otra salida
const PISTAS := ["une ", "termina", "espera", "elige", "usa", "vuelve", "revisa", "despide", "deja", "delega", "se renuevan", "se renueva", "antes", "primero", "necesitas", "solo ", "máximo", "intenta", "más adelante", "próxima", "toca", "empieza", "invita", "sigue", "juégala", "entrega"]

var _fallos := 0

func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	var razones := {}
	var dir := DirAccess.open("res://sim")
	for f in dir.get_files():
		if not f.ends_with(".gd") or f.begins_with("carrera_"):  # el modo carrera (§R15) tiene su propio catálogo: _carrera()
			continue
		var txt := FileAccess.get_file_as_string("res://sim/" + f)
		var rx := RegEx.new()
		rx.compile("\"razon\":\\s*\"([a-z_]+)\"")
		for m in rx.search_all(txt):
			razones[m.get_string(1)] = f
	_check(razones.size() >= 30, "se encontraron las razones del motor (%d)" % razones.size())
	var sin_texto: Array[String] = []
	var secos: Array[String] = []
	var textos := Razones.TEXTOS.merged(TextosLinea.RAZONES)  # las de trazar una línea van con los demás textos de esa pantalla
	for r in razones.keys():
		if not textos.has(r):
			sin_texto.append(r)
			continue
		var t := String(textos[r]).to_lower()
		if not SIN_PISTA.has(r) and not PISTAS.any(func(p: String) -> bool: return t.contains(p)):
			secos.append(r)
	_check(sin_texto.is_empty(), "razones sin texto propio (caen en «No se pudo realizar la acción»): %s" % str(sin_texto))
	for r in textos.keys():  # también las razones que hoy no emite sim/ (interfaz): ninguna queda seca
		var t2 := String(textos[r]).to_lower()
		if not razones.has(r) and not PISTAS.any(func(p: String) -> bool: return t2.contains(p)):
			secos.append(r)
	_check(Razones.texto({"razon": "no_existe_esta_razon"}).contains(":"), "el texto por omisión también dice qué hacer")
	_check(secos.is_empty(), "razones alcanzables sin indicación de qué hacer: %s" % str(secos))
	_carrera()
	print("test_razones: %d razones del motor" % razones.size())
	print("test_razones: ", "OK" if _fallos == 0 else "FALLO")
	quit(1 if _fallos > 0 else 0)


func _carrera() -> void:
	## §R15: el modo carrera muestra sus rechazos con data/carrera_vida.json › razones (CarreraTextos.razon). Toda razón que emite
	## sim/carrera_*.gd tiene ahí su texto, y todos dicen qué hacer.
	var cat: Dictionary = (Datos.leer_json("res://data/carrera_vida.json") as Dictionary)["razones"]
	var rx := RegEx.new()
	rx.compile("(?:\"razon\":\\s*|_no\\()\"([a-z_]+)\"")
	var emitidas := {}
	for f in DirAccess.get_files_at("res://sim"):
		if f.begins_with("carrera_") and f.ends_with(".gd"):
			for m in rx.search_all(FileAccess.get_file_as_string("res://sim/" + f)):
				emitidas[m.get_string(1)] = f
	_check(emitidas.size() >= 20, "se encontraron las razones del modo carrera (%d)" % emitidas.size())
	_check(emitidas.keys().all(func(r: String) -> bool: return cat.has(r)), "razones de la carrera sin texto en carrera_vida.json: %s" % str(emitidas.keys().filter(func(r: String) -> bool: return not cat.has(r))))
	var secas: Array = cat.keys().filter(func(r: String) -> bool:
		return not PISTAS.any(func(p: String) -> bool: return String(cat[r]).to_lower().contains(p)))
	_check(secas.is_empty(), "razones de la carrera sin indicación de qué hacer: %s" % str(secas))
	print("test_razones: %d razones del modo carrera" % emitidas.size())
