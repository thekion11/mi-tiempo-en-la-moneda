extends SceneTree
## §DF: cambiar cartas, impuestos con control simple, +50 % de aprobación en cartas positivas y visitas de Estado más fáciles.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _motor(datos: Dictionary) -> MotorTurno:
	var estado := EstadoSimulacion.new()
	estado.configurar(20261204, int(datos["leyes"]["hemiciclo"]["dias_por_turno"]), datos["leyes"])
	estado.etapa = "gobierno"
	var motor := MotorTurno.new()
	motor.inicializar(estado, datos["cartas"], datos["eventos"], datos["leyes"], datos["ministros"], {"regiones": datos["regiones"], "propuestas": datos["propuestas"]})
	motor.regiones.inicializar(estado, estado.ind("aprobacion"), "", 0.0)
	motor.ejecutar_amanecer()
	motor.robar_mano(5)
	return motor


func _init() -> void:
	var datos := Datos.cargar_todo()
	var m := _motor(datos)
	var aj: MotorAjustes = m.mod.ajustes
	var pa := m.estado.pa_actual
	var sale := String(m.estado.mano[0]["id"])
	var r := aj.cambiar_carta(0)
	_check(bool(r["ok"]), "se puede cambiar una carta")
	_check(m.estado.pa_actual == pa - 1, "cambiar cuesta 1 movimiento")
	_check(m.estado.mano.size() == 5, "la mano se rellena")
	_check(m.estado.descarte.has(sale), "la carta cambiada va al descarte")
	aj.cambiar_carta(0)
	_check(not bool(aj.cambiar_carta(0)["ok"]), "tope de 2 cambios por semana")
	var fiscal := m.estado.ind("fiscal")
	var ri := aj.mover_impuestos(1)
	_check(bool(ri["ok"]) and aj.nivel_impuestos() == 1, "subir impuestos")
	_check(m.estado.ind("fiscal") > fiscal, "subir impuestos mejora lo fiscal")
	_check(not bool(aj.mover_impuestos(1)["ok"]), "hay espera entre cambios de impuestos")
	var v: Dictionary = datos["leyes"]["mundo"]["visita"]
	_check(int(v["costo_movimientos"]) == 1 and int(v["semanas_entre_visitas"]) <= 8, "visitas de Estado más fáciles (§DF: 1 movimiento; §R12: cada 8 semanas y el doble de efecto)")
	_check(float(datos["leyes"]["dinamica"]["mult_aprobacion_positiva_cartas"]) == 1.5, "cartas positivas +50 %")
	if _fallos == 0:
		print("PRUEBA DE AJUSTES SUPERADA")
	quit(1 if _fallos > 0 else 0)
