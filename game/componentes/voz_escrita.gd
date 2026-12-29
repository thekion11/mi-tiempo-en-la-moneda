class_name VozEscrita
extends RefCounted
## Compositor de líneas con la voz de cada personaje (dueño, 15-dic-2026: «los diálogos son muy básicos y con solo una voz, ¿dónde quedan
## las personalidades y las voces de cada uno?»). Toma la situación (saludo, consulta, crisis, sin_caja, delegación, ley aprobada o
## rechazada, respuesta a la charla), el ánimo del personaje, su memoria y los hechos de la partida (la ley que vetaste, la región en
## crisis, la aprobación, la caja, las semanas de crisis) y arma la línea con su perfil (VozPerfiles): un núcleo de su registro, y según su
## largo y su humor, una apertura propia, una frase con un hecho concreto, una metáfora de su oficio o su origen, y un cierre propio o de su
## ánimo. Dos personajes no dicen lo mismo en la misma situación (piezas propias y núcleos recién usados evitados) y nadie repite su
## línea dos veces seguidas (volver a mostrar la misma línea, al redibujar, da el mismo texto). Quien tiene frases típicas en su ficha
## (VozPerfiles.muletilla) las suelta de vez en cuando, al empezar o al cerrar, y esa pieza no se recorta. Máximo LARGO_MAX caracteres. Se compone al abrir el diálogo, nunca en la simulación. Solo presentación.

const LARGO_MAX := 260
const LARGO_COMODO := 215  # con más, el globo pasa de siete renglones en el teléfono: las piezas de adorno se recortan antes
const RECIENTES_MAX := 24
const MEMO_MAX := 256
const DICHAS_MAX := 160
const INTENTOS := 8
const SITUACIONES: Array[String] = ["saludo", "consulta", "crisis", "sin_caja", "delegacion_bien", "delegacion_mal", "ley_aprobada", "ley_rechazada",
	"resp_reconocer", "resp_exigir", "resp_escuchar"]
const CON_CONTEXTO: Array[String] = ["saludo", "consulta", "crisis", "sin_caja"]
const RECUERDOS_CON_TITULO: Array[String] = ["veto", "ley_aprobada", "ley_rechazada", "promulgo"]  # su «ref» es el título de una ley
const PIEZAS_MAX := {"corto": 2, "medio": 3, "largo": 4}  # piezas por línea, contando el núcleo
const PROB := {"corto": [35, 25, 20, 25], "medio": [45, 60, 30, 35], "largo": [55, 75, 40, 50]}  # % apertura, contexto, color, cierre

static var _ultimo: Dictionary = {}  # id -> última línea dicha (no repetir dos veces seguidas)
static var _recientes: Array[String] = []  # núcleos usados hace poco por cualquiera (dos personajes no los comparten)
static var _dichas: Dictionary = {}  # líneas dichas hace poco -> quién (otro personaje no la repite)
static var _dichas_orden: Array[String] = []
static var _memo: Dictionary = {}  # misma línea pedida otra vez (mismo personaje, situación, ánimo, clave y hechos) -> el mismo texto


static func olvidar() -> void:
	## Vacía la memoria de líneas recientes (pruebas, partida nueva).
	_ultimo.clear()
	_recientes.clear()
	_memo.clear()
	_dichas.clear()
	_dichas_orden.clear()
	VozPerfiles.olvidar_vistas()


static func _banco(p: Dictionary, situacion: String, animo: String) -> Array:
	var d := VozPerfiles.datos()
	if String(p.get("trato", "usted")) == "tu":
		var tu: Array = d.get("tuteo", {}).get(situacion, {}).get(animo, [])
		if not tu.is_empty():
			return tu
	var l: Array = d.get("nucleos", {}).get(situacion, {}).get(animo, {}).get(String(p.get("registro", "semiformal")), [])
	if l.is_empty():  # situación sin núcleos propios: el banco general de data/lineas_personajes.json
		l = FichasPersonajes.lineas().get("situaciones", {}).get(situacion, {}).get(animo, [])
	return l


static func _pieza(lista: Array, h: int) -> String:
	return "" if lista.is_empty() else String(lista[h % lista.size()])


static func _fresca(lista: Array, h: int) -> String:
	## Pieza de un banco compartido (hechos, oficios, humor) que nadie usó hace poco; la anota como usada.
	var t := _elegir_nucleo(lista, h, "")
	_recordar(t)
	return t


