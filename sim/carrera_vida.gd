class_name CarreraVida
extends RefCounted
## Modo «Carrera desde cero» (§R15, docs/DISENO_CARRERA_POLITICA.md; dueño, 22-dic-2026: «la idea de la carrera politica para que el jugador
## empiece realmente desde cero siendo un modo unico, empezar desde mayor de edad, sacar carreras, estudiar y de hay postular a cargos publicos
## o trabajar en el sector privado, generando una verdadera historia»). Vida civil desde los 18 años, un turno por semestre: estudios (carrera,
## institución, financiamiento y notas de 1,0 a 7,0), trabajo en el sector privado o público, militancia o independencia, foco del semestre y
## eventos de vida con decisión. La política (candidaturas, campaña, elección, cargo y salto a la presidencia) vive en CarreraPolitica.
## Determinista y sin nodos: misma semilla + mismas entradas = misma vida (CarreraGuardado.reproducir). El azar sale de Huella.fnv32 de la
## semilla, el semestre y una clave: no hay generador con estado. Cifras ilustrativas en data/carrera_vida.json; estado en `st`.

const VERSION := 1
const STATS := ["reputacion", "red", "bienestar", "apoyo_partido", "gestion"]
const ESCALA_AZAR := 4294967296.0  # 2^32: FNV-1a de 32 bits a [0, 1)

var cat: Dictionary = {}  # data/carrera_vida.json
var partidos: Array = []  # ids de los partidos ficticios (data/coalicion.json)
var semilla: int = 0
var inicio: Dictionary = {}  # {nombre, region, origen}
var entradas: Array[Dictionary] = []
var st: Dictionary = {}


static func crear(p_cat: Dictionary, p_partidos: Array, p_semilla: int, p_inicio: Dictionary) -> CarreraVida:
	## Vida nueva a los 18 años: nombre acortado, región y origen familiar (bajos, medios o altos; uno desconocido cae en «medios»).
	var v := CarreraVida.new()
	v.cat = p_cat
	v.partidos = p_partidos
	v.semilla = p_semilla
	var origen := String(p_inicio.get("origen", "medios"))
	if not (p_cat["origenes"] as Dictionary).has(origen):
		origen = "medios"
	var nombre := String(p_inicio.get("nombre", "")).strip_edges().left(int(p_cat["largo_nombre_max"]))
	v.inicio = {"nombre": nombre, "region": String(p_inicio.get("region", "")), "origen": origen}
	var o: Dictionary = p_cat["origenes"][origen]
	var ini: Dictionary = p_cat["inicio"]
	v.st = {"t": 0, "reputacion": float(ini["reputacion"]) + float(o["reputacion"]), "red": float(ini["red"]) + float(o["red"]),
		"bienestar": float(ini["bienestar"]), "ahorros": float(ini["ahorros"]) + float(o["ahorros"]), "deuda": float(ini["deuda"]),
		"apoyo_partido": 0.0, "gestion": 0.0, "partido": "", "estudio": {}, "titulos": [], "trabajo": "", "oficios": {},
		"cargo": "", "cargo_hasta": -1, "terminos": 0, "cargos": [], "candidatura": {}, "resultado": {}, "pendiente": "", "vistos": [],
		"flags": [], "focos": {}, "historia": [], "fin": "", "presidencial": {}, "escudo": false}
	v.cronica("inicio", v.inicio["region"], origen)
	return v


# --- tiempo y lectura ---------------------------------------------------------------------------------------------

func edad(t: int = -1) -> int:
	## Edad en años cumplidos en el semestre `t` (por defecto, el actual).
	return int(cat["edad_inicio"]) + (int(st["t"]) if t < 0 else t) / int(cat["semestres_por_anio"])


func anio(t: int = -1) -> int:
	## Año de la carrera (0 = el año en que cumples 18).
	return (int(st["t"]) if t < 0 else t) / int(cat["semestres_por_anio"])


func semestre_anio() -> int:
	## 0 = primer semestre (marzo a julio, inscripción de candidaturas); 1 = segundo (agosto a diciembre, elecciones).
	return int(st["t"]) % int(cat["semestres_por_anio"])


