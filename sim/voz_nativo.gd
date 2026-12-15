class_name VozNativo
extends RefCounted
## Ruta nativa (C++, clase NucleoVoz; docs/NATIVO.md) del pase de las voces regionales (VozRegional._pase). Dueño, 15-dic-2026: «Reescribir
## en C++» (para bajar la semana de 2 ms a menos de 1 ms). Mismo resultado bit a bit que la ruta GDScript, que sigue intacta y es la única en
## web y donde no hay binario. En C++ van el trato de las cartas nuevas, la relación de partida (VozBases) con la deriva de cada autoridad y
## las cuentas de los efectos; aquí quedan el relevo, las obras, aplicar los efectos (aprobación regional, cohesión), los delegados y las
## declaraciones, que tocan otros módulos.

var _nat: Object = null
var _datos_de: Variant = null  # datos (data/regiones_voz.json) con que se configuró el núcleo


func _nucleo(v: VozRegional) -> Object:
	if is_same(_datos_de, v.datos):
		return _nat
	_datos_de = v.datos
	_nat = null
	var o: Object = Nativo.crear("NucleoVoz")
	if o == null:
		return null
	var nalc := PackedInt32Array()
	for i in range(v.ids.size()):
		nalc.append((v.alc[i] as Array).size())
	var fijos := [v.g_eco, v.g_inst, v.g_pid, v.g_sens, v.a_eco, v.a_inst, v.a_pid, v.a_sens]
	if bool(o.call("configurar", v.cfg(), fijos, nalc, v.ids, v.idx, v._perfil)):
		_nat = o
	return _nat


func pase(v: VozRegional, ahora: int) -> bool:
	## = VozRegional._pase por la ruta nativa; false si no hay ruta nativa (sin binario, SIM_SIN_NATIVO=1 o datos que el núcleo no sabe
	## tratar): entonces sigue la ruta GDScript.
	var nat := _nucleo(v)
	if nat == null:
		return false
	var _m: MotorTurno = v.m
	var e := _m.estado
	var s: Dictionary = e.extra["voz_regional"]
	v.eventos.relevo(s)
	var d := v._contar_obras(s, ahora, true)
	var reg := e.registro_acciones
	var desde := int(s["cur"])
	if desde > reg.size():
		desde = 0  # gobierno nuevo: el registro empezó de nuevo
	var pc := _m.mod.reg_idx.posiciones(reg, "carta")  # solo las cartas nuevas, en orden (IndiceRegistro)
	var pb := String(e.partido.get("partido_base", ""))
	var pe := float(e.partido.get("eje_eco", 0.0))
	var pin := float(e.partido.get("eje_inst", 0.0))
	nat.call("trato", s, reg, pc, IndiceRegistro.desde_pos(pc, desde), ahora, d, _m._cartas_por_id, pe, pin, e.coalicion, pb)
	var r: Array = nat.call("efectos", s, e.coalicion, pb)  # = VozRegional._efectos: [deltas, ¿alguno?, cooperación, aliados, cohesión]
	if bool(r[1]):
		_m.regiones.aplicar_por_region(e, r[0])
	s["coop"] = r[2]
	if int(r[3]) > 0:
		_m.fx.sumar_ind("cohesion", float(r[4]), "la relación con tus gobernadores")
	_m.mod.delegados.pase(s)  # delegados presidenciales: aprobación, obras y trato con el gobernador
	v.eventos.declarar(s, ahora)
	s["armar"] = true  # la cola de eventos se arma cuando haya cupo (VozRegionalEventos.semana)
	return true
