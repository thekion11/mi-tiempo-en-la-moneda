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
	for k in _cfg()["indicadores_foto"]:
		f[k] = float(est.indicadores.get(String(k), 0.0))
	for ev in eventos:
		if not bool(ev.get("menor", false)) and String(ev.get("titulo", "")) != "" and not ev.has("informe") and not ev.has("ley_presupuestos") \
				and not bool(ev.get("memoria", false)):  # un aviso de memoria (EscenarioEventos) no es tema de publicaciones ni de bromas
			f["titular"] = String(ev["titulo"])
			break
	_contexto(f, eventos)
	var sem := _m.eventos.semana_abs()
	var rec := {}  # plantilla -> semana en que salió, solo las de las últimas sin_repetir_semanas (R1-contenido)
	var rec_ant: Dictionary = _m.estado.redes.get("rec", {})
	for k in rec_ant:
		if sem - int(rec_ant[k]) < int(_cfg().get("sin_repetir_semanas", 0)) and int(rec_ant[k]) != sem:
			rec[k] = int(rec_ant[k])
	_m.estado.redes = {"semana": sem, "usadas": 0, "hechas": [], "foto": f, "rec": rec}
	for p in muro():
		rec[String(p["pid"])] = sem
	_m.mod.tendencia.semana(eventos)  # tendencia del día (15-dic-2026)


func _contexto(f: Dictionary, eventos: Array) -> void:
	## Lo que las plantillas con variantes miran de la semana (R1-contenido): «cat», la categoría de la última carta jugada (en las
	## últimas ventana_carta_turnos semanas de la misma etapa); «ministro», el alias del ministro de esa cartera en el gabinete; «region»,
	## cómo se nombra la región del primer evento con región de la semana o, si no hay, la de esa carta («el Maule»).
	var _m: MotorTurno = _ref.get_ref()
	var est := _m.estado
	var carta: Dictionary = {}
	var ra := est.registro_acciones
	for i in range(ra.size() - 1, -1, -1):
		var a: Dictionary = ra[i]
		if String(a["etapa"]) != est.etapa or int(a["turno"]) < est.turno_actual - int(_cfg().get("ventana_carta_turnos", 0)):
			break
		if String(a["tipo"]) == "carta":
			carta = _m._cartas_por_id.get(String(a["detalle"].get("id", "")), {})
			break
	f["cat"] = String(carta.get("categoria", ""))
	f["ministro"] = ""
	if f["cat"] != "":
		var g: Array = est.gabinete.duplicate()
		g.sort()
		for id in g:
			var mi: Dictionary = _m.catalogo_ministros.get(String(id), {})
			if String(mi.get("categoria_afin", "")) == String(f["cat"]):
				f["ministro"] = String(mi.get("alias", ""))
				break
	var rid := ""
	for ev in eventos:
		if ev.get("region") is String and String(ev["region"]) != "":
			rid = String(ev["region"])
			break
	if rid == "" and carta.get("meta") is Dictionary:
		rid = String((carta["meta"] as Dictionary).get("region_id", "")) if (carta["meta"] as Dictionary).get("region_id") is String else ""
	f["region"] = String(_m.mod.voz.datos.get("regiones", {}).get(rid, {}).get("lugar", "")) if rid != "" else ""


func _foto() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	return _m.estado.redes.get("foto", {}) if int(_m.estado.redes.get("semana", -1)) == _m.eventos.semana_abs() else {}


func _cumple(cuando: Dictionary, f: Dictionary) -> bool:
	var e := (_ref.get_ref() as MotorTurno).estado
	if cuando.has("etapas") and not (cuando["etapas"] as Array).has(e.etapa):
		return false
	if cuando.has("ind"):
		var x := float(f.get(String(cuando["ind"]), 0.0))
		if cuando.has("bajo") and x >= float(cuando["bajo"]):
			return false
		if cuando.has("alto") and x <= float(cuando["alto"]):
			return false
	if bool(cuando.get("evento", false)) and String(f.get("titular", "")) == "":
		return false
	if cuando.has("cat") and String(f.get("cat", "")) != String(cuando["cat"]):
		return false
	for k in ["ministro", "region"]:
		if bool(cuando.get(k, false)) and String(f.get(k, "")) == "":
			return false
	return true


func muro() -> Array[Dictionary]:
	## Publicaciones de la semana (solo lectura): [{idx, autor, usuario, tipo, tono, texto, respondida}]. Las mismas para la misma semilla, semana y
	## situación; sin repetir plantilla ni autor dentro de la semana.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	var f := _foto()
	if not activa() or f.is_empty():
		return res
	var cfg := _cfg()
	var e := _m.estado
	_azar.seed = Huella.fnv32("%d:%d:redes" % [e.semilla, _m.eventos.semana_abs()])
	var todas: Array = (cfg["plantillas"] as Array).filter(func(p: Dictionary) -> bool: return _cumple(p.get("cuando", {}), f))
	var rec: Dictionary = e.redes.get("rec", {})  # sin repetir plantilla en sin_repetir_semanas: primero las frescas, después las más viejas
	var sem := _m.eventos.semana_abs()  # las de esta misma semana son las del muro de hoy: no cuentan (el muro no cambia en la semana)
	var candidatas: Array = todas.filter(func(p: Dictionary) -> bool: return int(rec.get(String(p["id"]), sem)) == sem)
	var viejas: Array = todas.filter(func(p: Dictionary) -> bool: return int(rec.get(String(p["id"]), sem)) != sem)
	viejas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(rec[String(a["id"])]) < int(rec[String(b["id"])]))
	var autores: Array = (cfg["autores"] as Array).duplicate()
	var hechas: Array = e.redes.get("hechas", [])
	while res.size() < int(cfg["publicaciones_por_semana"]) and not (candidatas.is_empty() and viejas.is_empty()):
		var p: Dictionary = candidatas.pop_at(_azar.randi_range(0, candidatas.size() - 1)) if not candidatas.is_empty() else viejas.pop_front()
		var del_tipo: Array = autores.filter(func(a: Dictionary) -> bool: return (p["autores"] as Array).has(String(a["tipo"])))
		if del_tipo.is_empty():
			continue
		var a: Dictionary = del_tipo[_azar.randi_range(0, del_tipo.size() - 1)]
		autores.erase(a)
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