static func _llenar(t: String, p: Dictionary, ctx: Dictionary, h: int) -> String:
	var temas: Array = p.get("temas", [])
	var r := t.replace("{tema}", _pieza(temas, h >> 3) if not temas.is_empty() else Idioma.t("lo nuestro")).replace("{casa}", String(p.get("casa", Idioma.t("mi equipo"))))
	r = r.replace("{origen}", String(p.get("origen", "")))
	for k in ctx:
		if ctx[k] is String or ctx[k] is int or ctx[k] is float:
			r = r.replace("{%s}" % String(k), str(ctx[k]))
	r = r.replace(" de el ", " del ").replace(" a el ", " al ").replace("De el ", "Del ")  # «lo de el precio» → «lo del precio»
	return _mayusculas(r)


static func _mayusculas(r: String) -> String:
	## Mayúscula al empezar y tras cada punto («… en crisis. la Cancillería…» → «La Cancillería»).
	if r == "":
		return r
	r = r.left(1).to_upper() + r.substr(1)
	var i := r.find(". ")
	while i >= 0 and i + 2 < r.length():
		var c := r.substr(i + 2, 1)
		if c != c.to_upper():
			r = r.left(i + 2) + c.to_upper() + r.substr(i + 3)
		i = r.find(". ", i + 2)
	return r


static func _contexto(p: Dictionary, situacion: String, animo: String, ctx: Dictionary, h: int) -> String:
	## Frase con un hecho concreto de la partida, en el registro del personaje ("" si no hay hecho que calce).
	var c: Dictionary = VozPerfiles.datos().get("contexto", {})
	var reg := String(p.get("registro", "semiformal"))
	var cand: Array[String] = []
	var mem := String(ctx.get("mem_tipo", "mem_neg"))
	if ctx.has("ref") and situacion in ["saludo", "consulta"] and not (animo == "contento" and mem != "mem_pos") and not (animo == "molesto" and mem == "mem_pos"):
		cand.append(mem)  # un recuerdo que va con su ánimo (contento no saca un veto; molesto no agradece)
	if int(ctx.get("region_aprob", 100)) < 35:
		cand.append("region")
	if int(ctx.get("semanas", 0)) > 0 and situacion != "crisis":
		cand.append("crisis")
	if bool(ctx.get("sin_caja", false)) and situacion != "sin_caja":
		cand.append("caja_baja")
	if ctx.has("aprobacion"):
		var a := int(ctx["aprobacion"])
		cand.append("encuesta_baja" if a < 40 else ("encuesta_alta" if a >= 55 else "encuesta_media"))
	if int(ctx.get("fiscal", 0)) >= 80:
		cand.append("caja_alta")
	if cand.is_empty():
		return ""
	var tipo := cand[(h >> 5) % mini(2, cand.size())]  # uno de los dos hechos más relevantes
	return _llenar(_fresca(c.get(tipo, {}).get(reg, []), h >> 9), p, ctx, h)


static func _color(p: Dictionary, animo: String, h: int) -> String:
	## Metáfora de su oficio, una broma de su humor o una frase de su origen.
	var d := VozPerfiles.datos()
	var opciones: Array[String] = []
	if String(p.get("oficio", "")) != "":
		opciones.append(_elegir_nucleo(d.get("oficios", {}).get(String(p["oficio"]), []), h >> 11, ""))
	if animo != "preocupado" and not (animo == "molesto" and String(p.get("molesto", "")) == "frio"):
		opciones.append(_elegir_nucleo(d.get("humor", {}).get(String(p.get("humor", "")), []), h >> 15, ""))
	if String(p.get("origen", "")) != "":
		opciones.append(_llenar(_pieza(d.get("generador", {}).get("origen", []), h >> 17), p, {}, h))
	opciones = opciones.filter(func(x: String) -> bool: return x != "")
	var t := "" if opciones.is_empty() else opciones[(h >> 19) % opciones.size()]
	_recordar(t)
	return t


