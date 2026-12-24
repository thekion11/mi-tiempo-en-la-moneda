class_name MotorRedes
extends RefCounted
## Redes sociales (docs/DECISIONES.md §CR; pedido del usuario del 2-dic-2026: «agregar redes sociales interativas»). Cada semana hay un muro de
## publicaciones FICTICIAS (autores y textos de data/leyes.json › redes) que reaccionan a cómo va tu gobierno o tu campaña: tu aprobación, la
## caja fiscal, la cohesión y los eventos de la semana. Puedes interactuar pocas veces por semana: responder a una publicación o publicar
## algo tuyo. Cada interacción tiene un efecto pequeño y puede salir mal. El muro se calcula de la semilla y la semana (no guarda nada ni
## consume el azar de la partida); solo las interacciones entran al guardado. Para que el muro no cambie a mitad de semana (ni al reproducir
## el guardado), al empezar cada semana se guarda una foto de la situación. Estado: estado.redes = {semana, usadas, hechas: [idx], foto: {ind: x, titular}}.

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var _azar := RandomNumberGenerator.new()  # generador propio: el muro y el riesgo no consumen el azar de la partida
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["redes"]
	return _cfg_c


func activa() -> bool:
	## ¿Hay redes en esta etapa? (campaña, gobierno y oposición, si los datos las tienen encendidas).
	return bool(_cfg()["activo"]) and MotorTurno.ETAPAS_JUEGO.has((_ref.get_ref() as MotorTurno).estado.etapa)


func foto(eventos: Array) -> void:
	## Al empezar la semana (ya con sus eventos): guarda la situación que verán las publicaciones y reinicia las interacciones de la semana.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not activa():
		return
	var f := {"titular": ""}
	var est := _m.estado
	var cfg := _cfg()
	for k in cfg["indicadores_foto"]:
		f[k] = float(est.indicadores.get(String(k), 0.0))
	for ev in eventos:
		if not bool(ev.get("menor", false)) and String(ev.get("titulo", "")) != "" and not ev.has("informe") and not ev.has("ley_presupuestos") \
				and not bool(ev.get("memoria", false)):  # un aviso de memoria (EscenarioEventos) no es tema de publicaciones ni de bromas
			f["titular"] = String(ev.get("titulo_es", ev["titulo"]))  # los avisos armados con textos traducidos traen su título en español (no cambia con el idioma)
			break
	_contexto(f, eventos)
	var sem := est.dias_carrera / est.dias_por_turno + est.turno_actual  # = semana_abs()
	var rec := _recientes(est.redes.get("rec", _NADA), sem, int(cfg.get("sin_repetir_semanas", 0)))  # plantilla -> semana en que salió (R1-contenido)
	est.redes = {"semana": sem, "usadas": 0, "hechas": [], "foto": f, "rec": rec}
	var nuevas: Array[String] = []
	for x: Array in _elegir(f):  # las del muro de esta semana (sin armar los textos: solo cuentan sus ids)
		var pid := String(x[0]["id"])
		rec[pid] = sem
		nuevas.append(pid)
	_rec_sem.append([sem, nuevas])
	_rec_n = rec.size()
	_rec_max = maxi(_rec_max, sem)
	_m.mod.tendencia.semana(eventos)  # tendencia del día (15-dic-2026)


const _NADA := {}
var _rec: Dictionary = {}  # caché de _recientes (no es estado): el «rec» del estado, su tamaño y [[semana, [plantillas]], …] de la más vieja a la más nueva
var _rec_n := -1
var _rec_max := -1  # la semana más alta de _rec_sem
var _rec_sem: Array = []


func _recientes(ant: Dictionary, sem: int, sin_rep: int) -> Dictionary:
	## Las plantillas de `ant` que salieron en las últimas `sin_rep` semanas y no en esta. Si `ant` es el que dejó este motor, solo se sacan
	## las que vencen (mismo diccionario y mismo orden que copiar las que quedan); si no (instantánea, o la cuenta de semanas retrocedió: pasa al
	## asumir el gobierno, y ahí también salen las de la «misma» semana de la campaña), se arma de nuevo.
	if is_same(ant, _rec) and ant.size() == _rec_n and _rec_max < sem:
		while not _rec_sem.is_empty() and sem - int(_rec_sem[0][0]) >= sin_rep:
			var v: Array = _rec_sem.pop_front()
			for k: String in v[1]:
				if ant.get(k) == v[0]:  # si volvió a salir después, manda la semana nueva
					ant.erase(k)
		return ant
	_rec = {}
	var por_sem := {}
	for k: String in ant:
		var s := int(ant[k])
		if sem - s < sin_rep and s != sem:
			_rec[k] = s
			(por_sem.get_or_add(s, []) as Array).append(k)
	_rec_sem = []
	var semanas := por_sem.keys()
	semanas.sort()
	for s in semanas:
		_rec_sem.append([s, por_sem[s]])
	_rec_max = -1 if semanas.is_empty() else int(semanas[-1])
	return _rec


