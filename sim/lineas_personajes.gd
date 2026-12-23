class_name LineasPersonajes
extends RefCounted
## Qué dice cada personaje (dueño, 14-dic-2026: sus textos deben cambiar con lo que hacen en el juego). Elige líneas de
## data/lineas_personajes.json según la situación (saludo, delegación, consulta, crisis, caja, leyes), el ánimo del personaje, su rasgo,
## su memoria de tus decisiones («Todavía recuerdo cuando vetó…») y su arco. Las líneas propias del elenco ampliado (lineas de
## data/elenco_ampliado.json) van primero. La elección es determinista (Huella.fnv32 de la semilla, la semana, el personaje y la situación):
## la misma semana dice lo mismo y cambia con las semanas. Solo lectura y solo texto: no cambia la partida. El resultado sirve tal cual a
## DialogoPersonaje.decir y a AvisoPersonaje.mostrar ({quien, rol, cargo, texto, emocion}; además «animo» con los 4 valores de la ficha).

const EMOCION := {"neutral": "neutral", "contento": "feliz", "molesto": "molesto", "preocupado": "preocupado"}


static func _l() -> Dictionary:
	return FichasPersonajes.lineas()


static func _elegir(lista: Array, clave: String) -> String:
	if lista.is_empty():
		return ""
	return String(lista[Huella.fnv32(clave) % lista.size()])


static func _llenar(t: String, f: Dictionary, vars: Dictionary) -> String:
	var r := t.replace("{nombre}", String(f.get("nombre", ""))).replace("{cargo}", String(f.get("cargo", ""))).replace("{cartera}", String(f.get("cargo", "")))
	for k in vars:
		r = r.replace("{%s}" % String(k), String(vars[k]))
	return TextoEs.contraer(r)


static func _clave(m: MotorTurno, id: String, que: String) -> String:
	return "%d:%d:%s:%s" % [m.estado.semilla, m.eventos.semana_abs(), id, que]


static func emocion_de(animo: String) -> String:
	## Emoción para PersonajePixel a partir del ánimo de la ficha («contento» → «feliz»; los demás igual).
	return String(EMOCION.get(animo, "neutral"))


static func rol_de(f: Dictionary) -> String:
	## Rol de PersonajePixel (su accesorio) según quién es: Hacienda, vocería, oposición, prensa, partido o ministro.
	if String(f.get("categoria", "")) == "hacienda":
		return "hacienda"
	match String(f.get("grupo", "")):
		"oposicion":
			return "oposicion"
		"prensa":
			return "redes"
		"partido":
			return "congreso"
		"asesores":
			return "asistente"
	return "ministro"


static func nombre_arco(tipo: String, es: bool = false) -> String:
	## Nombre corto del arco para los motivos («el escándalo», «la renuncia»…); `es`: del original en español (para el estado).
	return String((FichasPersonajes.lineas_es() if es else _l()).get("arcos", {}).get(tipo, {}).get("nombre", tipo))


static func texto_opcion(tipo: String, oid: String) -> String:
	## Texto de la carta de una opción de arco.
	return String(_l().get("arcos", {}).get(tipo, {}).get("opciones", {}).get(oid, oid))


const PROPIAS_SALUDO := {"neutral": ["saludo", "negociacion"], "contento": ["apoyo", "saludo"], "molesto": ["critica", "amenaza"], "preocupado": ["critica", "saludo"]}


static func _propias(f: Dictionary, situacion: String, animo: String) -> Array:
	## Líneas propias del elenco ampliado: «situacion_animo», luego «situacion»; para el saludo, además las claves del elenco por ánimo
	## (apoyo si está contento, crítica o amenaza si está molesto, negociación si está neutral).
	var ln: Variant = f.get("lineas", {})
	if not ln is Dictionary:
		return []
	var exacta: Variant = ln.get("%s_%s" % [situacion, animo])
	if exacta is Array and not (exacta as Array).is_empty():
		return exacta
	var res: Array = []
	if situacion == "saludo":
		for k in PROPIAS_SALUDO.get(animo, []):
			if ln.get(k) is Array:
				res.append_array(ln[k])
	if res.is_empty() and ln.get(situacion) is Array:
		res = ln[situacion]
	return res


