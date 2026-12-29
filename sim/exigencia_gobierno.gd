class_name ExigenciaGobierno
extends RefCounted
## Ronda 7 de la revisión (22-dic-2026, dueño: «decisiones con costo real», docs/DECISIONES.md §R7). Tres presiones de la etapa de gobierno que
## antes no existían o no pesaban, todas con cifras en data/leyes.json › exigencia (ILUSTRATIVAS):
## 1. Ciclo económico y choques externos: el crecimiento y el cobre oscilan en un ciclo largo con fase propia de cada partida, y cada gobierno
##    recibe de 1 a 3 choques (cobre, recesión mundial, alza de tasas, petróleo o un auge) repartidos en varias semanas, con aviso.
## 2. Estrés fiscal: con la caja vacía varias semanas llega un recorte obligado (aprobación, capital y cohesión a cambio de caja); si además
##    la deuda está alta, una crisis de deuda (riesgo país, tasas y dólar al alza). Y una regla de ahorro: la caja sobre `ahorro.umbral` se
##    traspasa en parte al FEES, la única forma de llenarlo sin pasar de 100.
## 3. Reglas por dificultad: `regla(clave, defecto)` lee leyes.json › dificultad › niveles › <nivel> › reglas (Congreso más duro, más crisis,
##    choques más fuertes) para que cada nivel cambie las reglas y no solo multiplicadores (normal, desde el 29-dic-2026: un escalón antes de difícil).
## También avisa del legado unas semanas antes de que empiece a cobrar (MotorMandato.evaluar_legado lo cobra de a poco).
## Todo el azar sale de la semilla y la semana (Huella), sin consumir el azar de la partida. Estado: estado.extra["exig"] = {c: ciclo,
## choques: [[id, semana_inicio]], vacia: semanas con caja vacía, ult_recorte, ult_deuda}.

const MODULO := "exig"
const _NADA := {}

var _ref: WeakRef
var _avisos: Array[Dictionary] = []  # avisos de esta semana (los arma el amanecer y los entrega eventos_semana)


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección leyes.json › exigencia ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("exigencia", _NADA)


func regla(clave: String, defecto: Variant) -> Variant:
	## Regla de la dificultad de la partida (leyes.json › dificultad › niveles › <nivel> › reglas › clave) o `defecto`.
	var _m: MotorTurno = _ref.get_ref()
	return regla_de(_m.catalogo_leyes, _m.estado, clave, defecto)


static func regla_de(leyes: Dictionary, estado: EstadoSimulacion, clave: String, defecto: Variant) -> Variant:
	## Igual que regla(), para quien solo tiene las leyes y el estado (MotorLegal).
	## Un gobierno de época en la dificultad por defecto sigue sin reglas: su exigencia ya viene de sus propias crisis y los choques son de hoy.
	var d: Dictionary = leyes.get("dificultad", _NADA)
	if d.is_empty():
		return defecto
	var nivel := String(estado.partido.get("dificultad", d["defecto"]))
	if nivel == String(d["defecto"]) and estado.partido.get("escenario") is Dictionary and String(estado.partido["escenario"].get("id", "")).begins_with(Epoca.PREFIJO):
		return defecto
	var niv: Dictionary = d["niveles"].get(nivel, _NADA)
	return (niv.get("reglas", _NADA) as Dictionary).get(clave, defecto)


func _st() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var s: Variant = _m.estado.extra.get(MODULO)
	if s == null or int(s["c"]) != _m.estado.ciclo:
		s = {"c": _m.estado.ciclo, "choques": _sortear_choques(), "vacia": 0, "ult_recorte": -1000, "ult_deuda": -1000}
		_m.estado.extra[MODULO] = s
	return s


func _h(texto: String) -> int:
	## Número del azar propio: semilla de la partida + texto (no consume el azar del motor).
	return Huella.mezcla32(Huella.fnv32("%d:%s" % [(_ref.get_ref() as MotorTurno).estado.semilla, texto]))


