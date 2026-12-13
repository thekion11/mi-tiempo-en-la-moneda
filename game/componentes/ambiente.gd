class_name Ambiente
extends RefCounted
## Ambiente de la semana en el día (§FB, dueño 12-dic-2026: «debemos agregar mas musica»): la fiesta del mapa vivo y las capas de música que
## dependen de la semana (cueca en Fiestas Patrias, tema tenso con la caja fiscal en zona crítica). Solo presentación.


static func fiesta(mapa: MapaChile, motor: MotorTurno, f: String) -> void:
	## La llama PantallaDia en cada refresco con la fiesta de la semana («patrias», «navidad», …).
	mapa.poner_fiesta(f)
	var e := motor.estado
	Musica.fiestas(f == "patrias")
	Musica.crisis_fiscal(e.etapa == "gobierno" and e.ind("fiscal") < float(motor.catalogo_leyes["dinamica"]["fiscal_critico"]))