static func _cierre(p: Dictionary, animo: String, h: int, es_resp := false) -> String:
	var est: Dictionary = VozPerfiles.datos().get("estilo_animo", {})
	if (animo == "molesto" or animo == "contento") and not es_resp:  # tras tu respuesta, solo su cierre propio (no un «¡así no se puede!»)
		var clave := String(p.get(animo, ""))
		var l: Array = est.get(animo, {}).get(clave, [])
		if not l.is_empty() and (h >> 21) % 2 == 0:
			return _pieza(l, h >> 23)
	return _pieza(p.get("cierres", []), h >> 25)


static func _elegir_nucleo(lista: Array, h: int, prohibido: String) -> String:
	## Núcleo según el hash, saltando los usados hace poco por otros y la línea anterior del mismo personaje.
	if lista.is_empty():
		return ""
	for i in range(lista.size()):
		var t := String(lista[(h + i) % lista.size()])
		if not _recientes.has(t) and t != prohibido:
			return t
	return String(lista[h % lista.size()])


static func componer(id: String, situacion: String, animo: String, ctx: Dictionary = {}, clave: String = "", propias: Array = []) -> String:
	## Línea de `id` en su voz. `ctx`: hechos ({aprobacion, fiscal, sin_caja, semanas, region, region_aprob, ref, mem_tipo}) y marcas
	## ({carta}, {ley}). `propias`: núcleos escritos para ese personaje (los del elenco ampliado), que van antes que los del registro.
	## Nunca repite la línea anterior del mismo personaje. "" si no hay banco para la situación.
	var memo := "%s|%s|%s|%s|%d" % [id, situacion, animo, clave, ctx.hash()]
	if _memo.has(memo):  # la misma línea vuelta a mostrar (la interfaz se redibuja): no es una línea nueva
		return _memo[memo]
	var p := VozPerfiles.perfil(id)
	var banco: Array = propias if not propias.is_empty() else _banco(p, situacion, animo)
	var previa := String(_ultimo.get(id, ""))
	var mul := VozPerfiles.muletilla(p, Huella.fnv32("mul|%s|%s|%s" % [id, situacion, clave]))  # una línea nueva: cuenta para sus frases típicas
	var res := ""
	for intento in range(INTENTOS):
		var h := Huella.fnv32("%s|%s|%s|%s|%d" % [id, situacion, animo, clave, intento])
		var nucleo := _elegir_nucleo(banco, h, "")
		res = _armar(p, situacion, animo, ctx, h, _llenar(nucleo, p, ctx, h), intento >= 2, mul)
		if res != previa and String(_dichas.get(res, id)) == id:  # ni su línea anterior ni una que otro dijo hace poco
			_recordar(nucleo)
			break
	if not mul.is_empty() and res.contains(String(mul["texto"])):  # solo cuenta si la frase típica quedó de verdad en la línea
		VozPerfiles.muletilla_dicha(p)
	_ultimo[id] = res
	_dichas[res] = id
	_dichas_orden.append(res)
	if _dichas_orden.size() > DICHAS_MAX:
		_dichas.erase(_dichas_orden.pop_front())
	if _memo.size() > MEMO_MAX:
		_memo.clear()
	_memo[memo] = res
	return res


static func _recordar(nucleo: String) -> void:
	if nucleo == "":
		return
	_recientes.append(nucleo)
	if _recientes.size() > RECIENTES_MAX:
		_recientes.remove_at(0)


