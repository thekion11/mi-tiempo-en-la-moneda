class_name CargoRegional
extends RefCounted
## Cargo de quien encabeza una región según la fecha de la partida (regiones_voz.json › textos › cargo_antes): en la Colonia, hasta
## 1785, un corregidor; desde 1786, un intendente de la Corona; entre la Junta de 1810 y la Constitución de 1833, un intendente de un
## régimen en transición; hasta el 13-jul-2021, un intendente nombrado por el Presidente; desde el 14-jul-2021, el gobernador regional
## electo (Ley 21.073). textos › personas_desde marca desde qué fecha la ficha de la región muestra a los personajes de hoy.


static func fecha(m: MotorTurno) -> String:
	## Fecha ISO de la semana en curso de la partida.
	return Time.get_date_string_from_unix_time(m.mod.ley_presupuestos.dia_semana())


static func _antes(textos: Dictionary, fecha_iso: String) -> Dictionary:
	for a in textos.get("cargo_antes", []):
		if fecha_iso <= String(a["hasta"]):
			return a
	return {}


static func gobernador(textos: Dictionary, fem: bool, fecha_iso: String) -> String:
	## «Gobernador regional de {region}» o el cargo de antes que rija en `fecha_iso` (ISO); antes de 1990, siempre en masculino.
	## Antes de personas_desde el `fem` viene del gobernador de hoy, que no existe en esa partida (repaso 29-dic-2026).
	var a := _antes(textos, fecha_iso)
	if not a.is_empty():
		return String(a["gobernadora" if fem and personas_de_hoy(textos, fecha_iso) else "gobernador"])
	return String(textos.get("cargo_gobernadora" if fem else "cargo_gobernador", ""))


static func nombra(textos: Dictionary, fecha_iso: String) -> String:
	## Quién pone al que encabeza la región en `fecha_iso`: «corona», «transicion» o «presidente»; "" con el gobernador electo.
	return String(_antes(textos, fecha_iso).get("nombra", ""))


static func gobernador_electo(textos: Dictionary, fecha_iso: String) -> bool:
	## true desde que la región la encabeza el gobernador regional electo (o si los datos no traen cargos de antes).
	return _antes(textos, fecha_iso).is_empty()


static func personas_de_hoy(textos: Dictionary, fecha_iso: String) -> bool:
	## true si la ficha de la región puede mostrar a los personajes de hoy (delegado, alcaldes, declaraciones) en `fecha_iso`.
	return fecha_iso >= String(textos.get("personas_desde", ""))
