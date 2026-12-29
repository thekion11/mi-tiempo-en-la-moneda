class_name EscenasRecorrido
extends RefCounted
## Escenas de muestra de la inauguración de una línea (tools/muestra_recorrido.gd y tests/test_choques_recorrido.gd): arma cada
## línea igual que LineasJugador.registrar (variante del Comité o trazado propio, estaciones del grafo, nombres sugeridos).

const ESCENAS := {
	"norte_a": {"prop": "prop_metro_norte", "var": "A", "linea": "Línea Independencia", "banos": 0, "color": 0, "fecha": "2027-09-01"},
	"norte_b": {"prop": "prop_metro_norte", "var": "B", "linea": "Viaducto Recoleta", "banos": 1, "color": 0, "fecha": "2027-09-01"},
	"norte_propio": {"prop": "prop_metro_norte", "var": "A", "linea": "Línea Bellavista", "banos": 2, "color": 0, "fecha": "2027-09-01",
		"propias": [[0.5340, 0.2810], [0.5180, 0.2150], [0.5030, 0.1500], [0.4920, 0.0900], [0.4800, 0.0350]]},
	"sur_a": {"prop": "prop_metro_suroriente", "var": "A", "linea": "Línea Suroriente", "banos": 2, "color": 2, "fecha": "2028-03-01"},
	"sur_b": {"prop": "prop_metro_suroriente", "var": "B", "linea": "Viaducto Vicuña Mackenna", "banos": 0, "color": 2, "fecha": "2028-03-01"},
	"sur_c": {"prop": "prop_metro_suroriente", "var": "C", "linea": "Sur", "banos": 1, "color": 2, "fecha": "2028-03-01",
		"estaciones": ["A", "B", "C", "D", "E"]},
	"sur_propio": {"prop": "prop_metro_suroriente", "var": "A", "linea": "Línea Libertador Bernardo O'Higgins del Bicentenario", "banos": 2,
		"color": 3, "fecha": "2029-12-20", "propias": [[0.5340, 0.2810], [0.5700, 0.3600], [0.6100, 0.4700], [0.6600, 0.5900], [0.7200, 0.7500]]},
	"tren": {"prop": "prop_tren_valparaiso", "var": "A", "linea": "Tren Santiago–Valparaíso", "banos": 2, "color": 4, "fecha": "2029-01-01"},
	"tren_bus": {"prop": "prop_tren_valparaiso", "var": "C", "linea": "Bus rápido a Valparaíso", "banos": 0, "color": 4, "fecha": "2029-01-01"},
	"buses": {"prop": "prop_buses_maipu", "var": "A", "linea": "Corredor Pajaritos", "banos": 0, "color": 5, "fecha": "2027-06-01"},
	"segunda": {"prop": "prop_tranvia_oriente", "var": "A", "linea": "Tranvía Oriente", "banos": 0, "color": 1, "fecha": "2029-06-01",
		"previas": ["norte_a"]},
	"tercera": {"prop": "prop_metro_suroriente", "var": "A", "linea": "Línea Suroriente", "banos": 2, "color": 2, "fecha": "2030-02-01",
		"previas": ["norte_a", "segunda"]},
	"transversal": {"prop": "prop_metro_suroriente", "var": "A", "linea": "Línea Transversal Sur", "banos": 1, "color": 3, "fecha": "2030-06-01",
		"propias": [[0.3000, 0.6300], [0.4000, 0.6350], [0.5000, 0.6400], [0.6000, 0.6450], [0.7000, 0.6500]]},
	"piloto": {"prop": "prop_metro_suroriente", "var": "A", "linea": "Línea Suroriente", "banos": 2, "color": 2, "fecha": "2031-03-01",
		"previas": ["norte_a", "segunda", "buses", "tren", "transversal"]},  # la sexta línea del jugador, con sus cinco anteriores abiertas
	"mixta": {"prop": "prop_metro_norte", "var": "A", "linea": "Línea Recoleta Mixta", "banos": 1, "color": 1, "fecha": "2031-09-01",
		"previas": ["sur_a", "segunda", "buses", "tren", "transversal"], "niveles": ["subterraneo", "viaducto", "superficie"]},  # por la ficha
}


static func armar(cual: String) -> Dictionary:
	## {linea, previas: [{linea, color}], color, fecha} de una escena, lista para RecorridoObra3D.poner_linea.
	var props: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/propuestas.json"))
	var grafo := GrafoTrazado.new()
	grafo.cargar(JSON.parse_string(FileAccess.get_file_as_string("res://data/geo/grafo_urbano.json")))
	var esc: Dictionary = ESCENAS[cual]
	var previas: Array = []
	for p in esc.get("previas", []):
		previas.append({"linea": linea(ESCENAS[p], grafo, props), "color": RecorridoTrazado.color_de(int(ESCENAS[p]["color"]))})
	var nueva := linea(esc, grafo, props)
	if esc.has("niveles"):  # como lo entregará Líneas libres: la ficha (formato 1) con un nivel por tercio del trazado
		nueva = _por_ficha(nueva, esc["niveles"])
	return {"linea": nueva, "previas": previas, "color": RecorridoTrazado.color_de(int(esc["color"])), "fecha": String(esc["fecha"]),
		"banos": int(esc["banos"])}