func _contexto(f: Dictionary, eventos: Array) -> void:
	## Lo que las plantillas con variantes miran de la semana (R1-contenido): «cat», la categoría de la última carta jugada (en las
	## últimas ventana_carta_turnos semanas de la misma etapa); «ministro», el alias del ministro de esa cartera en el gabinete; «region»,
	## cómo se nombra la región del primer evento con región de la semana o, si no hay, la de esa carta («el Maule»).
	var _m: MotorTurno = _ref.get_ref()
	var est := _m.estado
	var carta: Dictionary = {}
	var ra := est.registro_acciones
	var etapa := est.etapa
	var desde := est.turno_actual - int(_cfg().get("ventana_carta_turnos", 0))  # leído una vez, no en cada acción (§R12-R14 rendimiento)
	for i in range(ra.size() - 1, -1, -1):
		var a: Dictionary = ra[i]
		if a["etapa"] != etapa or a["turno"] < desde:
			break
		if a["tipo"] == "carta":
			carta = _m._cartas_por_id.get(String(a["detalle"].get("id", "")), _NADA)
			break
	var cat := String(carta.get("categoria", ""))
	f["cat"] = cat
	f["ministro"] = ""
	if cat != "":  # el de id menor (en orden alfabético) entre los del gabinete con esa cartera
		var cm := _m.catalogo_ministros
		if not is_same(cm, _afin_de) or cm.size() != _afin_n:  # candidatos por cartera, de id menor a mayor (el catálogo solo crece)
			_afin_de = cm
			_afin_n = cm.size()
			_afin = {}
			for id in cm:
				var k := String(cm[id].get("categoria_afin", ""))
				if not _afin.has(k):
					_afin[k] = []
				_afin[k].append(String(id))
			for k in _afin:
				(_afin[k] as Array).sort()
		for id in _afin.get(cat, []):
			if est.gabinete.has(id):
				f["ministro"] = String(cm[id].get("alias", ""))
				break
	var rid := ""
	for ev in eventos:
		if ev.get("region") is String and String(ev["region"]) != "":
			rid = String(ev["region"])
			break
	if rid == "" and carta.get("meta") is Dictionary:
		rid = String((carta["meta"] as Dictionary).get("region_id", "")) if (carta["meta"] as Dictionary).get("region_id") is String else ""
	f["region"] = String(_m.mod.voz.datos.get("regiones", {}).get(rid, {}).get("lugar", "")) if rid != "" else ""


var _afin_de: Dictionary = {}  # caché de _contexto (no es estado): catalogo_ministros -> {categoria_afin: [ids ordenados]}
var _afin_n := -1
var _afin: Dictionary = {}


func _foto() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	return _m.estado.redes.get("foto", {}) if int(_m.estado.redes.get("semana", -1)) == _m.eventos.semana_abs() else {}


# Plantillas compiladas (rendimiento, 23-dic-2026: el muro se arma cada semana para anotar las recientes, y filtrar las 123 plantillas con
# lambdas costaba ~0,4 ms por turno). Cada entrada: [plantilla, id, ind, bajo|NAN, alto|NAN, pide (bits: 1 evento, 2 ministro, 4 región),
# posiciones de los autores que pueden firmarla]. Se compilan una vez por motor (los datos no se reemplazan durante la partida) y se agrupan por etapa y categoría de la carta de
# la semana: en cada grupo, las que no piden categoría más las de esa, en el orden del catálogo (el orden decide el sorteo).
enum { C_PLANT, C_ID, C_IND, C_BAJO, C_ALTO, C_PIDE, C_AUT }  # posiciones de una entrada compilada
# Compartidas entre motores (r14-rendimiento, 23-dic-2026): el replay arma un motor por guardado sobre las mismas leyes (Partida.leyes_motor)
# y compilar costaba ~9 ms por motor, más los grupos que se arman a lo largo de la partida. Hasta _SLOTS compilaciones, por identidad de la
# lista de plantillas y de autores (una partida nueva copia las leyes: la suya no desplaza a la de los guardados). Cada una: {src, aut,
# comp: [[etapas o null, categoría, entrada], …] en el orden del catálogo, grupos: "etapa|categoría" -> por cada `falta`, [entrada], gemelos: por
# autor, posiciones anteriores con el mismo contenido}.
const _SLOTS := 3
static var _compiladas: Array = []
var _cc: Dictionary = {}  # la compilación de este motor
var _nat: Object = null  # NucleoTendencia (C++) para elegir el muro, o null: ruta GDScript
var _nat_visto := false