static func texto(m: MotorTurno, id: String, situacion: String, vars: Dictionary = {}) -> String:
	## Línea del personaje para una situación (saludo, delegacion_bien, delegacion_mal, consulta, crisis, sin_caja, ley_aprobada,
	## ley_rechazada), según su ánimo. "" si no hay banco o el personaje no existe.
	var f := m.mod.profundidad.ficha(id)
	if f.is_empty():
		return ""
	var animo := String(f.get("animo", "neutral"))
	var lista := _propias(f, situacion, animo)
	if lista.is_empty() and situacion == "saludo" and String(f["tipo"]) != "ministro":
		lista = _l().get("grupos", {}).get(String(f["grupo"]), {}).get(animo, [])
	if lista.is_empty():
		lista = _l().get("situaciones", {}).get(situacion, {}).get(animo, [])
	return _llenar(_elegir(lista, _clave(m, id, situacion)), f, vars)


static func recuerdo(m: MotorTurno, id: String) -> String:
	## Línea de memoria: el personaje menciona una decisión tuya que recuerda (la más reciente que va con su ánimo). "" si no recuerda nada.
	var f := m.mod.profundidad.ficha(id)
	var mem: Array = f.get("memoria", [])
	if mem.is_empty():
		return ""
	var hechos: Dictionary = m.mod.profundidad.cfg()["hechos"]
	var animo := String(f.get("animo", "neutral"))
	var quiere := -1 if animo == "molesto" else (1 if animo == "contento" else 0)
	var menores: Array = m.mod.profundidad.cfg()["memoria"]["menores"]
	var elegido: Dictionary = mem[mem.size() - 1]
	for i in range(mem.size() - 1, -1, -1):  # lo más reciente que va con su ánimo; sin ánimo marcado, lo más reciente que no sea cotidiano
		var v := int(hechos.get(String(mem[i]["tipo"]), {}).get("valencia", 0))
		if (quiere != 0 and v == quiere) or (quiere == 0 and not menores.has(String(mem[i]["tipo"]))):
			elegido = mem[i]
			break
	var lista: Array = _l().get("memoria", {}).get(String(elegido["tipo"]), [])
	return _llenar(_elegir(lista, _clave(m, id, "mem:%s" % elegido["tipo"])), f, {"ref": String(elegido["ref"])})


static func rasgo(m: MotorTurno, id: String) -> String:
	## Frase que muestra el rasgo del personaje (leal, ambicioso, técnico, polémico, conciliador, filtrador).
	var f := m.mod.profundidad.ficha(id)
	return _llenar(_elegir(_l().get("rasgo", {}).get(String(f.get("rasgo", "")), []), _clave(m, id, "rasgo")), f, {})


static func linea(m: MotorTurno, id: String, situacion: String, vars: Dictionary = {}) -> Dictionary:
	## Línea lista para DialogoPersonaje/AvisoPersonaje: {quien, rol, cargo, texto, emocion, animo}. {} si no hay texto.
	return armar(m, id, texto(m, id, situacion, vars))


static func armar(m: MotorTurno, id: String, t: String) -> Dictionary:
	## Envuelve un texto dicho por el personaje `id` con su nombre, cargo, rol y emoción ({} si el texto está vacío).
	if t == "":
		return {}
	var f := m.mod.profundidad.ficha(id)
	var animo := String(f.get("animo", "neutral"))
	return {"quien": String(f.get("nombre", "")), "rol": rol_de(f), "cargo": String(f.get("cargo", "")), "texto": t,
		"emocion": emocion_de(animo), "animo": animo, "personaje": id}