static func linea(esc: Dictionary, grafo: GrafoTrazado, props: Array) -> Dictionary:
	## La línea de una escena: trazado limpio (o el guardado con «guardado»), estaciones, nombres, tipo y ficha.
	var prop: Dictionary = {}
	for p in props:
		if p["id"] == esc["prop"]:
			prop = p
	var variante: Dictionary = {}
	for v in prop["variantes"]:
		if v["id"] == esc["var"]:
			variante = v
	var ids: Array = grafo.estaciones_base(variante)
	if esc.has("propias"):  # trazado propio: estaciones movidas por el jugador, como en el Comité
		ids = []
		for q in esc["propias"]:
			ids.append(grafo.nodo_cercano(Vector2(q[0], q[1])))
		variante = grafo.variante_modificada(variante, ids, 0.5, 0.5)
	var estaciones: Array = []
	for id in ids:
		if grafo.pos.has(id):
			estaciones.append([snappedf(grafo.pos[id].x, 0.0001), snappedf(grafo.pos[id].y, 0.0001)])
	var fuente: Array = variante["trazado"]
	if not OS.get_cmdline_user_args().has("guardado"):  # por defecto, el trazado limpio propuesto; «guardado» muestra el del juego
		fuente = RecorridoTrazado.ruta_limpia(grafo, ids)["puntos"]
	var trazado: Array = []
	for q in fuente:
		trazado.append([snappedf(float(q[0]), 0.0001), snappedf(float(q[1]), 0.0001)])
	var nombres: Array = []  # sin «estaciones» en la escena: los que sugiere el juego (NombresEstacion), como si el jugador los aceptara
	var sugeridos := NombresEstacion.sugerir(estaciones)
	for i in range(estaciones.size()):
		var propios: Array = esc.get("estaciones", [])
		nombres.append(propios[i] if i < propios.size() else sugeridos[i])
	var tipo := RecorridoVehiculo.tipo_de(String(prop["id"]), String(variante["nombre"]))
	var elevada := bool(variante.get("elevada", false))
	var texto: String = {"tranvia": "Tranvía a nivel", "tren": "Tren en viaducto" if elevada else "Tren", "bus": "Corredor de buses"}.get(tipo,
			"Metro en viaducto" if elevada else "Metro subterráneo")
	return {"nombre": esc["linea"], "trazado": trazado, "estaciones": estaciones, "nombres_estaciones": nombres, "elevada": elevada, "tipo": tipo,
		"ficha": RecorridoTrazado.ficha(estaciones.size(), texto, float(variante["costo_musd"]), _anios_reales(prop, variante), int(esc["banos"]),
				String(prop["id"])),
		"subtitulo": "Variante %s · %s" % [variante["id"], variante["nombre"]]}


static func _anios_reales(prop: Dictionary, variante: Dictionary) -> float:
	## Lo que la obra dura de verdad en la partida (MotorCartas: plazo del Comité × la parte que cabe en la capacidad fiscal), no
	## el plazo que muestra el Comité. En el juego, la inauguración usa los días de la obra terminada (con sus retrasos).
	var leyes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/leyes.json"))
	var costo := float(variante["costo_musd"])
	var ratio := 1.0 if costo <= 0.0 else clampf(float(prop["capacidad_musd"]) / costo, float(leyes["dinamica"]["ratio_obra_min"]), 1.0)
	return float(roundi(float(variante["plazo_anios"]) * 365.0 * ratio)) / 365.0


static func _por_ficha(l: Dictionary, niveles: Array) -> Dictionary:
	## La línea pasada por RecorridoFicha, como si viniera de FichaLinea.de: tramos con nivel propio y coches de la ficha.
	var n: int = (l["trazado"] as Array).size()
	var cortes: Array = []
	for i in range(niveles.size()):
		cortes.append({"desde": n * i / niveles.size(), "nivel": niveles[i]})
	var ests: Array = []
	for i in range((l["estaciones"] as Array).size()):
		ests.append({"pos": l["estaciones"][i], "nombre": l["nombres_estaciones"][i]})
	var r := RecorridoFicha.linea({"version": 1, "nombre": l["nombre"], "vehiculo": "metro", "niveles": cortes, "trazado": l["trazado"],
			"estaciones": ests, "material": {"modelo": "inventado", "inventado": true, "coches": 5}})
	r.erase("combina")  # sin combinaciones en la ficha de prueba: las da la distancia, como siempre
	r.erase("ya_suave")  # el trazado del Comité viene sin suavizar
	for k in ["subtitulo", "ficha"]:
		r[k] = l[k]
	return r
