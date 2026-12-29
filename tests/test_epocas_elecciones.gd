extends SceneTree
## «Ganarle al presidente real de la época» de 1932 a 1970 (dueño, 22-dic-2026: «asi puedes ganarle al presidente real de la epoca y
## cambiar la historia»; tools/epocas_elecciones.json). Comprueba: (1) los 8 gobiernos que llegaron por la elección presidencial de 1932,
## 1938, 1942, 1946, 1952, 1958, 1964 y 1970 ofrecen «Enfrentar al presidente real» con el ganador real como rival (nombre, partido y
## estilo) y la copia empieza en la campaña con ese rival en los debates; (2) la fecha de la elección y la del Congreso Pleno coinciden con
## las fuentes (tabla de abajo) y las fuentes de cada una están en la época; (3) en 1946, 1952, 1958 y 1970 la hoja de inicio dice que
## decidió el Congreso Pleno, y en las demás no; (4) de 1990 en adelante el rival sigue genérico donde la persona no es utilizable (viva o
## fallecida hace menos de 5 años) y Aylwin sigue con su nombre; (5) los datos del juego (y su huella) no cambian.

## gobierno: [época, ganador real, fecha de la elección, fecha del Congreso Pleno ("" si hubo mayoría absoluta)]. Fuentes: 1932 Wikipedia
## «1932 Chilean general election» y BCN (reseña de Arturo Alessandri Palma: «En octubre de 1932»); 1938 BCN (reseña de Pedro Aguirre
## Cerda: «electo presidente el 25 de octubre de 1938»); 1942 Wikipedia «1942 Chilean presidential election»; 1946 BCN (reseña de Gabriel
## González Videla: urnas el 4 de septiembre y «136 votos contra 46 [...] el 24 de octubre de 1946»; la Wikipedia en inglés da 138); 1952, 1958, 1964 y 1970 BCN,
## procesos eleccionarios (elección presidencial de 04-09); Congreso Pleno: 1952 Wikipedia (24-oct-1952, 132 a 12), 1958 FRUS 1958-1960
## vol. V supl., Chile, doc. CH-8 («joint session on October 24»), 1970 BCN (reseña de Salvador Allende: 24-oct-1970, 153 a 35).
const ELECCIONES := {
	"gob_alessandri_1932": ["republica_presidencial_1932_1958", "Arturo Alessandri Palma", "1932-10-30", ""],
	"gob_aguirre_cerda_1938": ["republica_presidencial_1932_1958", "Pedro Aguirre Cerda", "1938-10-25", ""],
	"gob_rios_1942": ["republica_presidencial_1932_1958", "Juan Antonio Ríos Morales", "1942-02-01", ""],
	"gob_gonzalez_videla_1946": ["republica_presidencial_1932_1958", "Gabriel González Videla", "1946-09-04", "1946-10-24"],
	"gob_ibanez_1952": ["republica_presidencial_1932_1958", "Carlos Ibáñez del Campo", "1952-09-04", "1952-10-24"],
	"gob_alessandri_rodriguez_1958": ["alessandri_frei_1958_1970", "Jorge Alessandri Rodríguez", "1958-09-04", "1958-10-24"],
	"gob_frei_1964": ["alessandri_frei_1958_1970", "Eduardo Frei Montalva", "1964-09-04", ""],
	"gob_allende_1970": ["allende_1970_1973", "Salvador Allende Gossens", "1970-09-04", "1970-10-24"],
}
const CONGRESO := "Congreso Pleno"

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _partido(datos: Dictionary, esc: Dictionary) -> Dictionary:
	var r: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		r.append(p["opciones"][1])
	var p := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", r, datos["ideologia"])
	p["escenario"] = esc
	return p


func _textos_hoja(esc: Dictionary, inf: Dictionary) -> String:
	## Todo lo que dice la hoja «Jugar» de ese gobierno (HojaInicio, con sus modos).
	var host := Control.new()
	host.size = Vector2(390, 844)
	root.add_child(host)
	var hoja := HojaInicio.abrir(host, esc, func(_c: Dictionary) -> void: pass, inf)
	var t := ""
	for l in hoja.find_children("*", "Label", true, false):
		t += (l as Label).text + "\n"
	host.free()
	return t


