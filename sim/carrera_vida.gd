class_name CarreraVida
extends RefCounted
## Modo «Carrera desde cero» (§R15, docs/DISENO_CARRERA_POLITICA.md; dueño, 22-dic-2026: «la idea de la carrera politica para que el jugador
## empiece realmente desde cero siendo un modo unico, empezar desde mayor de edad, sacar carreras, estudiar y de hay postular a cargos publicos
## o trabajar en el sector privado, generando una verdadera historia»). Vida civil desde los 18 años, un turno por semestre: estudios (carrera,
## institución, financiamiento y notas de 1,0 a 7,0), trabajo en el sector privado o público, militancia o independencia, foco del semestre y
## eventos de vida con decisión. La política (candidaturas, campaña, elección, cargo y salto a la presidencia) vive en CarreraPolitica;
## la fase 2 suma CarreraRed (contactos, rival, residencia), CarreraEventos, CarreraListas (elecciones por listas y segunda vuelta)
## y CarreraMandato (Congreso y gobierno regional); la fase 3, CarreraGobierno (gobiernos ficticios, ministros y subsecretarios),
## CarreraAdp, CarreraPrivado, CarreraPartido, CarreraEpilogo y CarreraHerencia, enlazadas por CarreraCiclo.
## Determinista y sin nodos: misma semilla + mismas entradas = misma vida (CarreraGuardado.reproducir). El azar sale de Huella.fnv32 de la
## semilla, el semestre y una clave: no hay generador con estado. Cifras ilustrativas en data/carrera_vida.json; estado en `st`.

const VERSION := 5  # 4: inicio.moneda (§R23, volver a la Carrera al dejar La Moneda); 5: «Carrera desde el liceo» (§R24, CarreraLiceo)
const STATS := ["reputacion", "red", "bienestar", "apoyo_partido", "gestion"]
const ESCALA_AZAR := 4294967296.0  # 2^32: FNV-1a de 32 bits a [0, 1)

var cat: Dictionary = {}  # data/carrera_vida.json
var cat_liceo: Dictionary = {}  # data/carrera_liceo.json, solo si la vida empezó en el liceo (§R24)
var partidos: Array = []  # ids de los partidos ficticios (data/coalicion.json)
var info_partidos: Dictionary = {}  # id -> ficha del partido (ideología, escaños, región fuerte), si se pasaron fichas
var semilla: int = 0
var inicio: Dictionary = {}  # {nombre, region, origen}
var entradas: Array[Dictionary] = []
var st: Dictionary = {}


static func crear(p_cat: Dictionary, p_partidos: Array, p_semilla: int, p_inicio: Dictionary, p_liceo: Dictionary = {}) -> CarreraVida:
	## Vida nueva a los 18 años: nombre acortado, región y origen familiar (bajos, medios o altos; uno desconocido cae en «medios»).
	## `p_partidos`: ids de los partidos ficticios o sus fichas de data/coalicion.json (con fichas, las listas y la bancada usan su
	## ideología, sus escaños y su región fuerte). Con `inicio.desde` = «liceo» (§R24) parte a los 14 en el liceo (CarreraLiceo,
	## catálogo `p_liceo` = data/carrera_liceo.json); sin `desde` o con «adulto», la vida de siempre, idéntica.
	var v := CarreraVida.new()
	v.cat = p_cat
	for p in p_partidos:
		if p is Dictionary:
			v.info_partidos[String(p["id"])] = p
			v.partidos.append(String(p["id"]))
		else:
			v.partidos.append(String(p))
	v.semilla = p_semilla
	var origen := String(p_inicio.get("origen", "medios"))
	if not (p_cat["origenes"] as Dictionary).has(origen):
		origen = "medios"
	var nombre := String(p_inicio.get("nombre", "")).strip_edges().left(int(p_cat["largo_nombre_max"]))
	v.inicio = {"nombre": nombre, "region": String(p_inicio.get("region", "")), "origen": origen}
	if p_inicio.has("reglas"):  # vidas nuevas desde el 29-dic-2026 (CarreraFamilia.REGLAS); sin la clave sortean lo mismo que antes
		v.inicio["reglas"] = int(p_inicio["reglas"])
	if p_inicio.get(CarreraMoneda.CLAVE) is Dictionary:  # §R23: vida que vuelve de La Moneda (la salida va en el inicio para el replay)
		v.inicio[CarreraMoneda.CLAVE] = CarreraMoneda.canonico(p_inicio[CarreraMoneda.CLAVE])
	var o: Dictionary = p_cat["origenes"][origen]
	var ini: Dictionary = p_cat["inicio"]
	v.st = {"t": 0, "reputacion": float(ini["reputacion"]) + float(o["reputacion"]), "red": float(ini["red"]) + float(o["red"]),
		"bienestar": float(ini["bienestar"]), "ahorros": float(ini["ahorros"]) + float(o["ahorros"]), "deuda": float(ini["deuda"]),
		"apoyo_partido": 0.0, "gestion": 0.0, "partido": "", "estudio": {}, "titulos": [], "trabajo": "", "oficios": {},
		"cargo": "", "cargo_hasta": -1, "terminos": 0, "cargos": [], "candidatura": {}, "resultado": {}, "pendiente": "", "vistos": [],
		"flags": [], "focos": {}, "historia": [], "fin": "", "presidencial": {}, "escudo": false,
		"region": v.inicio["region"], "residencia_t": -int(p_cat["edad_inicio"]) * int(p_cat["semestres_por_anio"]), "contactos": [],
		"contactos_n": 0, "rival": {}, "votacion": "", "votos": [], "discolo_n": 0, "mandato": {}, "ex_cargo": {}, "primaria_perdida": {},
		"obras": [], "leyes": []}
	v.st.merge(CarreraCiclo.estado_inicial())
	if String(p_inicio.get("desde", "")) == "liceo":
		CarreraLiceo.iniciar(v, p_liceo)  # la crónica de inicio se escribe al cumplir 18
	else:
		v.cronica("inicio", v.inicio["region"], origen)
		if v.inicio.has(CarreraMoneda.CLAVE):
			CarreraMoneda.armar(v)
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