# ---------------------------------------------------------------- choques externos
func _sortear_choques() -> Array:
	## Choques de este gobierno: cuántos (por_gobierno + regla «choques_extra»), cuáles (por peso) y en qué semana, separados entre sí.
	var _m: MotorTurno = _ref.get_ref()
	var c: Dictionary = cfg().get("choques", _NADA)
	if c.is_empty():
		return []
	var rango: Array = c["por_gobierno"]
	var base := "choques:%d" % _m.estado.ciclo
	var n := int(rango[0]) + _h(base + ":n") % (int(rango[1]) - int(rango[0]) + 1) + int(regla("choques_extra", 0))
	var lista: Dictionary = c["lista"]
	var ids: Array = lista.keys()
	ids.sort()
	var total := 0.0
	for id in ids:
		total += float(lista[id]["peso"])
	var res: Array = []
	var desde := int(c["primera_semana"])
	var hasta := int(c["ultima_semana"])
	var sep := int(c["separacion"])
	for i in range(n):
		var x := float(_h("%s:t%d" % [base, i]) % 10000) / 10000.0 * total
		var elegido := String(ids[-1])
		for id in ids:
			x -= float(lista[id]["peso"])
			if x < 0.0:
				elegido = String(id)
				break
		var hueco := maxi(1, (hasta - desde) / maxi(1, n))
		var sem := desde + i * hueco + _h("%s:s%d" % [base, i]) % maxi(1, hueco - sep / 2)
		res.append([elegido, sem])
	return res


func _choques(_m: MotorTurno, s: Dictionary, turno: int) -> void:
	var lista: Dictionary = cfg()["choques"]["lista"]
	for ch in s["choques"]:
		var ini := int(ch[1])
		if turno < ini:
			continue
		var d: Dictionary = lista.get(String(ch[0]), _NADA)
		if d.is_empty():
			continue
		var semanas := int(d["semanas"])
		if turno >= ini + semanas:
			continue
		var mult := float(regla("choques_mult", 1.0))  # solo se consulta con un choque en curso
		var paso := {}
		for k in d["total"]:
			paso[k] = float(d["total"][k]) * mult / float(semanas)
		_m.economia.ajustar(paso)
		if turno == ini:
			_m.estado.registrar_accion("choque_economico", {"id": String(ch[0])}, true)
			_avisos.append({"id": "exig_choque_%s_%d" % [String(ch[0]), _m.eventos.semana_abs()], "titulo": String(d["titulo"]), "descripcion": String(d["texto"]),
					"hora": "08:30", "votacion": null, "efectos": [], "menor": false})


func _ciclo(_m: MotorTurno) -> void:
	## Ciclo largo: empuja el crecimiento y el cobre con una onda de periodo y fase propios de la partida (la media del indicador no cambia:
	## el empuje semanal desplaza su punto de equilibrio en ± amplitud / reversión).
	var c: Dictionary = cfg().get("ciclo", _NADA)
	if c.is_empty():
		return
	var e := _m.estado
	var sem := float(e.dias_carrera / e.dias_por_turno + e.turno_actual)  # = semana_abs()
	var inds: Dictionary = c["indicadores"]
	if e.semilla != _cic_sem or not is_same(c, _cic_cfg):  # periodo y fase dependen solo de la semilla: se calculan una vez (§R12-R14 rendimiento)
		_cic = {}
		for k in c["indicadores"]:
			var d: Dictionary = c["indicadores"][k]
			_cic[k] = [float(int(d["periodo_min"]) + _h("ciclo:" + String(k)) % (int(d["periodo_max"]) - int(d["periodo_min"]) + 1)), float(_h("fase:" + String(k)) % 10000) / 10000.0]
		_cic_sem = _m.estado.semilla
		_cic_cfg = c
	var deltas := {}
	for k in inds:
		var pf: Array = _cic[k]
		deltas[k] = float(inds[k]["amplitud"]) * sin(TAU * (sem / float(pf[0]) + float(pf[1])))
	_m.economia.ajustar(deltas)


