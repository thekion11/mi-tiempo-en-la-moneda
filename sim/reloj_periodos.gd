class_name RelojPeriodos
extends RefCounted
## Fecha exacta de cada entrada del registro de acciones: cada periodo de la carrera cuenta sus semanas desde 1, así que al empezar uno se
## anota desde qué entrada corre y cuántos días de carrera ya estaban cerrados. Lo lee «Tu red» (game/componentes/red_crecimiento.gd).


static func marcar(e: EstadoSimulacion) -> void:
	## El periodo que empieza: posición en el registro y días de carrera cerrados.
	e.periodos_registro.append([e.registro_acciones.size(), e.dias_carrera if e.ciclo > 1 else 0])


static func base(e: EstadoSimulacion, i: int) -> int:
	## Días de carrera ya cerrados al hacer la entrada `i` del registro.
	var b := 0
	for p in e.periodos_registro:
		if int(p[0]) > i:
			break
		b = int(p[1])
	return b
