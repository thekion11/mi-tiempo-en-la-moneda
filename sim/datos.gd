class_name Datos
extends RefCounted
## Carga de los JSON de data/ (única fuente de números del juego).

const EN_LEYES: Array[String] = ["debate_memoria", "oposicion_gobierno", "crisis_largas", "indultos", "voz_ciudadana", "lineas_libres", "red_metro", "dias_red", "imprevistos_obra", "estaciones_identidad"]  # archivos que se leen dentro de leyes[<nombre>]
const ARCHIVOS: Array[String] = ["cartas", "eventos", "leyes", "ministros", "ideologia", "regiones", "propuestas", "fuentes", "metas", "asesores", "coalicion", "mundo", "instituciones", "empresas_estado", "subsidios", "acuerdos", "elenco_ampliado", "regiones_voz", "carrera_vida", "carrera_liceo"]


static func leer_json(ruta: String) -> Variant:
	## Lee un archivo JSON y devuelve su contenido (Variant); null si no existe o no se puede leer.
	var texto := FileAccess.get_file_as_string(ruta)
	if texto == "":
		push_error("No se pudo leer %s" % ruta)
		return null
	return JSON.parse_string(texto)


static func por_id(lista: Array, id: String) -> Dictionary:
	## Primer elemento de la lista cuyo «id» es igual a id; {} si no hay ninguno.
	for x in lista:
		if String(x["id"]) == id:
			return x
	return {}


static func cargar_todo(base: String = "res://data/") -> Dictionary:
	## Carga todos los catálogos de data/ (cartas, eventos, leyes, ministros, regiones…) y arma los índices compartidos de solo lectura.
	var d := {}
	for n in ARCHIVOS:
		d[n] = leer_json("%s%s.json" % [base, n])
	var reales: Variant = leer_json(base + "cartas_reales.json")  # generado por tools/generar_cartas.py desde datos públicos
	if reales is Array:
		d["cartas"] = Array(d["cartas"]) + Array(reales)
	if FileAccess.file_exists(base + "cartas_curadas.json"):  # cartas diseñadas a mano con riesgo, efecto a futuro y texto propio (Fase B)
		var curadas: Variant = leer_json(base + "cartas_curadas.json")
		if curadas is Array:
			d["cartas"] = Array(d["cartas"]) + Array(curadas)
	var evs: Variant = leer_json(base + "juego_eventos_reales.json")  # generado por tools/generar_eventos.py
	if evs is Array:
		d["eventos"] = Array(d["eventos"]) + Array(evs)
	var mazo: Variant = leer_json(base + "campana_mazo.json") if FileAccess.file_exists(base + "campana_mazo.json") else null
	if mazo is Dictionary and d["leyes"] is Dictionary:  # §R13: mazo de eventos de campaña, dentro de leyes (y de la huella)
		d["leyes"]["campana_mazo"] = mazo
	var var_camp: Variant = leer_json(base + "campana_variantes.json") if FileAccess.file_exists(base + "campana_variantes.json") else null
	if var_camp is Dictionary and d["leyes"] is Dictionary:  # §R15: versiones alternativas de los eventos fijos de la campaña (en la huella)
		d["leyes"]["campana_variantes"] = var_camp
	for n in EN_LEYES:  # las cinco mejoras del 23-dic-2026: un archivo por mejora, dentro de leyes (y de la huella)
		var x: Variant = leer_json(base + n + ".json") if FileAccess.file_exists(base + n + ".json") else null
		if x is Dictionary and d["leyes"] is Dictionary:
			d["leyes"][n] = x
	if d["carrera_vida"] is Dictionary and d["carrera_liceo"] is Dictionary:  # §R24: los logros del liceo entran a la colección de logros de la vida
		d["carrera_vida"]["logros"] = Array(d["carrera_vida"]["logros"]) + Array(d["carrera_liceo"]["logros"])
	CrisisLargas.sumar(d, base)  # capítulos de las crisis largas y sus enlaces con los eventos de siempre (§C5-3)
	MotorVitrina.marcar_datos(d, base)  # entrada 4 (29-dic-2026): cartas y eventos de siempre de deporte, ciencia y cultura (data/vitrina_areas.json)
	d["grafo"] = leer_json(base + "geo/grafo_urbano.json")
	for n in ["demanda", "calles"]:  # líneas libres: gente por zona y red de calles, dentro del grafo (y de la huella)
		if d["grafo"] is Dictionary and FileAccess.file_exists("%sgeo/%s_santiago.json" % [base, n]):
			d["grafo"][n] = leer_json("%sgeo/%s_santiago.json" % [base, n])
	d["sectra"] = leer_json(base + "sectra_planes.json")
	var reglas_esc: Variant = leer_json(base + "escenarios/reglas.json") if FileAccess.file_exists(base + "escenarios/reglas.json") else null
	d["escenario_reglas"] = reglas_esc if reglas_esc is Dictionary else {}  # límites del formato de escenario (sim/escenario.gd); fuera de la huella
	d["indices_cartas"] = IndicesCartas.construir(d["cartas"])  # una vez por carga de datos, no por partida
	return d


