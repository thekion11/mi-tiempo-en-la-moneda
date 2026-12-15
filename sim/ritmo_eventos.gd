class_name RitmoEventos
extends RefCounted
## Ritmo de los eventos de gobierno (14-dic-2026; el dueño: «muchas cosas juntas», mensajes directos). Todas las fuentes de eventos que no
## tienen fecha comparten un solo presupuesto semanal de «fichas» (data/leyes.json › director_eventos › cupo_compartido):
## 1. Lo que tiene fecha o lo exige la ley (eventos programados, consecuencias, informe económico, Ley de Presupuestos, elecciones vecinas,
##    debates) sale siempre y no gasta fichas.
## 2. Lo urgente de los personajes (arcos y crisis de gabinete) sale siempre, pero cada aviso de pantalla gasta una ficha (se puede quedar
##    en deuda hasta `fichas_piso`): así deja menos espacio a lo opcional.
## 3. Lo opcional (agendas del elenco, voces regionales, jefes de instituciones y delegados, y el evento al azar del director) sale solo en una semana sin otro evento de
##    pantalla, con una ficha disponible y con probabilidad que sube con el silencio; pasadas silencio_max semanas sin nada, sale igual.
##    Las fuentes se turnan según sus cuotas: primero la que va más atrasada frente a su cuota (empates en el orden de los datos).
## También lleva la última semana con un evento de pantalla de cualquier fuente (el silencio que mira el cupo). Estado:
## estado.extra["ritmo"] = {f: fichas, u: última semana con pantalla, n: {fuente: eventos del cupo en este gobierno}, c: ciclo}.
## Sin estado fuera del guardado.

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección director_eventos › cupo_compartido de data/leyes.json.
	return (_ref.get_ref() as MotorTurno).catalogo_leyes["director_eventos"]["cupo_compartido"]


func st() -> Dictionary:
	## Estado del ritmo del gobierno en curso (se reinicia con cada gobierno).
	var _m: MotorTurno = _ref.get_ref()
	var s: Variant = _m.estado.extra.get("ritmo")
	if s == null or int(s["c"]) != _m.estado.ciclo:
		s = {"f": 0.0, "u": _m.eventos.semana_abs(), "n": {}, "c": _m.estado.ciclo}
		_m.estado.extra["ritmo"] = s
	return s


static func pantallas(evs: Array) -> int:
	## Eventos de pantalla completa de una lista (los avisos «menores» no cuentan).
	var n := 0
	for e in evs:
		if not e.get("menor", false):
			n += 1
	return n


func cupo(ocurridos: Array, urgentes: Array, grupo: Dictionary) -> Array[Dictionary]:
	## Paso 2 del turno de gobierno, después de lo que tiene fecha y de lo urgente (`urgentes`, ya en `ocurridos`): suma las fichas de la
	## semana, cobra las de lo urgente y, si toca, abre el cupo opcional. Las agendas avanzan y las voces vencen cada semana igual.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var s := st()
	_m.mod.agendas.avanzar()
	_m.mod.voz.vencer()
	var f := minf(float(c["fichas_tope"]), float(s["f"]) + float(c["fichas_semana"])) - float(pantallas(urgentes))
	s["f"] = maxf(float(c["fichas_piso"]), f)
	var res: Array[Dictionary] = []
	if pantallas(ocurridos) > 0:
		return res
	var cfg_d: Dictionary = _m.catalogo_leyes["director_eventos"]
	var ahora := _m.eventos.semana_abs()
	var silencio := ahora - int(s["u"])
	var forzado := silencio >= int(cfg_d["silencio_max"])
	if not forzado:
		if float(s["f"]) < 1.0:
			return res
		var p := minf(float(cfg_d["prob_max"]), float(c["prob_semana"]) + float(cfg_d["ajuste_silencio"]) * float(maxi(0, silencio - int(cfg_d["silencio_libre"]))))
		if _m.rng.randf() >= p:
			return res
	var n: Dictionary = s["n"]
	for fuente in _orden(c, n):
		var evs := _abrir(String(fuente), ocurridos, grupo)
		if not evs.is_empty():
			n[fuente] = int(n.get(fuente, 0)) + 1
			s["f"] = maxf(float(c["fichas_piso"]), float(s["f"]) - float(pantallas(evs)))
			return evs
	return res


func _orden(c: Dictionary, n: Dictionary) -> Array:
	## Fuentes del cupo de la más atrasada frente a su cuota a la menos (empates en el orden de los datos).
	var cu: Dictionary = c["cuotas"]
	var total := 1.0
	for k in n:
		total += float(n[k])
	var orden: Array = (c["orden"] as Array).duplicate()
	var atraso := {}
	for k in orden:
		atraso[k] = float(cu.get(k, 0.0)) * total - float(n.get(k, 0))  # una fuente sin cuota va al final
	var pos := {}
	for i in range(orden.size()):
		pos[orden[i]] = i
	orden.sort_custom(func(a: Variant, b: Variant) -> bool: return float(atraso[a]) > float(atraso[b]) or (float(atraso[a]) == float(atraso[b]) and int(pos[a]) < int(pos[b])))
	return orden


func _abrir(fuente: String, ocurridos: Array, grupo: Dictionary) -> Array[Dictionary]:
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	match fuente:
		"agenda":
			res = _m.mod.agendas.disparar(ocurridos)
		"voz":
			res = _m.mod.voz.eventos_semana(ocurridos)
		"estado":  # jefes de instituciones y delegados (agendas con «empuje»: AutoridadesEstado, DelegadosPresidenciales)
			res = _m.mod.agendas.disparar(ocurridos, true)
		"exterior":
			res = _m.mod.exterior.incidente(ocurridos)
		"azar":
			var elegido := _m.eventos.director.elegir_en_cupo(grupo)
			if not elegido.is_empty():
				res.append(_m.eventos.aplicar_evento(elegido))
	return res


func cerrar_semana(ocurridos: Array) -> void:
	## Al final del paso 2: si la semana tuvo un evento de pantalla, el silencio vuelve a cero.
	if pantallas(ocurridos) > 0:
		st()["u"] = (_ref.get_ref() as MotorTurno).eventos.semana_abs()
