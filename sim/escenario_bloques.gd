class_name EscenarioBloques
extends RefCounted
## Bloques que votan unidos (R2-editor, 23-dic-2026; evaluación de escenarios: «alias_bloque no se lee en ninguna parte de sim/»).
## Un escenario que escribe el mismo `alias_bloque` a dos o más partidos (en `partidos.cambiar` o `partidos.agregar`) declara un bloque:
## si uno de sus partidos está en tu coalición (o es el tuyo), TODO el bloque vota contigo en el Congreso, y vota con el ánimo del más
## descontento de los que están en tu coalición. Así un bloque grande es un premio, pero un socio enojado arrastra a los demás.
## Solo vale en los escenarios que no son de las épocas (id con el prefijo «ep_»: tienen su propio Congreso, docs/EPOCAS.md); sin escenario, o sin
## bloques declarados, la partida es idéntica (el catálogo no trae la marca y MotorCoalicion usa su cálculo de siempre). Sin azar.

const CAMPO := "bloque_unido"  # marca que Escenario._catalogo pone en la copia de cada partido de un bloque declarado


static func marcar(final: Array, e: Dictionary) -> void:
	## Marca con CAMPO los partidos de `final` (copias) cuyo bloque declaró el escenario `e` y que tienen al menos un compañero.
	if Escenario._s(e.get("id")).begins_with(Epoca.PREFIJO):  # por el id, sin leer data/epocas: el replay sin los paquetes da lo mismo
		return
	var ps: Variant = e.get("partidos", {})
	if not (ps is Dictionary):
		return
	var declarados := {}
	var entradas: Array = ((ps as Dictionary).get("cambiar", {}) as Dictionary).values() if (ps as Dictionary).get("cambiar") is Dictionary else []
	if (ps as Dictionary).get("agregar") is Array:
		entradas.append_array((ps as Dictionary)["agregar"])
	for c in entradas:
		if c is Dictionary and (c as Dictionary).get("alias_bloque") is String:
			declarados[String(c["alias_bloque"])] = true
	var cuenta := {}
	for p in final:
		var b := String(p.get("alias_bloque", ""))
		if declarados.has(b):
			cuenta[b] = int(cuenta.get(b, 0)) + 1
	for p in final:
		var b := String(p.get("alias_bloque", ""))
		if int(cuenta.get(b, 0)) >= 2:
			p[CAMPO] = b


static func hay(partidos: Variant) -> bool:
	## true si algún partido del catálogo (lista o diccionario id -> partido) pertenece a un bloque declarado.
	var lista: Array = (partidos as Dictionary).values() if partidos is Dictionary else (partidos as Array) if partidos is Array else []
	return lista.any(func(p: Variant) -> bool: return p is Dictionary and String((p as Dictionary).get(CAMPO, "")) != "")


static func bloques(partidos: Array) -> Dictionary:
	## alias -> [siglas] de los bloques declarados (para el editor y la ficha), en el orden del catálogo.
	var out := {}
	for p in partidos:
		var b := String(p.get(CAMPO, ""))
		if b != "":
			var l: Array = out.get(b, [])
			l.append(String(p.get("sigla", "")))
			out[b] = l
	return out


static func factores(partidos: Dictionary, coalicion: Dictionary, pacto: Array) -> Dictionary:
	## id -> fracción (0 a 1) de sus escaños que vota con el gobierno. Los aliados votan según su satisfacción, como siempre; los de un
	## bloque declarado, con la satisfacción más baja de los miembros del bloque que están en tu coalición, y los miembros del bloque que no
	## están en ella votan igual que ellos. Tu partido y los del pacto no se cuentan (sus escaños ya son propios), pero su ánimo sí pesa en el bloque.
	var del_bloque := {}
	for id in coalicion.keys():
		var b := String((partidos.get(id, {}) as Dictionary).get(CAMPO, ""))
		if b != "":
			var s := float(coalicion[id]["satisfaccion"]) / 100.0
			del_bloque[b] = minf(float(del_bloque.get(b, s)), s)
	var f := {}
	for id in coalicion.keys():
		if bool(coalicion[id].get("propio", false)) or pacto.has(id):
			continue
		var b := String((partidos.get(id, {}) as Dictionary).get(CAMPO, ""))
		f[id] = float(del_bloque[b]) if b != "" else float(coalicion[id]["satisfaccion"]) / 100.0
	for id in partidos.keys():
		var b := String((partidos[id] as Dictionary).get(CAMPO, ""))
		if b != "" and del_bloque.has(b) and not coalicion.has(id) and not pacto.has(id):
			f[id] = float(del_bloque[b])
	return f
