class_name ValidarGuardado
extends RefCounted
## Validación estructural previa a reproducir un guardado por eventos (GDScript no captura errores en ejecución): semilla, partido y entradas con las claves y tipos
## que usa Partida.reproducir. La tabla ENTRADAS documenta además el formato del guardado. Un guardado que no pasa se descarta antes de tocar el motor.

const VERSION := 26  # última subida: 26 (29-dic-2026), precios y plazos reales de las líneas (ReglasGuardado.COSTOS, data/antes/25.json); 25 (29-dic-2026), lo que le pides a un ministro mueve su lealtad, líderes de corrientes por partida y presupuesto que acelera investigaciones (ReglasGuardado.GABINETE; los datos de antes, en data/antes/24.json; el formato no cambia); 24 (29-dic-2026), contenido nuevo de la semana: una partida de antes sigue con sus datos (DatosAntes, data/antes/23.json); 23 (29-dic-2026), acuerdos que se suspenden (ReglasGuardado.EXTERIOR; el formato no cambia); 22 (29-dic-2026), marca «reglas» del partido: una partida de antes sigue con sus reglas (ReglasGuardado); 21, unión de r14 y main (22-dic-2026): 20 lo usaron dos ramas a la vez (entrada «listas» de R12 y escenario del editor §FD), la unión sube a 21 y lee ambas; 20, entrada «listas» (plan recomendado y listas delegadas, R12) o escenario del editor en partido.escenario (§FD); 19, entrada «reingresar» (versión reducida de una ley rechazada, §EW); 18, marca «semana_partido» del partido y entrada partido_org «cargo» (§ER); 17, entrada «ext» mundo/destino (§EE); 16: entrada «ext» del módulo «remocion» (§EG); 15: partido estructurado. versión del formato del guardado: subirla al cambiar claves del archivo o de las entradas (tests/test_formato_guardado.gd lo exige)
const VERSION_SEMANA_PARTIDO := 18  # primera versión con la semana del partido (§ER): antes la marca se descarta al cargar
const VERSION_ETAPA_PREVIA := 13  # primera versión con etapa previa (§DZ); si otra rama sube VERSION antes, se reajusta solo este número
const INDICADORES := ["aprobacion", "capital", "cohesion", "fiscal", "riesgo_ejecucion", "viviendas_anio"]
const S := TYPE_STRING
const I := TYPE_INT
const B := TYPE_BOOL
const D := TYPE_DICTIONARY
const A := TYPE_ARRAY
## tipo de entrada -> {clave: tipo} obligatorias (los números JSON llegan como float: cuentan como entero si no tienen decimales)
const ENTRADAS := {
	"jugar": {"idx": I, "ministro": S, "region": S}, "gabinete": {"ids": A}, "asesor": {"accion": S, "id": S}, "coalicion": {"accion": S, "id": S},
	"cuota": {"id": S, "clase": S, "valor": S, "quitar": B}, "meta": {"meta": S}, "sector": {"sector": S, "dir": I}, "errores": {}, "recompensa": {}, "red": {"idx": I, "accion": S}, "opo": {"accion": S, "id": S}, "camp": {"accion": S, "a": S, "b": S, "c": S}, "ext": {"modulo": S, "accion": S, "a": S, "b": S}, "acelerar": {"idx": I}, "adp": {"accion": S, "id": S, "perfil": S},
	"aprobar_propuesta": {"prop": S, "variante": S, "region": S}, "sectra": {"pid": S}, "continuar": {}, "decision": {"evento": S, "idx": I}, "presentar": {"carta": S, "urgencia": S, "ministro": S, "region": S, "delegar": B}, "reingresar": {"carta": S, "urgencia": S}, "cerrar": {}, "eleccion": {}, "bala": {"id": S, "objetivo": I, "reducida": B}, "presupuesto": {"accion": S, "slot": S, "nivel": S, "prio": A},
	"canje_promesa": {"idx": I, "carta": S, "pago": S}, "inscribir": {"region": S, "mujeres": I, "hombres": I}, "pacto": {"accion": S, "id": S}, "partido_org": {"accion": S, "region": S, "valor": S}, "listas": {"accion": S}, "ley_presupuestos": {"anio": I, "orientacion": S, "retiros": D, "ajustes": D},
}


static func _es(v: Variant, tipo: int) -> bool:
	if tipo == I:
		return (v is int) or ((v is float) and v == floorf(v))
	return typeof(v) == tipo