static func _compilar(src: Array, autores: Array) -> Dictionary:
	var gemelos: Array = []
	for i in range(autores.size()):  # autores iguales a uno anterior (no los hay en los datos; se respeta lo que hacía Array.erase)
		gemelos.append(PackedInt32Array(range(i).filter(func(k: int) -> bool: return autores[k] == autores[i])))
	var comp: Array = []
	for p: Dictionary in src:
		var cu: Dictionary = p.get("cuando", {})
		var pueden := PackedInt32Array()  # autores (posición en el catálogo) del tipo que pide la plantilla, en orden
		for i in range(autores.size()):
			if (p["autores"] as Array).has(String(autores[i]["tipo"])):
				pueden.append(i)
		var ind := cu.has("ind")
		var pide := (1 if bool(cu.get("evento", false)) else 0) | (2 if bool(cu.get("ministro", false)) else 0) | (4 if bool(cu.get("region", false)) else 0)
		comp.append([cu["etapas"] if cu.has("etapas") else null, String(cu["cat"]) if cu.has("cat") else "", [p, String(p["id"]),
				String(cu["ind"]) if ind else "", float(cu["bajo"]) if ind and cu.has("bajo") else NAN,
				float(cu["alto"]) if ind and cu.has("alto") else NAN, pide, pueden]])
	return {"src": src, "aut": autores, "n": src.size(), "comp": comp, "grupos": {}, "gemelos": gemelos}


func _compilada() -> Dictionary:
	var c := _cfg()
	var src: Array = c["plantillas"]
	var aut: Array = c["autores"]
	if not _cc.is_empty() and is_same(src, _cc["src"]) and is_same(aut, _cc["aut"]) and int(_cc["n"]) == src.size():
		return _cc
	for i in range(_compiladas.size()):
		var x: Dictionary = _compiladas[i]
		if is_same(src, x["src"]) and is_same(aut, x["aut"]) and int(x["n"]) == src.size():
			_compiladas.remove_at(i)
			_compiladas.append(x)  # la más reciente al final
			_cc = x
			return x
	_cc = _compilar(src, aut)
	_compiladas.append(_cc)
	if _compiladas.size() > _SLOTS:
		_compiladas.remove_at(0)
	return _cc


func _grupo(etapa: String, cat: String, falta: int) -> Array:
	## Plantillas que pueden salir en esta etapa con la carta de esta categoría y sin lo que `falta` esta semana (bits de C_PIDE), en el orden
	## del catálogo: las demás ni se miran.
	var cc := _compilada()
	var grupos: Dictionary = cc["grupos"]
	var comp: Array = cc["comp"]
	var clave := etapa + "|" + cat
	var por_falta: Variant = grupos.get(clave)  # un grupo por cada combinación de bits de `falta`
	if por_falta == null:
		por_falta = [null, null, null, null, null, null, null, null]
		grupos[clave] = por_falta
	var l: Variant = por_falta[falta]
	if l == null:
		l = []
		for c: Array in comp:
			if (c[0] == null or (c[0] as Array).has(etapa)) and (c[1] == "" or c[1] == cat) and not (c[2][C_PIDE] & falta):
				(l as Array).append(c[2])
		por_falta[falta] = l
	return l