func azar(clave: String) -> float:
	## Número en [0, 1) fijo para esta semilla, este semestre y esta clave (no consume ningún generador).
	return float(Huella.fnv32("%d|%d|%s" % [semilla, int(st["t"]), clave])) / ESCALA_AZAR


func terminada() -> bool:
	## ¿La vida ya terminó (salto a la presidencia o retiro)?
	return String(st["fin"]) != ""


func estudiando() -> bool:
	## ¿Está cursando una carrera?
	return not (st["estudio"] as Dictionary).is_empty()


func nivel_titulo() -> String:
	## Mayor título obtenido: «ninguno», «tecnico» o «profesional» (orden de data › niveles).
	var niveles: Array = cat["niveles"]
	var mejor := 0
	for ti in st["titulos"]:
		mejor = maxi(mejor, niveles.find(String(cat["instituciones"][String(ti["institucion"])]["nivel"])))
	return String(niveles[mejor])


func tiene_titulo_de(carrera: String) -> bool:
	## ¿Se tituló de esa carrera?
	return (st["titulos"] as Array).any(func(ti: Dictionary) -> bool: return String(ti["carrera"]) == carrera)


func carrera(id: String) -> Dictionary:
	## Ficha de una carrera del catálogo ({} si no existe).
	for c in cat["carreras"]:
		if String(c["id"]) == id:
			return c
	return {}


func trabajo(id: String) -> Dictionary:
	## Ficha de un trabajo del catálogo ({} si no existe).
	for w in cat["trabajos"]:
		if String(w["id"]) == id:
			return w
	return {}


func evento(id: String) -> Dictionary:
	## Ficha de un evento de vida ({} si no existe).
	for e in cat["eventos"]:
		if String(e["id"]) == id:
			return e
	return {}


func promedio() -> float:
	## Promedio de notas de la carrera en curso (0 si aún no hay notas).
	var notas: Array = st["estudio"].get("notas", [])
	if notas.is_empty():
		return 0.0
	var s := 0.0
	for n in notas:
		s += float(n)
	return snappedf(s / notas.size(), 0.1)


func focos_validos() -> Dictionary:
	## Focos que se pueden elegir este semestre: los del cargo si ejerces uno con focos propios; si no, los de la vida civil.
	var c := String(st["cargo"])
	return cat["focos_cargo"][c] if (cat["focos_cargo"] as Dictionary).has(c) else cat["focos"]


func bloqueo() -> String:
	## Razón que impide avanzar o decidir (vacía si no hay): vida terminada, decisión pendiente o campaña en curso.
	if terminada():
		return "fin"
	if String(st["pendiente"]) != "":
		return "decision_pendiente"
	if CarreraPolitica.en_campana(self):
		return "en_campana"
	return ""


# --- acciones (cada una válida se anota como entrada) ---------------------------------------------------------------

func avanzar_semestre(foco: String) -> Dictionary:
	## Cierra el semestre con su foco: estudios y notas, sueldo y gastos, cargo, eventos de vida y salto al siguiente.
	var b := bloqueo()
	if b != "":
		return _no(b)
	var fv := focos_validos()
	if not fv.has(foco):
		return _no("foco_invalido")
	var f: Dictionary = fv[foco]
	_aplicar(f["efectos"])
	st["escudo"] = bool(f.get("escudo", false))
	if f.has("riesgo") and azar("riesgo_" + foco) < float(f["riesgo"]["prob"]):
		_aplicar({"reputacion": float(f["riesgo"]["reputacion"])})
		cronica("polemica", foco, "")
	if String(f.get("rasgo", "")) != "":
		st["focos"][String(f["rasgo"])] = int(st["focos"].get(String(f["rasgo"]), 0)) + 1
	_semestre_estudios(foco)
	_semestre_dinero()
	_anotar("v_semestre", {"foco": foco})
	st["t"] = int(st["t"]) + 1
	CarreraPolitica.al_cambiar_semestre(self)
	_sortear_evento()
	if edad() >= int(cat["edad_fin"]) and not terminada():
		st["fin"] = "retiro"
		cronica("retiro", "", "")
	return {"ok": true}