static func _numero(v: Variant) -> bool:
	return (v is int) or (v is float)


static func partido_valido(p: Variant) -> bool:
	## true si el partido guardado tiene los indicadores y los tipos que usa el motor.
	if not (p is Dictionary) or not (p.get("indicadores_iniciales") is Dictionary):
		return false
	for k in INDICADORES:
		var v: Variant = p["indicadores_iniciales"].get(k)
		if not _numero(v) or not is_finite(float(v)) or float(v) < 0.0 or (k != "viviendas_anio" and float(v) > 100.0):
			return false  # un número válido pero absurdo (fiscal = 1.000.000) tampoco entra al estado
	for k in ["eje_eco", "eje_inst"]:
		if p.has(k) and (not _numero(p[k]) or absf(float(p[k])) > 1.0):
			return false
	for k in ["previa", "semana_partido"]:
		if p.has(k) and not (p[k] is bool):
			return false
	if p.has("reglas") and (not _es(p["reglas"], I) or int(p["reglas"]) < 1):
		return false
	if p.has("escanos_propios") and (not _numero(p["escanos_propios"]) or float(p["escanos_propios"]) < 0.0):
		return false
	for k in ["region_bastion", "partido_base", "dificultad", "simbolo", "lema", "base_social"]:
		if p.has(k) and not (p[k] is String):
			return false
	var esc: Variant = p.get("escenario")
	if esc != null and not (esc is Dictionary and (esc as Dictionary).is_empty()) and not Escenario.forma_valida(esc):
		return false  # escenario del editor (§FD) con otra forma: el guardado se descarta antes de tocar el motor
	if p.has("vida") and not _vida_valida(p["vida"]):
		return false
	if p.has(RecuerdoLegado.CLAVE) and not RecuerdoLegado.forma_valida(p[RecuerdoLegado.CLAVE]):
		return false  # recuerdo de otro gobierno (PR-11): {nombre, tramo} con textos cortos
	return (not p.has("desafio") or _desafio_valido(p["desafio"])) and (not p.has("historia") or _historia_valida(p["historia"]))


static func _vida_valida(v: Variant) -> bool:
	## Lo que dejó el modo Carrera (partido.vida): «habilidad», entero no negativo; «familia» (CarreraFamilia.herencia), con sus roles
	## conocidos ({nombre, fem} y, en la hija o el hijo, su edad), «separado», «padres» y «tensa». Sin esas claves (guardados de antes) vale igual.
	if not (v is Dictionary):
		return false
	if v.has("habilidad") and not (_es(v["habilidad"], I) and float(v["habilidad"]) >= 0.0 and float(v["habilidad"]) <= 100.0):
		return false
	if not v.has("familia"):
		return true
	var f: Variant = v["familia"]
	if not (f is Dictionary) or not (f.get("roles") is Dictionary) or not (f.get("separado") is bool) or not (f.get("padres") is String) \
			or not ["", "contigo", "residencia"].has(f["padres"]) or not _es(f.get("tensa"), I) or int(f["tensa"]) < 0 or int(f["tensa"]) > 2:
		return false
	for r in f["roles"]:
		var x: Variant = f["roles"][r]
		if not (r is String) or not NocheFamilia.ORDEN.has(r) or not (x is Dictionary) or not (x.get("nombre") is String) or not (x.get("fem") is bool):
			return false
		var nom := String(x["nombre"]).strip_edges()
		if nom == "" or nom.length() > 40 or nom.contains("{") or nom.contains("["):
			return false
	var h: Variant = f["roles"].get("hijo")
	return h == null or (_es(h.get("edad"), I) and float(h["edad"]) >= 0.0 and float(h["edad"]) <= 100.0)


static func _desafio_valido(d: Variant) -> bool:
	## Desafío de la semana (DesafioSemanal.partido): semana y modificador como texto; «economia», si está, con números finitos; «crisis»,
	## si está, {tipo, semana} (v2), y «escenario», el id de la rotación.
	if not (d is Dictionary) or not (d.get("semana") is String) or not (d.get("modificador") is String):
		return false
	var cr: Variant = d.get("crisis", {})  # v2: crisis central {tipo, semana}
	if not (cr is Dictionary) or (not (cr as Dictionary).is_empty() and not (cr.get("tipo") is String and _numero(cr.get("semana")) and is_finite(float(cr["semana"])))):
		return false
	if (d.has("escenario") and not (d["escenario"] is String)) or not _numero(d.get("aprobacion_al_asumir", 0.0)) or not (absf(float(d.get("aprobacion_al_asumir", 0.0))) <= 100.0 and float(d.get("aprobacion_al_asumir", 0.0)) <= 0.0):
		return false  # «aprobacion_al_asumir»: castigo entre −100 y 0 que se resta al asumir (DesafioSemanal.al_asumir)
	var eco: Variant = d.get("economia", {})
	return eco is Dictionary and (eco as Dictionary).values().all(func(v: Variant) -> bool: return _numero(v) and is_finite(float(v)))