static func _armar(p: Dictionary, situacion: String, animo: String, ctx: Dictionary, h: int, nucleo: String, propia := false, mul: Dictionary = {}) -> String:
	## `propia`: la línea lleva sí o sí una pieza del personaje (su apertura o su cierre), para no coincidir con la de otro. `mul`: su
	## frase típica ({texto, al_inicio}), que ocupa la apertura o el cierre y no se recorta.
	if nucleo == "":
		return ""
	var largo := String(p.get("largo", "medio"))
	var pr: Array = PROB.get(largo, PROB["medio"])
	var es_resp := situacion.begins_with("resp_")
	var frio := animo == "molesto" and String(p.get("molesto", "")) == "frio"
	var apertura := ""
	if not es_resp and not frio and h % 100 < int(pr[0]) and not _saluda(nucleo):
		apertura = _pieza(p.get("aperturas", []), h >> 2)
		if apertura.get_slice(" ", 0).trim_suffix(".").trim_suffix(",") == nucleo.get_slice(" ", 0).trim_suffix(".").trim_suffix(","):
			apertura = ""  # «Mire.» antes de «Mire, la semana…»: sobra
	var ctx_txt := ""
	if situacion in CON_CONTEXTO and not bool(ctx.get("sin_contexto", false)) and (h >> 6) % 100 < int(pr[1]):
		ctx_txt = _contexto(p, situacion, animo, ctx, h)
	var color := ""
	if not es_resp and (h >> 10) % 100 < int(pr[2]):
		color = _color(p, animo, h)
	var cierre := ""
	if (h >> 14) % 100 < int(pr[3]) or (animo == "molesto" and not frio and (h >> 14) % 100 < 60):
		cierre = _cierre(p, animo, h, es_resp)
	if propia and apertura == "" and cierre == "":
		cierre = _pieza(p.get("cierres", []), h >> 25) if (es_resp or (h >> 3) % 2 == 0 or _saluda(nucleo)) else ""
		apertura = _pieza(p.get("aperturas", []), h >> 2) if cierre == "" else ""
	if propia and es_resp and apertura == "" and not frio:  # respuestas: núcleos y cierres cortos compartidos; su apertura la hace suya
		apertura = _pieza(p.get("aperturas", []), h >> 2)
	var fija := -1
	if not mul.is_empty() and not (bool(mul["al_inicio"]) and _saluda(nucleo)):  # una frase de inicio no va al final: si el núcleo saluda, esta línea no la lleva
		fija = 0 if bool(mul["al_inicio"]) else 4
		if fija == 0:
			apertura = String(mul["texto"])
		else:
			cierre = String(mul["texto"])
	var piezas: Array[String] = [apertura, nucleo, ctx_txt, color, cierre]
	var tope := int(PIEZAS_MAX.get(largo, 3))
	for quitar in ([3, 2, 4, 0] if propia else [3, 4, 0, 2]):  # sobran piezas o caracteres: primero el color, luego el cierre, la apertura y el contexto
		if _contar(piezas) <= tope and _unir(piezas).length() <= LARGO_COMODO:
			break
		if quitar != fija:
			piezas[quitar] = ""
	var t := _unir(piezas)
	return t if t.length() <= LARGO_MAX else nucleo.left(LARGO_MAX)  # solo si el núcleo mismo es enorme


const SALUDOS: Array[String] = ["Buenos días", "Buenas", "¡Buenas", "Hola", "¡Hola", "Qué gusto", "¡Qué gusto",  # i18n: no
	"Good morning", "Good afternoon", "Morning", "Hello", "Hi,", "Hi ", "Hey", "Great to", "Good to"]  # i18n: no


static func _saluda(t: String) -> bool:
	## ¿El núcleo empieza saludando? (la apertura va después del saludo, así que se omite).
	for s in SALUDOS:
		if t.begins_with(s):
			return true
	return false


static func _contar(piezas: Array[String]) -> int:
	return piezas.filter(func(x: String) -> bool: return x != "").size()


static func _unir(piezas: Array[String]) -> String:
	var hay := piezas.filter(func(x: String) -> bool: return x != "")
	var vistas := {}
	var out: Array[String] = []
	for x in hay:
		if not vistas.has(x):  # una pieza que ya dijo (p. ej. su cierre repite la metáfora de su oficio) no se repite
			vistas[x] = true
			out.append(x)
	return " ".join(out)


# --- con la partida -----------------------------------------------------------------------------------------------------

static func contexto(m: MotorTurno, id: String) -> Dictionary:
	## Hechos de la partida para la línea de `id`: aprobación, caja (y si está bajo la zona crítica), semanas de crisis, la región con
	## menor aprobación y su cifra, y lo último que el personaje recuerda de ti (ref y su signo). Se arma al hablar, no cada semana.
	var e := m.estado
	var ctx := {"aprobacion": roundi(e.ind("aprobacion")), "fiscal": roundi(e.ind("fiscal")), "semanas": e.semanas_en_crisis,
		"sin_caja": e.ind("fiscal") < float(m.catalogo_leyes.get("dinamica", {}).get("fiscal_critico", 30.0))}
	var peor := ""
	var minimo := 101.0
	for r in m.regiones.catalogo:
		var a := m.regiones.aprobacion_de(e, String(r["id"]))
		if a < minimo:
			minimo = a
			peor = String(r.get("nombre", r["id"]))
	if peor != "":
		ctx["region"] = peor
		ctx["region_aprob"] = roundi(minimo)
	if m.mod.profundidad.activo():
		var mem: Array = m.mod.profundidad.memoria(id)
		var cfg: Dictionary = m.mod.profundidad.cfg()
		if not mem.is_empty() and m.eventos.semana_abs() - int(mem[mem.size() - 1]["semana"]) <= int(cfg["memoria"]["recuerdo_semanas"]):
			var ult: Dictionary = mem[mem.size() - 1]
			var tipo := String(ult["tipo"])
			if String(ult.get("ref", "")) != "" and RECUERDOS_CON_TITULO.has(tipo):
				ctx["ref"] = Idioma.t(String(ult["ref"]))  # el título de la ley en el idioma de la interfaz
				var val := int(cfg["hechos"].get(tipo, {}).get("valencia", 0))
				ctx["mem_tipo"] = "mem_veto" if tipo == "veto" else ("mem_pos" if val > 0 else "mem_neg")
	return ctx


