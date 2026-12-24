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
	if (_nat if _nat_visto else _nativo(c)) != null:  # = las cuentas de abajo, en C++: -1 no se abre, -2 se abre sin sortear y, si no, se sortea con esa probabilidad
		var e := _m.estado
		var pn: float = _nat.cupo(s, ocurridos, urgentes, e.dias_carrera / e.dias_por_turno + e.turno_actual)
		if pn == -1.0 or (pn >= 0.0 and _m.rng.randf() >= pn):
			var nada: Array[Dictionary] = []
			return nada
		return _abrir_cupo(c, s, ocurridos, grupo, _nat.orden(s["n"]))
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
	return _abrir_cupo(c, s, ocurridos, grupo, _orden(c, s["n"]))


func _abrir_cupo(c: Dictionary, s: Dictionary, ocurridos: Array, grupo: Dictionary, orden: Array) -> Array[Dictionary]:
	## Con el cupo abierto: la primera fuente, en `orden`, que trae algo.
	var n: Dictionary = s["n"]
	var larga := CrisisLargas.en_cupo(_ref.get_ref())  # §C5-3: una crisis larga que ya toca usa el cupo de la semana; no agrega eventos
	if not larga.is_empty():
		n["reserva"] = int(n.get("reserva", 0)) + 1  # sus capítulos son contenido escrito: gastan la cuota de la reserva, no la de las agendas
		s["f"] = maxf(float(c["fichas_piso"]), float(s["f"]) - float(pantallas(larga)))
		return larga
	for fuente in orden:
		var evs := _abrir(String(fuente), ocurridos, grupo)
		if not evs.is_empty():
			n[fuente] = int(n.get(fuente, 0)) + 1
			s["f"] = maxf(float(c["fichas_piso"]), float(s["f"]) - float(pantallas(evs)))
			return evs
	var res: Array[Dictionary] = []
	return res


var _nat: Object = null  # NucleoEventos configurado para el cupo, o null: ruta GDScript
var _nat_visto := false


func releer_configuracion() -> void:
	## La ruta nativa compila la configuración del cupo una vez; quien la cambie a mitad de partida (pruebas) llama a esto para releerla.
	_nat_visto = false


func _nativo(c: Dictionary) -> Object:
	if not _nat_visto:
		_nat_visto = true
		var _m: MotorTurno = _ref.get_ref()
		_nat = _m.eventos.nativo()
		if _nat != null and not bool(_nat.configurar_ritmo(c, _m.catalogo_leyes["director_eventos"])):
			_nat = null  # datos que la ruta nativa no conoce: sigue la de GDScript
	return _nat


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
		"reserva":  # R1-contenido: familias que casi no salían
			res = _reserva(st(), grupo)
		"azar":
			var elegido := _m.eventos.director.elegir_en_cupo(grupo)
			if not elegido.is_empty():
				res.append(_m.eventos.aplicar_evento(elegido))
	return res


func hay_lugar(fuente: String, con_ficha: bool = false) -> bool:
	## Fuentes que abren solas pero comparten las cuotas del cupo («conflicto»: movilizaciones y casos de corrupción, ronda 14): ¿puede
	## abrirse algo hoy? Con al menos una ficha y la fuente no adelantada frente a su cuota (cuotas › fuente; sin cuota, sin límite).
	var cu: Dictionary = cfg()["cuotas"]
	if conflicto_abierto():
		return false
	var s := st()
	if con_ficha and float(s["f"]) + float(cfg()["fichas_semana"]) < 1.0:  # lo que sale por sorteo (choques) espera una ficha, contando la de esta semana (R14-equilibrio)
		return false
	if not cu.has(fuente):
		return true
	var n: Dictionary = s["n"]
	var total := 1.0
	for k in n:
		total += float(n[k])
	return float(cu[fuente]) * total - float(n.get(fuente, 0)) > 0.0


func conflicto_abierto() -> bool:
	## ¿Hay un conflicto en curso? Una movilización, un caso de corrupción, un choque entre ministros esperando respuesta o una crisis de
	## gabinete: mientras dura, no empieza otro (ritmo, ronda 14).
	var _m: MotorTurno = _ref.get_ref()
	return not _m.mod.movil.activa().is_empty() or not _m.mod.casos.abierto().is_empty() or not _m.mod.choques.pendiente().is_empty() \
			or not _m.mod.crisis_gab.crisis().is_empty()


func contar(fuente: String, fichas: int = 0) -> void:
	## Anota en el cupo un evento de una fuente que abrió sola (hay_lugar). Si abrió antes del cupo, sus fichas se cobran con lo urgente de la
	## semana; si abrió después (choques entre ministros), `fichas` las cobra aquí (con deuda hasta fichas_piso).
	var s := st()
	var n: Dictionary = s["n"]
	n[fuente] = int(n.get(fuente, 0)) + 1
	if fichas > 0:
		s["f"] = maxf(float(cfg()["fichas_piso"]), float(s["f"]) - float(fichas))


func _reserva(s: Dictionary, grupo: Dictionary) -> Array[Dictionary]:
	## Reserva del contenido escrito que casi no salía (R1-contenido, 22-dic-2026; antes ministerio, cadenas, medios, vecinos y comisiones
	## salían menos de una vez por mandato: el evento al azar del cupo las sorteaba entre todas). Es una fuente más del cupo compartido, con
	## su cuota: no agrega eventos a la semana. Si pasaron `cada_semanas` desde la última, trae un evento de una familia de su `orden` (la más
	## atrasada frente a su cuota en este gobierno primero, como _orden); si no, nada y el cupo pasa a la fuente siguiente. Estado: s.r
	## (semana de la última) y s.rf ({familia: veces en este gobierno}).
	var res: Array[Dictionary] = []
	var r: Variant = cfg().get("reserva")
	var _m: MotorTurno = _ref.get_ref()
	var ahora := _m.eventos.semana_abs()
	if r == null or ahora - int(s.get("r", -int(r["cada_semanas"]))) < int(r["cada_semanas"]):
		return res
	var nf: Dictionary = s.get("rf", {})
	for fam in _orden(r, nf):
		var elegido := _m.eventos.director.elegir_reserva(grupo, String(fam), float(r["mult_raiz_cadena"]))
		if not elegido.is_empty():
			s["r"] = ahora
			nf[fam] = int(nf.get(fam, 0)) + 1
			s["rf"] = nf
			res.append(_m.eventos.aplicar_evento(elegido))
			return res
	return res


func cerrar_semana(ocurridos: Array) -> void:
	## Al final del paso 2: si la semana tuvo un evento de pantalla, el silencio vuelve a cero.
	if pantallas(ocurridos) > 0:
		st()["u"] = (_ref.get_ref() as MotorTurno).eventos.semana_abs()
