class_name LiberarMotor
extends RefCounted
## Libera los ciclos de referencias de un MotorTurno. Los sub-motores (cartas, agenda, balas, piso…) guardan `m`/`_m` apuntando al motor y el motor los guarda a ellos:
## GDScript no libera los ciclos de RefCounted, así que cada partida armada dejaba su motor, su estado y sus catálogos en memoria para siempre.
## Se llama al terminar de usar la partida (MotorTurno.cerrar): después el motor ya no se puede usar. No cambia el estado ni el guardado.

const CAMPOS_MOTOR := ["m", "_m"]  # nombre del campo con que un sub-motor guarda el motor
const PROFUNDIDAD := 3  # motor → sub-motor → sus ayudantes (p. ej. MotorEventos → DirectorEventos)


static func liberar(motor: RefCounted) -> void:
	## Corta los ciclos motor ↔ sub-motores (y el Callable de los pisos regionales) para que Godot libere la partida; el motor no se puede usar después.
	var vistos := {}
	if motor is MotorTurno:
		LineasReales.olvidar((motor as MotorTurno).estado)  # cachés de las líneas reales de Metro de esta partida
	_soltar(motor, PROFUNDIDAD, vistos)


static func _soltar(obj: Object, nivel: int, vistos: Dictionary) -> void:
	if obj == null or nivel < 0 or vistos.has(obj.get_instance_id()):
		return
	vistos[obj.get_instance_id()] = true
	for prop in obj.get_property_list():
		var nombre := String(prop["name"])
		if (int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		var v: Variant = obj.get(nombre)
		if v is Callable and (v as Callable).is_valid():
			obj.set(nombre, Callable())  # p. ej. regiones.proveedor_pisos apunta a un método del piso ideológico
		elif v is RefCounted and not (v is Resource):
			if CAMPOS_MOTOR.has(nombre):
				obj.set(nombre, null)  # corta el ciclo sub-motor → motor
			else:
				_soltar(v, nivel - 1, vistos)