func _elegir(f: Dictionary) -> Array:
	## [[plantilla, autor], …] del muro de la semana con la foto `f`: plantillas cuyas condiciones se cumplen (`cuando`: etapas, ind con
	## bajo/alto, evento, cat, ministro, region), sin repetir las de las últimas sin_repetir_semanas (primero las frescas, al azar; después
	## las más viejas) ni autor dentro de la semana. Usa el generador propio con la semilla y la semana.
	var _m: MotorTurno = _ref.get_ref()
	var cfg := _cfg()
	var e := _m.estado
	var sem := e.dias_carrera / e.dias_por_turno + e.turno_actual  # = semana_abs()
	_azar.seed = Huella.fnv32("%d:%d:redes" % [e.semilla, sem])
	var rec: Dictionary = e.redes.get("rec", _NADA)  # las de esta misma semana son las del muro de hoy: no cuentan (el muro no cambia en la semana)
	var falta := (1 if String(f.get("titular", "")) == "" else 0) | (2 if String(f.get("ministro", "")) == "" else 0) \
			| (4 if String(f.get("region", "")) == "" else 0)
	var grupo := _grupo(e.etapa, String(f.get("cat", "")), falta)
	if not _nat_visto:  # ruta nativa (NucleoTendencia.elegir_muro, docs/NATIVO.md): se decide una vez por motor
		_nat_visto = true
		_nat = Nativo.crear("NucleoTendencia")
	if _nat != null:  # = lo de abajo, en C++ (mismo resultado); null si habría que ordenar las viejas: sigue GDScript, con la misma semilla
		var r: Variant = _nat.elegir_muro(grupo, f, rec, sem, int(cfg["publicaciones_por_semana"]), cfg["autores"], _cc["gemelos"], _azar)
		if r != null:
			return r
		_azar.seed = Huella.fnv32("%d:%d:redes" % [e.semilla, sem])
	var candidatas: Array = []
	var viejas: Array = []
	for c: Array in grupo:
		if c[C_IND] != "":
			var x := float(f.get(c[C_IND], 0.0))
			if x >= c[C_BAJO] or x <= c[C_ALTO]:  # NAN: sin ese tope (toda comparación con NAN es falsa)
				continue
		if rec.has(c[C_ID]) and int(rec[c[C_ID]]) != sem:
			viejas.append(c)
		else:
			candidatas.append(c)
	var autores: Array = cfg["autores"]
	var usado := PackedByteArray()  # sin repetir autor en la semana
	usado.resize(autores.size())
	var res: Array = []
	var n := int(cfg["publicaciones_por_semana"])
	var ordenadas := false
	while res.size() < n and not (candidatas.is_empty() and viejas.is_empty()):
		if candidatas.is_empty() and not ordenadas:  # las viejas solo se ordenan si hacen falta (casi nunca): de la más antigua a la más reciente
			viejas.sort_custom(func(a: Array, b: Array) -> bool: return int(rec[a[C_ID]]) < int(rec[b[C_ID]]))
			ordenadas = true
		var c: Array = candidatas.pop_at(_azar.randi_range(0, candidatas.size() - 1)) if not candidatas.is_empty() else viejas.pop_front()
		var del_tipo := PackedInt32Array()  # los que pueden firmarla y no firmaron esta semana, en el orden del catálogo
		for i: int in c[C_AUT]:
			if usado[i] == 0:
				del_tipo.append(i)
		if del_tipo.is_empty():
			continue
		var i_a := del_tipo[_azar.randi_range(0, del_tipo.size() - 1)]
		res.append([c[C_PLANT], autores[i_a]])
		for k: int in _cc["gemelos"][i_a]:  # = Array.erase: sale el primero igual que quede
			if usado[k] == 0:
				i_a = k
				break
		usado[i_a] = 1
	return res


func muro() -> Array[Dictionary]:
	## Publicaciones de la semana (solo lectura): [{idx, autor, usuario, tipo, tono, texto, respondida, pid}]. Las mismas para la misma semilla,
	## semana y situación; sin repetir plantilla ni autor dentro de la semana.
	var res: Array[Dictionary] = []
	var f := _foto()
	if not activa() or f.is_empty():
		return res
	var hechas: Array = (_ref.get_ref() as MotorTurno).estado.redes.get("hechas", [])
	for x: Array in _elegir(f):
		var p: Dictionary = x[0]
		var a: Dictionary = x[1]
		res.append({"idx": res.size(), "autor": String(a["nombre"]), "usuario": String(a["usuario"]), "tipo": String(a["tipo"]), "tono": String(p["tono"]),
				"texto": _texto(String(p["texto"]), f), "respondida": hechas.has(res.size()), "pid": String(p["id"])})
	return res


static func _texto(t: String, f: Dictionary) -> String:
	## Texto de la plantilla con las marcas de la semana puestas y las contracciones del español («a el Maule» -> «al Maule»).
	return TextoEs.contraer(t.replace("{evento}", String(f.get("titular", ""))).replace("{ministro}", String(f.get("ministro", ""))).replace("{region}", String(f.get("region", ""))))