func region() -> String:
	## Región donde vive hoy (cambia con CarreraRed.mudarse).
	return String(st["region"])


func info_partido(id: String) -> Dictionary:
	## Ficha del partido ficticio ({} si no se pasaron fichas o no existe); «propio»: tu partido (CarreraPartido.ficha).
	return CarreraPartido.ficha(self) if id == "propio" else info_partidos.get(id, {})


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
	return cat["focos_cargo"][c] if (cat["focos_cargo"] as Dictionary).has(c) else CarreraCiclo.focos(self, cat["focos"])


func bloqueo() -> String:
	## Razón que impide avanzar o decidir (vacía si no hay): vida terminada, decisión pendiente o campaña en curso.
	if terminada():
		return "fin"
	if CarreraLiceo.en_liceo(self):
		return "etapa_liceo"
	if String(st["pendiente"]) != "":
		return "decision_pendiente"
	if String(st["votacion"]) != "":
		return "votacion_pendiente"
	var b3 := CarreraCiclo.bloqueo(self)
	if b3 != "":
		return b3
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
	CarreraMandato.foco(self, f)
	st["escudo"] = bool(f.get("escudo", false))
	if f.has("riesgo") and azar("riesgo_" + foco) < float(f["riesgo"]["prob"]):
		_aplicar({"reputacion": float(f["riesgo"]["reputacion"])})
		cronica("polemica", foco, "")
	if String(f.get("rasgo", "")) != "":
		st["focos"][String(f["rasgo"])] = int(st["focos"].get(String(f["rasgo"]), 0)) + 1
	_semestre_estudios(foco)
	_semestre_dinero()
	CarreraRed.al_semestre(self, foco, f)
	CarreraCiclo.al_cerrar(self, foco)
	_anotar("v_semestre", {"foco": foco})
	st["t"] = int(st["t"]) + 1
	CarreraPolitica.al_cambiar_semestre(self)
	CarreraMandato.al_iniciar_semestre(self)
	CarreraCiclo.al_abrir(self)
	CarreraEventos.sortear(self)
	if edad() >= int(cat["edad_fin"]) and not terminada():
		st["fin"] = "retiro"
		cronica("retiro", "", "")
	return {"ok": true}


func estudiar(id_carrera: String, institucion: String, pago: String) -> Dictionary:
	## Matrícula en una carrera, institución y financiamiento (gratuidad solo con un origen que la permite; «familia» solo si la familia paga).
	if terminada() or CarreraLiceo.en_liceo(self):
		return _no(cerrada())
	if estudiando():
		return _no("ya_estudias")
	var c := carrera(id_carrera)
	if c.is_empty() or not (c["instituciones"] as Array).has(institucion):
		return _no("carrera_invalida")
	var req := String(cat["instituciones"][institucion].get("requiere", ""))
	if req != "" and (cat["niveles"] as Array).find(req) > (cat["niveles"] as Array).find(nivel_titulo()):
		return _no("requiere_titulo_previo")
	if not pago_disponible(pago):
		return _no("pago_invalido")
	var rp := CarreraLiceoPaes.requisito_estudiar(self, id_carrera, institucion)
	if rp != "":
		return _no(rp)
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
	return CarreraPrivado.requisito(self, w)