func _gobierno(datos: Dictionary, gid: String, fila: Array, curado: Dictionary) -> void:
	var p := Epoca.cargar(String(fila[0]))
	var g := Epoca.gobierno(p, gid)
	var el: Dictionary = g.get("eleccion", {}) if g.get("eleccion") is Dictionary else {}
	_check(String(el.get("fecha", "")) == String(fila[2]), "%s: la elección fue el %s (%s)" % [gid, fila[2], el.get("fecha")])
	var cp: Dictionary = el.get("congreso_pleno", {}) if el.get("congreso_pleno") is Dictionary else {}
	_check(String(cp.get("fecha", "")) == String(fila[3]), "%s: Congreso Pleno «%s» (%s)" % [gid, fila[3], cp.get("fecha")])
	_check(String(el.get("fecha", "")) < String(g["desde"]) and (cp.is_empty() or String(cp["fecha"]) < String(g["desde"])), "%s: la elección va antes del gobierno" % gid)
	_check(String((curado.get(gid, {}) as Dictionary).get("fecha", "")) == String(fila[2]), "%s: el paquete coincide con tools/epocas_elecciones.json" % gid)
	var ids := {}
	for f in p["fuentes"]:
		ids[String(f["id"])] = true
	for bloque in [el, cp]:
		if bloque.is_empty():
			continue
		_check(String(bloque.get("resultado", "")) != "" and not (bloque.get("fuentes", []) as Array).is_empty(), "%s: resultado con fuente" % gid)
		for fid in bloque.get("fuentes", []):
			_check(ids.has(String(fid)) and (g["fuentes"] as Array).has(fid), "%s: la fuente «%s» está en la época y en el gobierno" % [gid, fid])
	var esc := Epoca.a_escenario(datos, p, gid)
	var inf := EpocaModos.info(datos, p, gid, esc)
	var en: Dictionary = inf[EpocaModos.ENFRENTAR]
	_check(String(en.get("nombre", "")) == String(fila[1]) and bool(en.get("real", false)), "%s: el rival es el ganador real, %s (%s)" % [gid, fila[1], str(en)])
	_check(String(en.get("partido", "")) == EpocaModos.partido_gobernante(esc, g) and String(en.get("estilo", "")) != "", "%s: con su partido y su estilo" % gid)
	_check(bool(en.get("congreso", true)) == (String(fila[3]) != ""), "%s: «congreso» dice si decidió el Congreso Pleno" % gid)
	var c := EpocaModos.con_modo(esc, EpocaModos.ENFRENTAR, inf)
	_check(Escenario.errores(c, datos).is_empty() and String(c[EscenarioModos.RIVAL]["nombre"]) == String(fila[1]), "%s: la copia es válida y trae al ganador como rival" % gid)
	var hoja := _textos_hoja(esc, inf)
	_check(hoja.contains(String(fila[1])) and hoja.contains(CONGRESO) == (String(fila[3]) != ""), "%s: la hoja nombra al rival y dice si decidió el Congreso Pleno" % gid)
	if gid == "gob_alessandri_rodriguez_1958":  # se presentó como independiente (reseña de la BCN), no como militante liberal
		_check(String(en.get("partido_nombre", "")).begins_with("Independiente") and hoja.contains("tu rival es %s (Independiente" % fila[1]) and not hoja.contains("%s (Partido Liberal)" % fila[1]), "1958: Alessandri figura como independiente (%s)" % str(en.get("partido_nombre")))
		var m58 := Partida.crear(datos, 58, _partido(datos, c))
		_check(String(m58.catalogo_leyes["cadena_debates"]["debate"]["rival_campana"]["cargo"]).begins_with("Independiente"), "1958: en los debates también figura como independiente")
		m58.cerrar()
	if gid == "gob_gonzalez_videla_1946":  # una partida de punta a punta: empieza en la campaña con el ganador en los debates
		var m := Partida.crear(datos, 46, _partido(datos, c))
		var rc: Dictionary = m.catalogo_leyes["cadena_debates"]["debate"]["rival_campana"]
		_check(m.estado.etapa == "campana" and String(rc["nombre"]) == String(fila[1]), "1946: empiezas en la campaña contra %s (%s, %s)" % [fila[1], m.estado.etapa, rc.get("nombre")])
		m.cerrar()


func _transicion(datos: Dictionary) -> void:
	## De 1990 en adelante: el rival real solo si el nombre es utilizable (hoy solo Aylwin); el resto, genérico.
	var p := Epoca.cargar("transicion_1990_hoy")
	var generico := String(Epoca.indice()["escenario"]["modos"]["rival_generico"])
	var reales := 0
	for g in p["gobiernos"]:
		var gid := String(g["id"])
		var esc := Epoca.a_escenario(datos, p, gid)
		var en: Dictionary = EpocaModos.info(datos, p, gid, esc)[EpocaModos.ENFRENTAR]
		var util := bool((g["rival_historico"]["presidente_real"] as Dictionary).get("real", false)) and bool(g["gobernante"]["real"])
		reales += 1 if util else 0
		_check(not en.is_empty() and bool(en["real"]) == util and (util or String(en["nombre"]) == generico) and not bool(en["congreso"]), "%s: rival %s" % [gid, str(en)])
	_check(reales == 1, "de 1990 en adelante solo Aylwin tiene nombre utilizable (%d)" % reales)


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	var curado: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tools/epocas_elecciones.json"))
	var elecciones: Dictionary = (curado as Dictionary).get("elecciones", {}) if curado is Dictionary else {}
	_check(elecciones.keys().size() == ELECCIONES.size(), "tools/epocas_elecciones.json trae las 8 elecciones (%d)" % elecciones.size())
	for gid in ELECCIONES:
		_gobierno(datos, gid, ELECCIONES[gid], elecciones)
	_transicion(datos)
	_check(Datos.huella(datos) == huella, "los datos del juego (y su huella) no cambian")
	print("test_epocas_elecciones: ", "OK" if fallos == 0 else "%d fallos" % fallos)
	quit(1 if fallos > 0 else 0)
