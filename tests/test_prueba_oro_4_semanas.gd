extends SceneTree
## Prueba de oro de Fase 0: misma semilla + mismas jugadas = misma huella SHA-256.


const ORO := "350e03305f9d9924d3cfa22957ca15f979e1a7aa52327711a6b48d42345b5baa"  # entrada 4 de la vitrina (29-dic-2026): las cartas de siempre de deporte, ciencia y cultura cuentan; oro regenerado


func _init() -> void:
	var datos := Datos.cargar_todo()
	var a := _simular_4_semanas(datos, 20260415)
	var b := _simular_4_semanas(datos, 20260415)
	var c := _simular_4_semanas(datos, 99999999)
	var ok := true
	ok = _check(a == b, "Misma semilla dio distinto resultado") and ok
	ok = _check(a != c, "Distinta semilla dio igual resultado") and ok
	ok = _check(a == ORO, "La huella ya no es la de referencia (%s); si el cambio es intencional, actualiza ORO" % a) and ok
	if ok:
		print("PRUEBA DE ORO SUPERADA (4 semanas / 28 días)")
		print("Huella determinista: ", a)
	quit(0 if ok else 1)


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error("FALLO: " + msg)
		print("FALLO: ", msg)
	return cond


func _simular_4_semanas(datos: Dictionary, semilla: int) -> String:
	var estado := EstadoSimulacion.new()
	estado.configurar(semilla, int(datos["leyes"]["hemiciclo"]["dias_por_turno"]), datos["leyes"])
	estado.etapa = "gobierno"
	var motor := MotorTurno.new()
	motor.inicializar(estado, datos["cartas"], datos["eventos"], datos["leyes"], datos["ministros"],
			{"regiones": datos["regiones"], "propuestas": datos["propuestas"]})
	motor.regiones.inicializar(estado, estado.ind("aprobacion"), "", 0.0)
	for _semana in range(4):
		motor.ejecutar_amanecer()
		motor.procesar_eventos_semana()
		motor.robar_mano(5)
		if not estado.mano.is_empty():
			motor.jugar_carta(0, "min_vivienda")
		motor.cerrar_turno()
	return estado.calcular_huella()
