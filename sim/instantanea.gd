class_name Instantanea
extends RefCounted
## Instantánea de una partida: una CACHÉ de carga, no la fuente de verdad. La partida sigue siendo semilla + partido + historial de entradas
## (el guardado por eventos); la instantánea solo evita volver a simular todo el historial al continuar (~170 ms de un mandato completo, varias veces
## más en un teléfono). Se valida contra el guardado (SHA-256 de su archivo) y contra la versión de los datos; ante cualquier diferencia se ignora y se
## reproduce el historial. `test_instantanea` comprueba que restaurar y reproducir dan el mismo estado y siguen igual de ahí en adelante.

const MAX_CRUDO := 64 << 20  # tope del tamaño declarado en la cabecera (una instantánea real pesa ~1 MB sin comprimir): una cabecera dañada no pide gigas de memoria
const VERSION := 3  # 3 (26-dic-2026): guarda la cola de avisos de Nombramientos (una instantánea v2 se ignora y se reproduce el historial). subir si cambia el SIGNIFICADO de algún campo del estado (si solo se añaden o quitan campos, el esquema lo detecta solo)


static func esquema() -> Dictionary:
	## Nombre y tipo de cada variable de EstadoSimulacion tal como la arma el juego ahora: una instantánea de una versión con otros campos no se usa.
	var e := EstadoSimulacion.new()
	var res := {}
	for pr in e.get_property_list():
		if int(pr["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			res[String(pr["name"])] = _clase(e.get(pr["name"]))
	return res


static func _clase(v: Variant) -> int:
	var t := typeof(v)
	return TYPE_FLOAT if t == TYPE_INT else t  # enteros y decimales se aceptan indistintamente


static func tomar(motor: MotorTurno, huella_datos: String, sha_guardado: String) -> PackedByteArray:
	## Estado completo del motor serializado y comprimido (~50 KB). Solo lee; no cambia la partida.
	var props := {}
	for pr in motor.estado.get_property_list():
		if int(pr["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			props[pr["name"]] = motor.estado.get(pr["name"])
	var d := {"v": VERSION, "huella_datos": huella_datos, "sha_guardado": sha_guardado, "estado": props,
			"rng_seed": motor.rng.seed, "rng_state": motor.rng.state, "ultimos_eventos": motor.ultimos_eventos, "votaciones": motor.votaciones_semana,
			"director": motor.eventos.director.exportar_memoria(), "nom_eventos": motor.mod.nom.cola()}
	var crudo := var_to_bytes(d)
	var res := PackedByteArray()
	res.resize(4)
	res.encode_u32(0, crudo.size())
	res.append_array(crudo.compress(FileAccess.COMPRESSION_ZSTD))
	return res


static func leer(bytes: PackedByteArray) -> Dictionary:
	## Instantánea decodificada, o {} si está vacía o dañada.
	if bytes.size() < 8:
		return {}
	var n := int(bytes.decode_u32(0))
	if n <= 0 or n > MAX_CRUDO:
		return {}
	var crudo := bytes.slice(4).decompress(n, FileAccess.COMPRESSION_ZSTD)
	if crudo.size() != n:
		return {}
	var d: Variant = bytes_to_var(crudo)
	if not (d is Dictionary):
		return {}
	var v: Variant = d.get("v", null)  # solo un número entero igual a la versión (ni Array, ni nulo, ni true)
	return d if (v is int and int(v) == VERSION) else {}


const CLAVES := ["estado", "rng_seed", "rng_state", "ultimos_eventos", "votaciones", "director", "nom_eventos"]


static func es_completa(d: Dictionary) -> bool:
	## Estructura mínima para restaurar (una instantánea con huella y SHA válidos pero sin sus partes se ignora en vez de fallar).
	for k in CLAVES:
		if not d.has(k):
			return false
	if not (d["estado"] is Dictionary) or not (d["ultimos_eventos"] is Array) or not (d["votaciones"] is Array) or not (d["nom_eventos"] is Array):
		return false
	if not (d["rng_seed"] is int) or not (d["rng_state"] is int):
		return false
	var e: Dictionary = d["estado"]
	var actual := esquema()
	if e.size() != actual.size():
		return false
	for k in actual.keys():  # mismos campos y del mismo tipo que los del estado de esta versión del juego
		if not e.has(k) or _clase(e[k]) != int(actual[k]):
			return false
	if not (d["director"] is Dictionary) or not (d["director"].get("ult_fam") is Dictionary) or not (d["director"].get("dec_sem") is Dictionary) or not (d["director"].get("ult_dec") is int) or not (d["director"].get("ultima") is int) or not (d["director"].get("n_visto") is int):
		return false
	return (e["indicadores"] is Dictionary) and not (e["indicadores"] as Dictionary).is_empty() and (e["mano"] is Array) and (e["mazo"] is Array) and (e["entradas"] is Array) and e["etapa"] is String


static func vale_para(d: Dictionary, huella_datos: String, sha_guardado: String) -> bool:
	## true si la instantánea es completa y coincide con la huella de datos y el SHA del guardado actuales.
	if d.is_empty() or not (d.get("huella_datos") is String) or not (d.get("sha_guardado") is String):
		return false  # tipos inesperados: ni se comparan
	return es_completa(d) and d["huella_datos"] == huella_datos and d["sha_guardado"] == sha_guardado and sha_guardado != ""


static func restaurar(datos: Dictionary, semilla: int, d: Dictionary) -> MotorTurno:
	## Mismo motor que daría reproducir el historial, sin simularlo.
	var props: Dictionary = d["estado"]
	var partido_inst: Variant = props.get("partido")
	if partido_inst is Dictionary:
		datos = DatosAntes.para(datos, partido_inst)
	var esc: Variant = EscenarioEventos.para_partido((partido_inst as Dictionary).get("escenario"), partido_inst, datos["leyes"]) if partido_inst is Dictionary else null
	var motor := Partida.armar(datos, semilla, false, esc)  # escenario (§FD) del guardado, con los días de la partida corta como en Partida.crear
	var estado := motor.estado
	for nombre in props.keys():
		var actual: Variant = estado.get(nombre)
		if actual is Array and (actual as Array).is_typed():
			(actual as Array).assign(props[nombre])
		else:
			estado.set(nombre, props[nombre])
	motor.rng.seed = int(d["rng_seed"])
	motor.rng.state = int(d["rng_state"])
	motor.ultimos_eventos.assign(d["ultimos_eventos"])
	motor.votaciones_semana.assign(d["votaciones"])
	motor.eventos.director.importar_memoria(d["director"])  # el historial del director se guarda tal cual: inferirlo del máximo de semanas no coincide con el vivo
	motor.eventos._indice()
	motor.mod.nom.recuperar_cola(d["nom_eventos"])  # 26-dic-2026: un reclamo ante el Tribunal Ambiental abierto en la semana en curso se perdía al continuar
	ReglasGuardado.catalogo(motor)
	EntrevistasGabinete.reinyectar(motor)  # figuras del elenco nombradas ministras: el catálogo del motor no va en la instantánea
	return motor