func estudiar(id_carrera: String, institucion: String, pago: String) -> Dictionary:
	## Matrícula en una carrera, institución y financiamiento (gratuidad solo con un origen que la permite; «familia» solo si la familia paga).
	if terminada():
		return _no("fin")
	if estudiando():
		return _no("ya_estudias")
	var c := carrera(id_carrera)
	if c.is_empty() or not (c["instituciones"] as Array).has(institucion):
		return _no("carrera_invalida")
	if not pago_disponible(pago):
		return _no("pago_invalido")
	st["estudio"] = {"carrera": id_carrera, "institucion": institucion, "pago": pago, "cursados": 0, "aprobados": 0, "reprobados": 0, "notas": []}
	cronica("matricula", id_carrera, institucion)
	_anotar("v_estudiar", {"carrera": id_carrera, "institucion": institucion, "pago": pago})
	return {"ok": true}


func pago_disponible(pago: String) -> bool:
	## ¿Ese financiamiento está al alcance de este personaje?
	if not (cat["pagos"] as Dictionary).has(pago):
		return false
	var p: Dictionary = cat["pagos"][pago]
	if p.has("origenes") and not (p["origenes"] as Array).has(String(inicio["origen"])):
		return false
	return not bool(p.get("solo_gratuidad", false)) or bool(cat["origenes"][String(inicio["origen"])]["gratuidad"])


func requisito_trabajo(id: String) -> String:
	## Razón por la que no puede tomar ese trabajo ("" si puede).
	var w := trabajo(id)
	if w.is_empty():
		return "trabajo_invalido"
	var niveles: Array = cat["niveles"]
	if niveles.find(String(w["requiere"])) > niveles.find(nivel_titulo()):
		return "requiere_titulo"
	if w.has("carrera") and not tiene_titulo_de(String(w["carrera"])):
		return "requiere_carrera"
	var c := String(st["cargo"])
	if c != "" and not bool(cat["cargos"][c].get("compatible_trabajo", true)):
		return "cargo_exclusivo"
	return ""


func tomar_trabajo(id: String) -> Dictionary:
	## Toma un trabajo del catálogo o, con "", renuncia al actual.
	if terminada():
		return _no("fin")
	if id == String(st["trabajo"]):
		return _no("sin_cambio")
	if id != "":
		var r := requisito_trabajo(id)
		if r != "":
			return _no(r)
		cronica("trabajo", id, "")
	else:
		cronica("renuncia", String(st["trabajo"]), "")
	st["trabajo"] = id
	_anotar("v_trabajo", {"id": id})
	return {"ok": true}


func afiliar(id_partido: String) -> Dictionary:
	## Milita en un partido ficticio o, con "", pasa a independiente (pierde el apoyo acumulado en el partido).
	if terminada():
		return _no("fin")
	if id_partido == String(st["partido"]):
		return _no("sin_cambio")
	if id_partido != "" and not partidos.has(id_partido):
		return _no("partido_invalido")
	st["partido"] = id_partido
	st["apoyo_partido"] = 0.0
	cronica("afiliacion", id_partido, "")
	_anotar("v_afiliar", {"partido": id_partido})
	return {"ok": true}


func decidir(id_evento: String, idx: int) -> Dictionary:
	## Resuelve el evento de vida pendiente con la opción `idx`.
	if String(st["pendiente"]) == "" or id_evento != String(st["pendiente"]):
		return _no("sin_decision")
	var ops: Array = evento(id_evento)["opciones"]
	if idx < 0 or idx >= ops.size():
		return _no("opcion_invalida")
	var o: Dictionary = ops[idx]
	var ef: Dictionary = (o["efectos"] as Dictionary).duplicate()
	if bool(o.get("escudo_reduce", false)) and bool(st["escudo"]) and ef.has("reputacion"):
		ef["reputacion"] = float(ef["reputacion"]) * 0.5  # ordenar las cuentas (foco del alcalde) amortigua el golpe
	_aplicar(ef)
	if o.has("flag") and not (st["flags"] as Array).has(String(o["flag"])):
		st["flags"].append(String(o["flag"]))
	if bool(o.get("pierde_trabajo", false)):
		st["trabajo"] = ""
	if bool(o.get("deja_partido", false)):
		st["partido"] = ""
		st["apoyo_partido"] = 0.0
	st["pendiente"] = ""
	cronica("evento", id_evento, str(idx))
	_anotar("v_decision", {"evento": id_evento, "idx": idx})
	return {"ok": true}