var _cic_sem := -1  # caché de _ciclo: semilla y sección de leyes con que se calcularon {indicador: [periodo, fase]}
var _cic_cfg: Dictionary = {}
var _cic := {}


# ---------------------------------------------------------------- caja, deuda y ahorro
func _aplicar(_m: MotorTurno, efectos: Array, texto: String) -> void:
	for ef in efectos:
		_m.fx.sumar_ind(String(ef["ind"]), float(ef["delta"]), texto)


func _fiscal(_m: MotorTurno, s: Dictionary, turno: int) -> void:
	var f: Dictionary = cfg().get("fiscal", _NADA)
	if f.is_empty():
		return
	var e := _m.estado
	var caja := e.ind("fiscal")
	s["vacia"] = int(s["vacia"]) + 1 if caja <= float(f["umbral_caja"]) else 0
	var cd: Dictionary = f["crisis_deuda"]
	# §R12: con la deuda alta basta una caja baja (no vacía) para que las clasificadoras bajen la nota
	s["baja"] = int(s.get("baja", 0)) + 1 if caja <= float(cd.get("umbral_caja", f["umbral_caja"])) else 0
	var lim := int(f["semanas_caja_vacia"])
	var grave := false  # deuda sobre el umbral de la dificultad y sin crisis reciente: solo se mira con la caja mala varias semanas
	if int(s["baja"]) >= lim or int(s["vacia"]) >= lim:
		var deuda := _m.economia.valor("deuda") if _m.economia.tiene("deuda") else 0.0
		grave = deuda >= float(regla("deuda_crisis", cd["deuda_min"])) and turno - int(s["ult_deuda"]) >= int(cd["enfriamiento"])
	if int(s["baja"]) >= lim and grave:
		s["ult_deuda"] = turno
		s["ult_recorte"] = turno
		s["vacia"] = 0
		s["baja"] = 0
		_golpe(_m, cd, "crisis_deuda")
	elif int(s["vacia"]) >= lim:
		if grave:
			s["ult_deuda"] = turno
			s["ult_recorte"] = turno
			s["vacia"] = 0
			_golpe(_m, cd, "crisis_deuda")
		elif turno - int(s["ult_recorte"]) >= int(f["recorte"]["enfriamiento"]):
			s["ult_recorte"] = turno
			s["vacia"] = 0
			_golpe(_m, f["recorte"], "recorte_obligado")
	var ah: Dictionary = f.get("ahorro", _NADA)
	caja = e.ind("fiscal")
	if not ah.is_empty() and caja > float(ah["umbral"]):
		var t := minf((caja - float(ah["umbral"])) * float(ah["fraccion"]), float(ah["tope_semana"]))
		_m.fx.sumar_ind("fiscal", -t, String(ah["texto_motivo"]))
		var fees: Dictionary = _m.mod.fondo._st()
		fees["monto"] = float(fees["monto"]) + t
		fees["depositos"] = float(fees["depositos"]) + t


func _golpe(_m: MotorTurno, d: Dictionary, tipo: String) -> void:
	var mult := float(regla("golpes_fiscales_mult", 1.0))
	var efs: Array = []
	for ef in d["efectos"]:
		efs.append({"ind": ef["ind"], "delta": float(ef["delta"]) * (mult if float(ef["delta"]) < 0.0 else 1.0)})
	_aplicar(_m, efs, String(d["titulo"]))
	_m.economia.ajustar(d.get("economia", _NADA))
	if d.has("eco"):  # §R12: la crisis de deuda deja una secuela de varias semanas (desconfianza, intereses)
		var s := _st()
		if not s.has("eco"):
			s["eco"] = []
		for ec in d["eco"]:
			(s["eco"] as Array).append([String(ec["ind"]), float(ec["delta"]) * (mult if float(ec["delta"]) < 0.0 else 1.0), _m.estado.turno_actual + int(ec["semanas"]), String(d["titulo"])])
	_m.estado.registrar_accion(tipo, {"fiscal": _m.estado.ind("fiscal")}, true)
	_avisos.append({"id": "exig_%s_%d" % [tipo, _m.eventos.semana_abs()], "titulo": String(d["titulo"]), "descripcion": String(d["texto"]),
			"hora": "09:00", "votacion": null, "efectos": efs, "menor": false})