static func charla(m: MotorTurno, id: String) -> Array:
	## Una o dos líneas de conversación: lo que recuerda de ti (si recuerda algo reciente) o su saludo según el ánimo; a veces, su rasgo.
	var res: Array = []
	var f := m.mod.profundidad.ficha(id)
	if f.is_empty():
		return res
	var mem: Array = f.get("memoria", [])
	var ventana := int(m.mod.profundidad.cfg()["memoria"]["recuerdo_semanas"])
	var reciente := not mem.is_empty() and m.eventos.semana_abs() - int(mem[mem.size() - 1]["semana"]) <= ventana
	var sit := "crisis" if m.estado.semanas_en_crisis > 0 and String(f.get("animo", "")) == "preocupado" else "saludo"
	res.append(armar(m, id, texto(m, id, sit)))
	if reciente:
		res.append(armar(m, id, recuerdo(m, id)))
	elif Huella.fnv32(_clave(m, id, "rasgo?")) % 2 == 0:
		res.append(armar(m, id, rasgo(m, id)))
	return res.filter(func(x: Dictionary) -> bool: return not x.is_empty())


static func evento_arco(m: MotorTurno, tipo: String, id: String) -> Dictionary:
	## Título y descripción del aviso de un arco, con la frase del personaje. {titulo, descripcion}.
	var f := m.mod.profundidad.ficha(id)
	var a: Dictionary = _l().get("arcos", {}).get(tipo, {})
	var a_es: Dictionary = FichasPersonajes.lineas_es().get("arcos", {}).get(tipo, {})
	var k := _clave(m, id, "arco:" + tipo)
	var suf := "_otro" if String(f.get("tipo", "")) == "otro" and a.has("titulo_otro") else ""
	var tit := _llenar(_elegir(a.get("titulo" + suf, []), k), f, {})
	var tit_es := _llenar(_elegir(a_es.get("titulo" + suf, []), k), f, {})  # para el estado (MotorRedes.foto): no cambia con el idioma
	var desc := _llenar(_elegir(a.get("descripcion" + suf, []), k + "d"), f, {})
	var dicho := _llenar(_elegir(a.get("linea", []), k + "l"), f, {})
	if tit == "":
		tit = "%s: %s" % [String(f.get("nombre", id)), tipo]
	if tit_es == "":
		tit_es = "%s: %s" % [String(f.get("nombre", id)), tipo]
	if dicho != "":
		desc = "%s «%s»" % [desc, dicho]
	return {"titulo": tit, "titulo_es": tit_es, "descripcion": desc.strip_edges()}


const ANIMO_TEXTO := {"neutral": "en calma", "contento": "con buen ánimo", "molesto": "con molestia", "preocupado": "con preocupación"}
const RASGO_TEXTO := {"leal": "leal", "ambicioso": "ambición", "tecnico": "técnica", "polemico": "polémica", "conciliador": "conciliación", "filtrador": "filtraciones"}


static func resumen_ficha(m: MotorTurno, id: String) -> String:
	## Ficha en una línea: «Lealtad 62 · Ambición 40 · Competencia 71 · Rasgo: técnica · con molestia» (sin género).
	var f := m.mod.profundidad.ficha(id)
	if f.is_empty():
		return ""
	return "Lealtad %d · Ambición %d · Competencia %d · Rasgo: %s · %s" % [roundi(float(f["lealtad"])), roundi(float(f["ambicion"])),
		roundi(float(f["competencia"])), String(RASGO_TEXTO.get(String(f["rasgo"]), f["rasgo"])), String(ANIMO_TEXTO.get(String(f["animo"]), ""))]


static func de_area(m: MotorTurno, area: String) -> Array:
	## Lo que agregan los personajes a una charla del Despacho: en Gabinete, hasta dos ministros con algo que decir (su ánimo o un
	## recuerdo); en Hacienda, el ministro del área según su ánimo y la caja. [] si la profundidad de personajes está apagada.
	var res: Array = []
	if not m.mod.profundidad.activo() or m.estado.etapa != "gobierno":
		return res
	match area:
		"gabinete":
			for id in m.mod.profundidad.destacados(2):
				res.append_array(charla(m, id))
		"hacienda":
			var t := m.gabinete.titular("hacienda")
			if t != "":
				var bajo := m.estado.ind("fiscal") < float(m.catalogo_leyes["dinamica"]["fiscal_critico"])
				var l := linea(m, t, "sin_caja" if bajo else "saludo")
				if not l.is_empty():
					res.append(l)
	return res
