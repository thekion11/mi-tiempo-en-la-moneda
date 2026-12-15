class_name DerivaPersonajes
extends RefCounted
## Pase de la profundidad de personajes (ProfundidadPersonajes): cada `pase_semanas` semanas de gobierno, todo el elenco deriva con
## sus tasas semanales compuestas en esas semanas (leyes.json › personajes_profundidad › deriva): la lealtad hacia su base más la
## afinidad con tu ideología, la relación hacia la lealtad, la ambición y la competencia hacia su base, y el humor se apaga (la crisis y
## la caja en rojo lo bajan). En el mismo pase se aplican los hechos cotidianos guardados desde el anterior (acumulados: cartas,
## delegaciones, agendas; solo el más repetido queda en la memoria) y se fija el ánimo de cada uno.

var _ref: WeakRef
var _p: WeakRef
var _obj_firma: int = 0  # firma de tu ideología con que se calcularon _obj (lealtad objetivo de cada personaje): cambia muy poco
var _obj: Dictionary = {}


func _init(p_motor: MotorTurno, p_prof: ProfundidadPersonajes) -> void:
	_ref = weakref(p_motor)
	_p = weakref(p_prof)


func _revisar_ideologia(_m: MotorTurno) -> void:
	## También se borra si cambia el catálogo de ministros (una figura del elenco nombrada ministra pasa a tener ficha de ministro).
	var firma := hash([_m.estado.partido.get("eje_eco", 0.0), _m.estado.partido.get("eje_inst", 0.0), _m.catalogo_ministros.size()])
	if firma != _obj_firma:
		_obj_firma = firma
		_obj = {}
		_k = {}


func objetivo(_m: MotorTurno, id: String, b: Dictionary) -> float:
	## Lealtad hacia la que tiende el personaje: su base más su afinidad con tu ideología (memoria por personaje mientras no cambie tu
	## ideología).
	var o: Variant = _obj.get(id)
	if o == null:
		var dmax := float(_m.catalogo_leyes["gabinete"]["identidad"]["distancia_max"])
		var por_afinidad := float((_p.get_ref() as ProfundidadPersonajes).cfg()["ficha"]["lealtad_por_afinidad"])
		o = clampf(float(b["lealtad"]) + por_afinidad * (FichasPersonajes.afinidad(b["perfil"], _m.estado.partido, dmax) - 0.5) * 2.0, 0.0, 100.0)
		_obj[id] = o
	return float(o)


static func paso(k: float, n: int) -> float:
	## Fracción que avanza en `n` semanas una deriva semanal de fracción `k`.
	return 1.0 - pow(1.0 - k, n)


func pase(_m: MotorTurno, n: int) -> void:
	## Pase de `n` semanas sobre todo el elenco (derivas semanales compuestas en n semanas) y los hechos cotidianos acumulados.
	var p: ProfundidadPersonajes = _p.get_ref()
	var senal := p.fijar_senales()
	var crisis := bool(senal[0])
	var sin_caja := bool(senal[1])
	var cf := p.cfg()
	var dv: Dictionary = cf["deriva"]
	var k_leal := paso(float(dv["lealtad_hacia_objetivo"]), n)
	var k_rel := paso(float(dv["relacion_hacia_lealtad"]), n)
	var k_amb := paso(float(dv["ambicion_hacia_base"]), n)
	var k_comp := paso(float(dv["competencia_hacia_base"]), n)
	var decae := pow(float(dv["humor_decae"]), n)
	var h_crisis := float(dv["humor_crisis"]) * n if crisis else 0.0
	var h_caja := float(dv["humor_sin_caja"]) * n if sin_caja else 0.0
	var hmax := float(dv["humor_max"])
	var rasgos: Dictionary = cf["rasgos"]
	_revisar_ideologia(_m)
	var todos: Dictionary = _m.estado.extra.get("personajes", ProfundidadPersonajes._NADA)
	var mt := p.meta()
	var acum: Dictionary = mt["acum"]
	mt["acum"] = {}
	var sem := _m.eventos.semana_abs()  # para la memoria (una vez por pase)
	var hcrisis := h_crisis != 0.0
	var hcaja := h_caja != 0.0
	for id in p.elenco():
		var stv: Variant = todos.get(id)
		var st: Dictionary = stv if stv != null else p.estado_de(id, true)
		if st.is_empty():
			continue
		st.erase("fuera")
		var kv: Variant = _k.get(id)
		var k: Array = kv if kv != null else _constantes(_m, id)  # [ambición base, competencia base, es de hacienda, lealtad objetivo]
		var leal := float(st["lealtad"])
		leal += (float(k[3]) - leal) * k_leal
		st["lealtad"] = leal
		var rel := float(st["relacion"])
		st["relacion"] = clampf(rel + (leal - rel) * k_rel, 0.0, 100.0)
		var amb := float(st["ambicion"])
		st["ambicion"] = amb + (float(k[0]) - amb) * k_amb
		var comp := float(st["competencia"])
		st["competencia"] = comp + (float(k[1]) - comp) * k_comp
		var hum := float(st["humor"]) * decae
		var hac := bool(k[2])
		if hcrisis or (hcaja and hac):
			var mult := float(rasgos.get(st["rasgo"], ProfundidadPersonajes._NADA).get("humor", 1.0))
			hum += h_crisis * mult + (h_caja * mult if hac else 0.0)
		st["humor"] = clampf(hum, -hmax, hmax)
		var ac: Variant = acum.get(id)
		if ac != null:
			var lista: Array = []
			var top := ""  # solo lo cotidiano más repetido del pase va a la memoria (cada recuerdo cuenta en el turno)
			var top_n := 0
			var top_x: Array = []
			for t in ac:
				var x: Array = ac[t]
				lista.append([t, x[0], x[1]])
				var c := int(x[0])
				if top == "" or c > top_n:
					top = t
					top_n = c
					top_x = x
			p.aplicar(st, lista, false)
			var ref := String(top_x[1])
			p.recordar_en(st, top, HechosPersonajes.titulo(_m, ref) if top_x.size() > 2 and bool(top_x[2]) else ref, sem)
		st["animo"] = p.animo_de(st, id)


var _k: Dictionary = {}  # id -> [ambición base, competencia base, es de hacienda, lealtad objetivo] (se borra si cambia tu ideología)


func _constantes(_m: MotorTurno, id: String) -> Array:
	var k: Variant = _k.get(id)
	if k == null:
		var b := FichasPersonajes.base(_m, id)
		k = [float(b["ambicion"]), float(b["competencia"]), String(b["categoria"]) == "hacienda", objetivo(_m, id, b)]
		_k[id] = k
	return k