static func _animo(m: MotorTurno, id: String) -> String:
	return m.mod.profundidad.animo(id) if m.mod.profundidad.activo() and not FichasPersonajes.base(m, id).is_empty() else "neutral"


static func _propias_elenco(m: MotorTurno, id: String, situacion: String, animo: String) -> Array:
	## Líneas escritas para un personaje del elenco ampliado (data/elenco_ampliado.json › lineas), como en LineasPersonajes.
	if situacion != "saludo" and situacion != "consulta":
		return []
	var f := FichasPersonajes.base(m, id)
	var ln: Variant = f.get("lineas", {})
	if not ln is Dictionary or (ln as Dictionary).is_empty():
		return []
	var res: Array = []
	for k in LineasPersonajes.PROPIAS_SALUDO.get(animo, []):
		if ln.get(k) is Array:
			res.append_array(ln[k])
	return res


static func decir(m: MotorTurno, id: String, situacion: String, vars: Dictionary = {}) -> String:
	## Texto que dice `id` en esa situación, con su ánimo de hoy, su memoria y los hechos de la partida. `vars`: {carta}, {ley}, y
	## opcionalmente «animo» o «sin_contexto». "" si la situación no tiene banco.
	var animo := String(vars.get("animo", _animo(m, id)))
	if VozPerfiles.datos_de(id).is_empty():  # personaje de un módulo nuevo: su voz sale de su ficha
		var f := FichasPersonajes.base(m, id)
		VozPerfiles.registrar({"id": id, "nombre": f.get("nombre", ""), "cargo": f.get("cargo", ""), "grupo": f.get("grupo", ""), "rasgo": f.get("rasgo_texto", ""),
			"voz": f.get("voz", {})})  # su ficha de habla, si la trae
	var ctx := contexto(m, id)
	ctx.merge(vars, true)
	var clave := "%d:%d" % [m.estado.semilla, m.eventos.semana_abs()]
	return componer(id, situacion, animo, ctx, clave, _propias_elenco(m, id, situacion, animo))


static func linea(m: MotorTurno, id: String, situacion: String, vars: Dictionary = {}) -> Dictionary:
	## Línea lista para DialogoPersonaje o AvisoPersonaje ({quien, rol, cargo, texto, emocion, animo, personaje}). {} si no hay texto.
	return LineasPersonajes.armar(m, id, decir(m, id, situacion, vars))


static func recuerdo(m: MotorTurno, id: String) -> String:
	## Lo que el personaje recuerda de ti, en su registro ("" si no recuerda nada reciente).
	var ctx := contexto(m, id)
	if not ctx.has("ref"):
		return ""
	var p := VozPerfiles.perfil(id)
	var l: Array = VozPerfiles.datos().get("contexto", {}).get(String(ctx["mem_tipo"]), {}).get(String(p["registro"]), [])
	return _llenar(_pieza(l, Huella.fnv32("mem:%s:%s" % [id, ctx["ref"]])), p, ctx, 0)