func usadas_semana() -> int:
	## Interacciones hechas en la semana en curso.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	return int(_m.estado.redes.get("usadas", 0)) if int(_m.estado.redes.get("semana", -1)) == _m.eventos.semana_abs() else 0


func restantes() -> int:
	## Interacciones que quedan esta semana.
	return maxi(0, int(_cfg()["max_interacciones_semana"]) - usadas_semana()) if activa() else 0


func _accion(lista: Array, id: String) -> Dictionary:
	for a in lista:
		if String(a["id"]) == id:
			return a
	return {}


func costo_mov() -> int:
	## Movimientos que cuesta cada interacción (leyes.json › redes.costo_mov; R1-equilibrio, 22-dic-2026: antes era gratis y siempre convenía).
	return int(_cfg().get("costo_mov", 0))


func verificar(idx: int, accion_id: String) -> Dictionary:
	## ¿Se puede hacer esta interacción ahora? `idx` = publicación del muro a la que respondes, o −1 para publicar algo tuyo. {ok} o {ok:false, razon}.
	if not activa():
		return {"ok": false, "razon": "redes_apagadas"}
	if restantes() <= 0:
		return {"ok": false, "razon": "redes_tope_semana"}
	if costo_mov() > (_ref.get_ref() as MotorTurno).estado.pa_actual:  # R1-equilibrio: interactuar ya no es gratis
		return {"ok": false, "razon": "redes_sin_movimientos", "costo": costo_mov()}
	if idx < 0:
		return {"ok": true} if not _accion(_cfg()["publicar"], accion_id).is_empty() else {"ok": false, "razon": "redes_accion_invalida"}
	var posts := muro()
	if idx >= posts.size():
		return {"ok": false, "razon": "redes_publicacion_invalida"}
	if bool(posts[idx]["respondida"]):
		return {"ok": false, "razon": "redes_ya_respondida"}
	var r := _accion(_cfg()["respuestas"], accion_id)
	if r.is_empty() or not (r["efectos"] as Dictionary).has(String(posts[idx]["tono"])):
		return {"ok": false, "razon": "redes_accion_invalida"}
	return {"ok": true}


func interactuar(idx: int, accion_id: String) -> Dictionary:
	## Responde a una publicación (idx ≥ 0) o publica algo tuyo (idx = −1). Aplica el efecto de los datos; con la probabilidad de `riesgo` sale
	## mal y aplica `mal` en su lugar. Se registra en el guardado. {ok, salio_mal, efectos} o {ok:false, razon} sin cambiar nada.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := verificar(idx, accion_id)
	if not bool(v["ok"]):
		return v
	var e := _m.estado
	var semana := _m.eventos.semana_abs()
	var usadas := usadas_semana()
	var hechas: Array = (e.redes.get("hechas", []) as Array).duplicate()
	var a: Dictionary
	var efectos: Array
	if idx < 0:
		a = _accion(_cfg()["publicar"], accion_id)
		efectos = a["efectos"]
	else:
		a = _accion(_cfg()["respuestas"], accion_id)
		efectos = a["efectos"][String(muro()[idx]["tono"])]
		hechas.append(idx)
	_azar.seed = Huella.fnv32("%d:%d:%d:redes:%s" % [e.semilla, semana, usadas, accion_id])
	var mal := _azar.randf() < float(a["riesgo"])
	if mal:
		efectos = a["mal"]
	e.redes = {"semana": semana, "usadas": usadas + 1, "hechas": hechas, "foto": _foto(), "rec": e.redes.get("rec", {})}
	e.pa_actual -= costo_mov()
	e.registrar_entrada("red", {"idx": idx, "accion": accion_id})
	for ef in efectos:
		if String(ef["ind"]) == "aprobacion":
			_m.fx.delta_aprobacion(float(ef["delta"]), "")
			_m.fx.anotar("aprobacion", String(_cfg()["texto_motivo"]), float(ef["delta"]))
		else:
			_m.fx.sumar_ind(String(ef["ind"]), float(ef["delta"]), String(_cfg()["texto_motivo"]))
	e.registrar_accion("red_social", {"idx": idx, "accion": accion_id, "mal": mal})
	return {"ok": true, "salio_mal": mal, "efectos": efectos}