static func huella(d: Dictionary) -> String:
	## SHA-256 de los datos que afectan al resultado de la simulación. Un guardado solo es reproducible con la misma huella.
	var partes := {}
	for n in ["cartas", "eventos", "leyes", "ministros", "ideologia", "regiones", "propuestas", "sectra", "grafo", "metas", "asesores", "coalicion", "mundo", "instituciones", "empresas_estado", "subsidios", "acuerdos", "elenco_ampliado", "regiones_voz"]:
		partes[n] = d.get(n, {})
	if partes["leyes"] is Dictionary and SOLO_PRESENTACION.any(func(k: String) -> bool: return (partes["leyes"] as Dictionary).has(k)):
		partes["leyes"] = (partes["leyes"] as Dictionary).duplicate()
		for k in SOLO_PRESENTACION:
			(partes["leyes"] as Dictionary).erase(k)
	return Huella.sha(partes)


## Claves de leyes.json que solo usa la interfaz; no entran en la huella (los guardados siguen valiendo): §DW tutorial progresivo;
## 14-dic-2026 finales del periodo (desenlaces) y logros para rejugar (logros_carrera), que se calculan al ver la pantalla de fin;
## 15-dic-2026 desafío de la semana (sus condiciones quedan escritas en el partido del guardado) e imagen para compartir;
## 16-dic-2026 modo historia (el punto de partida queda escrito en el partido; los objetivos se evalúan al mostrarlos).
const SOLO_PRESENTACION: Array[String] = ["tutorial_progresivo", "desenlaces", "logros_carrera", "desafio_semanal", "compartir_final", "modo_historia"]


const VERSION_HUELLA := "1"  ## Súbela al cambiar `huella` o lo que entra en ella: invalida user://huella_datos.json.
const EXTRAS: Array[String] = ["cartas_reales.json", "cartas_curadas.json", "juego_eventos_reales.json", "geo/grafo_urbano.json", "sectra_planes.json", "campana_mazo.json", "campana_variantes.json", "debate_memoria.json", "oposicion_gobierno.json", "crisis_largas.json", "eventos_crisis.json", "indultos.json", "voz_ciudadana.json", "lineas_libres.json", "geo/demanda_santiago.json", "geo/calles_santiago.json", "red_metro.json", "dias_red.json", "imprevistos_obra.json", "estaciones_identidad.json", "vitrina_areas.json"]


static func clave_archivos(base: String = "res://data/") -> String:
	## SHA-256 nativo (milisegundos) de los archivos de los que sale `cargar_todo`: identifica una versión exacta de los datos.
	var partes: PackedStringArray = []
	for n in ARCHIVOS:
		partes.append(FileAccess.get_sha256("%s%s.json" % [base, n]))
	for n in EXTRAS:
		partes.append(FileAccess.get_sha256(base + n))
	partes.append(VERSION_HUELLA)  # si cambia cómo se calcula la huella, las cachés viejas dejan de valer
	return "\n".join(partes).sha256_text()


static func huella_rapida(d: Dictionary, cache: String = "user://huella_datos.json", base: String = "res://data/") -> String:
	## Igual que `huella(d)` para datos recién cargados, pero la primera vez la guarda junto a la clave de los archivos: los arranques
	## siguientes (misma versión de la app) se ahorran el cálculo, que en un teléfono modesto tarda ~2 s. No usar con datos modificados en memoria.
	var clave := clave_archivos(base)
	if FileAccess.file_exists(cache):
		var c: Variant = JSON.parse_string(FileAccess.get_file_as_string(cache))
		if c is Dictionary and str(c.get("clave", "")) == clave and c.get("huella") is String and String(c["huella"]).length() == 64:
			return String(c["huella"])
	var h := huella(d)
	var f := FileAccess.open(cache, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"clave": clave, "huella": h}))
	return h