static func charla(m: MotorTurno, id: String) -> Array:
	## Una o dos líneas de conversación: su saludo (o su línea de crisis si la crisis le preocupa) y, si recuerda algo tuyo reciente, ese
	## recuerdo en su voz. Formato de LineasPersonajes.charla.
	var res: Array = []
	if FichasPersonajes.base(m, id).is_empty():
		return res
	var animo := _animo(m, id)
	var sit := "crisis" if m.estado.semanas_en_crisis > 0 and animo == "preocupado" else "saludo"
	var rec := recuerdo(m, id)
	res.append(LineasPersonajes.armar(m, id, decir(m, id, sit, {"sin_contexto": rec != ""})))
	if rec != "":
		res.append(LineasPersonajes.armar(m, id, rec))
	return res.filter(func(x: Dictionary) -> bool: return not x.is_empty())


static func respuestas(m: MotorTurno, id: String) -> Array:
	## Lo que puede responder el jugador tras oír a `id` ([{tono, texto, detalle}], 3 tonos), con el efecto en su relación de hoy.
	## [] si hoy ya hubo charla con respuesta o el personaje no tiene ficha.
	if not CharlaPersonajes.puede(m, id):
		return []
	var animo := _animo(m, id)
	var res: Array = []
	for tono in CharlaPersonajes.TONOS:
		var par: Array = VozPerfiles.datos().get("respuestas", {}).get(tono, {}).get(animo, ["", ""])
		var ef := CharlaPersonajes.efecto(m, id, tono)
		var rel := float(ef["relacion"])
		res.append({"tono": tono, "texto": String(par[0]), "detalle": Idioma.t("%s Relación %s%s.") % [String(par[1]), "+" if rel >= 0.0 else "−", Tema.dec(absf(rel), 1)]})
	return res


static func reaccion(m: MotorTurno, id: String, tono: String) -> Dictionary:
	## Lo que contesta `id` a tu respuesta (con su ánimo ya actualizado). Llamar después de CharlaPersonajes.responder.
	return linea(m, id, "resp_" + tono)


static func adornar(clave_voz: String, texto: String, semana: int) -> String:
	## Un texto informativo dicho con la voz de alguien (asistente, jefatura, Hacienda…): le antepone una de sus aperturas si cabe en
	## LARGO_MAX y si su largo de frase lo admite. El contenido no cambia.
	var p := VozPerfiles.perfil(clave_voz)
	var h := Huella.fnv32("%s|adorno|%d" % [clave_voz, semana])
	var prob := {"corto": 40, "medio": 55, "largo": 70}
	if h % 100 >= int(prob.get(String(p.get("largo", "medio")), 50)):
		return texto
	var a := _pieza(p.get("aperturas", []), h >> 3)
	return texto if a == "" or (a + " " + texto).length() > LARGO_MAX or texto.begins_with(a) else a + " " + texto


static func ultima_votacion(m: MotorTurno, semanas: int = 2) -> Dictionary:
	## La votación de ley más reciente de las últimas `semanas` ({carta, titulo, aprobada}); {} si no hubo. Recorre el registro desde el final.
	var reg := m.estado.registro_acciones
	var desde := m.estado.turno_actual - semanas
	for i in range(reg.size() - 1, maxi(-1, reg.size() - 400), -1):
		var a: Dictionary = reg[i]
		if int(a["turno"]) < desde:
			break
		if String(a["tipo"]) == "votacion" and String(a["etapa"]) == "gobierno":
			var cid := String(a["detalle"].get("carta", ""))
			return {"carta": cid, "titulo": String(m._cartas_por_id.get(cid, {}).get("titulo", cid)), "aprobada": bool(a["detalle"].get("aprobada", false))}
	return {}


static func de_area(m: MotorTurno, area: String) -> Array:
	## Lo que agregan los personajes a una charla del Despacho, cada uno con su voz: en Gabinete, hasta dos ministros con algo que decir;
	## en Hacienda, el ministro del área según la caja; en Congreso, el ministro de la Segpres sobre la última votación. [] fuera del gobierno.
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
				res.append(linea(m, t, "sin_caja" if m.estado.ind("fiscal") < float(m.catalogo_leyes["dinamica"]["fiscal_critico"]) else "saludo"))
		"congreso":
			var sp := m.gabinete.de_ministerio("min_segpres")
			var v := ultima_votacion(m)
			if sp != "" and not v.is_empty():
				res.append(linea(m, sp, "ley_aprobada" if bool(v["aprobada"]) else "ley_rechazada", {"ley": Idioma.t(String(v["titulo"]))}))
	return res.filter(func(x: Dictionary) -> bool: return not x.is_empty())