func tomar_trabajo(id: String) -> Dictionary:
	## Toma un trabajo del catálogo o, con "", renuncia al actual.
	if terminada() or CarreraLiceo.en_liceo(self):
		return _no(cerrada())
	if id == String(st["trabajo"]):
		return _no("sin_cambio")
	if id != "":
		var r := requisito_trabajo(id)
		if r != "":
			return _no(r)
		cronica("trabajo", id, "")
	else:
		cronica("renuncia", String(st["trabajo"]), "")
	CarreraPrivado.al_tomar(self, id)
	st["trabajo"] = id
	_anotar("v_trabajo", {"id": id})
	return {"ok": true}


func afiliar(id_partido: String) -> Dictionary:
	## Milita en un partido ficticio o, con "", pasa a independiente (pierde el apoyo acumulado en el partido).
	if terminada() or CarreraLiceo.en_liceo(self):
		return _no(cerrada())
	if id_partido == String(st["partido"]):
		return _no("sin_cambio")
	if id_partido != "" and not partidos.has(id_partido) and not (id_partido == "propio" and CarreraPartido.inscrito(self)):
		return _no("partido_invalido")
	st["partido"] = id_partido
	st["apoyo_partido"] = 0.0
	CarreraPartido.al_afiliar(self)
	CarreraLiceo.al_afiliar(self)
	cronica("afiliacion", id_partido, "")
	_anotar("v_afiliar", {"partido": id_partido})
	return {"ok": true}


func decidir(id_evento: String, idx: int) -> Dictionary:
	## Resuelve el evento de vida pendiente con la opción `idx` (CarreraEventos.decidir).
	return CarreraEventos.decidir(self, id_evento, idx)


func cerrada() -> String:
	## Razón por la que la vida no admite acciones de adulto: «fin» (terminó) o «etapa_liceo» (aún en el liceo); "" si las admite.
	return "fin" if terminada() else ("etapa_liceo" if CarreraLiceo.en_liceo(self) else "")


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
	if st.has("liceo"):  # §R24: lo que dejó el liceo (Estudio; liceo técnico en carreras técnicas)
		nota += CarreraLiceo.nota_adulta(self, inst)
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
		if c.has("contacto"):
			CarreraRed.agregar(self, String(c["contacto"]))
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
	ingreso += CarreraMoneda.dieta(self)  # §R23: dieta de expresidente, salvo suspendida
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


func _aplicar(ef: Dictionary) -> void:
	## Suma efectos: estadísticas 0..100, ahorros y deuda en millones de pesos ilustrativos (nunca negativos; la falta de ahorros va a deuda).
	for k in ef:
		var key := String(k)
		if STATS.has(key):
			var x := float(ef[k])
			if key == "bienestar" and x < 0.0 and st.has("aguante"):  # §R24: el Carácter del liceo amortigua el cansancio
				x *= 1.0 - float(st["aguante"])
			st[key] = clampf(float(st[key]) + x, 0.0, 100.0)
		elif key == "ahorros" or key == "deuda":
			st[key] = float(st[key]) + float(ef[k])
	if float(st["ahorros"]) < 0.0:
		st["deuda"] = float(st["deuda"]) - float(st["ahorros"])
		st["ahorros"] = 0.0
	st["deuda"] = maxf(float(st["deuda"]), 0.0)


func aplicar(ef: Dictionary) -> void:
	## Efectos de la política (campaña, resultado de una elección): mismas reglas que los de la vida civil.
	_aplicar(ef)


func cronica(k: String, a: String, b: String, nombres: Dictionary = {}) -> void:
	## Agrega un hecho a «Tu historia» (lo redacta la interfaz con su plantilla por tipo `k`); `nombres` guarda quiénes eran
	## {mentor}, {rival}… en ese momento, para contar el hecho aunque después cambien.
	var h := {"t": int(st["t"]), "k": k, "a": a, "b": b}
	if not nombres.is_empty():
		h["n"] = nombres
	st["historia"].append(h)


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
	return {"version": VERSION, "semilla": semilla, "inicio": inicio.duplicate(true), "huella": huella, "entradas": entradas.duplicate(true)}