# --- interno ---------------------------------------------------------------------------------------------------------

func _semestre_estudios(foco: String) -> void:
	if not estudiando():
		return
	var e: Dictionary = st["estudio"]
	var inst: Dictionary = cat["instituciones"][String(e["institucion"])]
	var c := carrera(String(e["carrera"]))
	var n: Dictionary = cat["notas"]
	var arancel := float(inst["arancel"])
	var beca := (e["notas"] as Array).size() >= int(n["beca_semestres_min"]) and promedio() >= float(n["beca_promedio"])
	var a_cargo := String(cat["pagos"][String(e["pago"])]["a_cargo"])
	if String(e["pago"]) == "gratuidad" and int(e["cursados"]) >= int(c["semestres"]):
		a_cargo = "deuda"  # la gratuidad cubre la duración nominal; los semestres de más van a crédito
	if not beca:
		if a_cargo == "deuda":
			st["deuda"] = float(st["deuda"]) + arancel
		elif a_cargo == "ahorros":
			st["ahorros"] = float(st["ahorros"]) - arancel
	var nota := float(n["base"]) - float(inst["exigencia"]) + (azar("nota") - 0.5) * float(n["ruido"])
	if foco == "estudiar":
		nota += float(n["foco_estudiar"])
	if String(st["trabajo"]) != "":
		nota += float(n["trabajando"])
	if float(st["bienestar"]) < float(cat["bienestar_bajo"]):
		nota += float(n["bienestar_bajo"])
	nota = snappedf(clampf(nota, float(n["minima"]), float(n["maxima"])), 0.1)
	e["notas"].append(nota)
	e["cursados"] = int(e["cursados"]) + 1
	if nota >= float(n["aprobar"]):
		e["aprobados"] = int(e["aprobados"]) + 1
		_aplicar({"red": float(c["red"]), "reputacion": float(c["reputacion"])})
	else:
		e["reprobados"] = int(e["reprobados"]) + 1
	if int(e["aprobados"]) >= int(c["semestres"]):
		st["titulos"].append({"carrera": String(e["carrera"]), "institucion": String(e["institucion"]), "promedio": promedio()})
		cronica("titulo", String(e["carrera"]), String(e["institucion"]))
		st["estudio"] = {}
	elif int(e["reprobados"]) > int(n["reprobados_max"]):
		cronica("abandono", String(e["carrera"]), String(e["institucion"]))
		st["estudio"] = {}


func _semestre_dinero() -> void:
	var ingreso := 0.0
	var id := String(st["trabajo"])
	if id != "":
		var w := trabajo(id)
		ingreso += float(w["sueldo"]) + (azar("sueldo") - 0.5) * float(w.get("varianza", 0.0))
		_aplicar({"red": float(w["red"]), "reputacion": float(w["reputacion"])})
		st["oficios"][String(w["oficio"])] = int(st["oficios"].get(String(w["oficio"]), 0)) + 1
	var c := String(st["cargo"])
	if c != "":
		ingreso += float(cat["cargos"][c]["sueldo"])
	if estudiando():
		ingreso += float(cat["origenes"][String(inicio["origen"])]["apoyo_semestral"])
	var pago := 0.0
	if float(st["deuda"]) > 0.0 and not estudiando():
		pago = minf(float(st["deuda"]), maxf(ingreso, 0.0) * float(cat["deuda_pago_fraccion"]))
	st["deuda"] = float(st["deuda"]) - pago
	var gasto := float(cat["gasto_vida_semestral"]) + (float(cat["gasto_familia_semestral"]) if (st["flags"] as Array).has("familia") else 0.0)
	st["ahorros"] = float(st["ahorros"]) + ingreso - pago - gasto
	if float(st["ahorros"]) < 0.0:  # sin colchón: lo que falta pasa a deuda y se resiente el bienestar
		st["deuda"] = float(st["deuda"]) - float(st["ahorros"])
		st["ahorros"] = 0.0
		_aplicar({"bienestar": float(cat["sin_ahorros_bienestar"])})