# ---------------------------------------------------------------- paso semanal
func amanecer() -> void:
	## Paso semanal de gobierno (después del FEES): ciclo, choques, estrés fiscal y regla de ahorro; deja los avisos de la semana.
	_avisos = []
	var _m: MotorTurno = _ref.get_ref()
	if cfg().is_empty() or _m.estado.etapa != "gobierno":
		return
	var s := _st()
	var turno := _m.estado.turno_actual
	_ciclo(_m)
	_choques(_m, s, turno)
	_secuelas(_m, s, turno)
	_fiscal(_m, s, turno)
	_aviso_legado(_m, turno)


func _secuelas(_m: MotorTurno, s: Dictionary, turno: int) -> void:
	## §R12: ecos semanales de la crisis de deuda ([indicador, delta, hasta_turno, motivo]) hasta su último turno.
	var eco: Array = s.get("eco", [])
	for i in range(eco.size() - 1, -1, -1):
		var x: Array = eco[i]
		if turno > int(x[2]):
			eco.remove_at(i)
		else:
			_m.fx.sumar_ind(String(x[0]), float(x[1]), String(x[3]))


func _aviso_legado(_m: MotorTurno, turno: int) -> void:
	## Aviso previo del legado: aviso_semanas antes de que empiece a cobrar, si quedan promesas pendientes.
	var lg: Dictionary = _m.catalogo_leyes["legado"].get("gradual", _NADA)
	if lg.is_empty():
		return
	for t in _m.mandato.turnos_legado():
		var cuotas := int(lg["cuotas"]) if int(t) < _m.mandato.turnos_mandato() else 1
		if turno == int(t) - cuotas - int(lg["aviso_semanas"]) + 1:
			if _m.estado.promesas_pendientes().is_empty():  # se pregunta solo la semana del aviso (antes cada semana armaba la lista; §R12-R14 rendimiento)
				return
			_m.estado.registrar_accion("legado_aviso", {"turno": int(t), "pendientes": _m.estado.promesas_pendientes().size()}, true)
			# aviso breve (recordatorio sin decisión): con las rondas 7 a 11 juntas las pantallas superaban un evento por semana (test_ritmo)
			_avisos.append({"id": "exig_legado_%d" % _m.eventos.semana_abs(), "titulo": String(lg["titulo_aviso"]), "descripcion": String(lg["texto_aviso"]),
					"hora": "10:00", "votacion": null, "efectos": [], "menor": true})


func premiar_agenda(finales: Array[Dictionary]) -> Array[Dictionary]:
	## §R7: cada ley de la agenda legislativa que se promulga devuelve capital político (agenda › capital_al_promulgar): sacar adelante
	## un mensaje del Ejecutivo fortalece al gobierno, así que legislar por la agenda rinde más que una carta y no hunde a quien lo hace.
	var _m: MotorTurno = _ref.get_ref()
	var premio := float(_m.catalogo_leyes["agenda"].get("capital_al_promulgar", 0.0))
	if premio > 0.0:
		for f in finales:
			if bool(f["aprobada"]):
				_m.fx.sumar_ind("capital", premio, String(_m.catalogo_leyes["agenda"]["texto_premio"]))
	return finales


func eventos_semana() -> Array[Dictionary]:
	## Avisos de la semana: choque externo, recorte obligado, crisis de deuda y aviso del legado (sin decisión; con fecha, no gastan fichas).
	var res: Array[Dictionary] = []
	res.assign(_avisos)
	_avisos = []
	return res