static func _historia_valida(h: Variant) -> bool:
	## Modo historia (ModoHistoria.partido): id como texto, «economia» con números finitos y obras heredadas con nombre, región,
	## días totales positivos, avance entre 0 y 1 y efectos como lista.
	if not (h is Dictionary) or not (h.get("id") is String) or not _desafio_valido({"semana": "", "modificador": "", "economia": h.get("economia", {})}):
		return false
	var obras: Variant = h.get("obras", [])
	return obras is Array and (obras as Array).all(_obra_valida)


static func _obra_valida(o: Variant) -> bool:
	if not (o is Dictionary) or not (o.get("id") is String) or not (o.get("nombre") is String) or not (o.get("region") is String):
		return false
	var av: Variant = o.get("avance", 0.0)
	var efs: Variant = o.get("efectos_final", [])
	return _numero(o.get("dias_totales")) and float(o["dias_totales"]) >= 1.0 and _numero(av) and float(av) >= 0.0 and float(av) <= 1.0 \
		and efs is Array and (efs as Array).all(func(ef: Variant) -> bool: return ef is Dictionary and ef.get("ind") is String and _numero(ef.get("delta")) and is_finite(float(ef["delta"])))


static func entrada_valida(e: Variant) -> bool:
	## true si la entrada tiene un tipo conocido y las claves obligatorias de ese tipo con su tipo.
	## Mismas reglas que con `_es`, en línea: se revisa cada entrada de cada guardado que se reproduce (§EX).
	if not (e is Dictionary):
		return false
	var tipo: Variant = e.get("tipo")
	if not (tipo is String):
		return false
	if _req.is_empty():
		_compilar()
	var req: Variant = _req.get(tipo)  # [claves, tipos] de ENTRADAS, en el mismo orden
	if req == null:
		return false
	var claves: PackedStringArray = req[0]
	var tipos: PackedInt32Array = req[1]
	for j in range(claves.size()):
		var v: Variant = e.get(claves[j])  # clave ausente = null, que no es de ningún tipo pedido (igual que exigir e.has(k))
		var t := tipos[j]
		if t == I:
			if not ((v is int) or ((v is float) and v == floorf(v))):
				return false
		elif typeof(v) != t:
			return false
	if not req[2]:
		return true  # solo cuatro tipos tienen reglas propias
	if tipo == "jugar":  # la entrada más frecuente: antes del match
		return not e.has("delegada") or e["delegada"] is bool
	match String(tipo):
		"gabinete":
			return (e["ids"] as Array).all(func(x: Variant) -> bool: return x is String)
		"aprobar_propuesta":
			return not ((e.has("custom") and not (e["custom"] is Dictionary)) or (e.has("nombres") and not (e["nombres"] is Dictionary)))
		"presupuesto":
			return (e["prio"] as Array).all(func(x: Variant) -> bool: return x is String)
	return true


static var _req: Dictionary = {}  # tipo -> [claves, tipos, ¿reglas propias?]: ENTRADAS compilada (se revisa cada entrada de cada guardado)


static func _compilar() -> void:
	for tipo in ENTRADAS:
		var claves := PackedStringArray()
		var tipos := PackedInt32Array()
		for k in ENTRADAS[tipo]:
			claves.append(String(k))
			tipos.append(int(ENTRADAS[tipo][k]))
		_req[tipo] = [claves, tipos, tipo in ["jugar", "gabinete", "aprobar_propuesta", "presupuesto"]]


static func guardado_valido(g: Variant) -> bool:
	## true si el guardado completo (versión, semilla, partido y entradas) tiene la forma esperada; se usa antes de reproducir.
	if not (g is Dictionary) or not _es(g.get("version"), I) or int(g["version"]) > VERSION or int(g["version"]) < 1 or not _es(g.get("semilla"), I) or not partido_valido(g.get("partido")) or not (g.get("entradas") is Array):
		return false
	for e in g["entradas"]:
		if not entrada_valida(e):
			return false
	return true