func _sortear_evento() -> void:
	if terminada() or azar("evento") >= float(cat["evento_prob"]):
		return
	var elegibles: Array = []
	for e in cat["eventos"]:
		if not (st["vistos"] as Array).has(String(e["id"])) and _cumple(e["cuando"]):
			elegibles.append(String(e["id"]))
	if elegibles.is_empty():
		return
	var id := String(elegibles[mini(int(azar("cual") * elegibles.size()), elegibles.size() - 1)])
	st["pendiente"] = id
	st["vistos"].append(id)


func _cumple(c: Dictionary) -> bool:
	if c.has("estudiando") and bool(c["estudiando"]) != estudiando():
		return false
	if c.has("trabajando") and bool(c["trabajando"]) != (String(st["trabajo"]) != ""):
		return false
	if c.has("militante") and bool(c["militante"]) != (String(st["partido"]) != ""):
		return false
	if c.has("titulado") and bool(c["titulado"]) != not (st["titulos"] as Array).is_empty():
		return false
	if (c.has("edad_min") and edad() < int(c["edad_min"])) or (c.has("edad_max") and edad() > int(c["edad_max"])):
		return false
	if c.has("cargo") and String(c["cargo"]) != String(st["cargo"]):
		return false
	if c.has("reputacion_min") and float(st["reputacion"]) < float(c["reputacion_min"]):
		return false
	if c.has("flag") and not (st["flags"] as Array).has(String(c["flag"])):
		return false
	return not (c.has("sin_flag") and (st["flags"] as Array).has(String(c["sin_flag"])))


func _aplicar(ef: Dictionary) -> void:
	## Suma efectos: estadísticas 0..100, ahorros y deuda en millones de pesos ilustrativos (nunca negativos; la falta de ahorros va a deuda).
	for k in ef:
		var key := String(k)
		if STATS.has(key):
			st[key] = clampf(float(st[key]) + float(ef[k]), 0.0, 100.0)
		elif key == "ahorros" or key == "deuda":
			st[key] = float(st[key]) + float(ef[k])
	if float(st["ahorros"]) < 0.0:
		st["deuda"] = float(st["deuda"]) - float(st["ahorros"])
		st["ahorros"] = 0.0
	st["deuda"] = maxf(float(st["deuda"]), 0.0)


func aplicar(ef: Dictionary) -> void:
	## Efectos de la política (campaña, resultado de una elección): mismas reglas que los de la vida civil.
	_aplicar(ef)


func cronica(k: String, a: String, b: String) -> void:
	## Agrega un hecho a «Tu historia» (lo redacta la interfaz con su plantilla por tipo `k`).
	st["historia"].append({"t": int(st["t"]), "k": k, "a": a, "b": b})


func _anotar(tipo: String, datos: Dictionary) -> void:
	var e := datos.duplicate()
	e["tipo"] = tipo
	entradas.append(e)


func anotar(tipo: String, datos: Dictionary) -> void:
	## Entrada de una acción política válida (CarreraPolitica); los tipos están en CarreraGuardado.ENTRADAS.
	_anotar(tipo, datos)


func _no(razon: String) -> Dictionary:
	return {"ok": false, "razon": razon}


func exportar(huella: String) -> Dictionary:
	## Guardado por eventos: versión, semilla, inicio, huella de data/carrera_vida.json y entradas.
	return {"version": VERSION, "semilla": semilla, "inicio": inicio.duplicate(), "huella": huella, "entradas": entradas.duplicate(true)}
