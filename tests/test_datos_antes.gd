extends SceneTree
## Una partida empezada antes de sumar contenido sigue con los datos de entonces (DatosAntes, data/antes/N.json): se rehace igual, sin perder
## decisiones. tests/oro/partidas_v23.json son dos partidas jugadas con el juego de la versión 23 del guardado, con la huella que tenían allá.

var _fallos := 0


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO DATOS ANTES: ", m)


func _init() -> void:
	var datos := Datos.cargar_todo()
	_parches()
	_check(is_same(DatosAntes.para(datos, {}), datos), "una partida de hoy usa los datos de hoy, sin copias")
	var viejos := DatosAntes.para(datos, {ReglasGuardado.MARCA: 23})
	var ids: Array = (viejos["eventos"] as Array).map(func(e: Dictionary) -> String: return String(e["id"]))
	_check(ids.size() < (datos["eventos"] as Array).size() and not ids.has("evt_cad_inc_libre") and ids.has("evt_cri_incendio"), "los eventos nuevos no están en la de antes")
	_check((datos["eventos"] as Array).any(func(e: Dictionary) -> bool: return e["id"] == "evt_cad_inc_libre"), "y los datos compartidos no se tocan")
	_check(is_same(DatosAntes.para(datos, {ReglasGuardado.MARCA: 23}), viejos), "se arman una sola vez")
	for x in Datos.leer_json("res://tests/oro/partidas_v23.json")["partidas"]:
		var r := Partida.migrar(datos, x["guardado"])
		var m: MotorTurno = r["motor"]
		var quien := "semilla %d" % int(x["guardado"]["semilla"])
		_check((r["perdidas"] as Array).is_empty() and int(r["fijadas"]) == 0, "%s: no pierde decisiones (%d)" % [quien, (r["perdidas"] as Array).size()])
		_check(m.estado.turno_actual == int(x["turno"]) and _huella(m) == String(x["huella"]), "%s: queda como estaba en la versión 23" % quien)
		var inst := Instantanea.restaurar(datos, int(x["guardado"]["semilla"]), Instantanea.leer(Instantanea.tomar(m, "", "")))
		for y in [m, inst]:
			y.terminar_turno()
		_check(m.estado.calcular_huella() == inst.estado.calcular_huella() and m.catalogo_eventos.size() == inst.catalogo_eventos.size(), "%s: al seguir donde quedó también usa los datos de entonces" % quien)
		m.terminar_turno()
		LiberarMotor.liberar(inst)
		LiberarMotor.liberar(m)
	if _fallos == 0:
		print("DATOS ANTES OK")
	quit(0 if _fallos == 0 else 1)


func _huella(m: MotorTurno) -> String:
	## Huella del estado sin la marca de la versión, que en su momento la partida no llevaba.
	var marca: Variant = m.estado.partido[ReglasGuardado.MARCA]
	m.estado.partido.erase(ReglasGuardado.MARCA)
	var h := m.estado.calcular_huella()
	m.estado.partido[ReglasGuardado.MARCA] = marca
	return h


func _parches() -> void:
	var antes := {"a": 1.0, "nota": "x", "l": [{"id": "p", "v": 1.0, "titulo": "Viejo"}, {"id": "q", "v": 2.0}], "s": [1.0, 2.0], "d": {"x": {"y": 1.0}}}
	var hoy := {"a": 2.0, "nota": "z", "n": 5.0, "l": [{"id": "q", "v": 2.0}, {"id": "r", "v": 9.0}, {"id": "p", "v": 3.0, "titulo": "Nuevo"}], "s": [2.0], "d": {"x": {"y": 1.0, "z": 3.0}}}
	var copia := hoy.duplicate(true)
	var p := DatosAntes.diferencia(hoy, antes)
	var r: Dictionary = DatosAntes.aplicar(hoy, p)
	_check(DatosAntes.diferencia(r, antes).is_empty() and (r["l"] as Array).map(func(o: Dictionary) -> String: return o["id"]) == ["p", "q"], "el parche vuelve a lo de antes, con su orden (%s)" % [r])
	_check(String(r["l"][0]["titulo"]) == "Nuevo" and String(r["nota"]) == "z" and not r.has("n"), "sin tocar textos ni notas")
	_check(hoy == copia, "y sin cambiar los datos de hoy")
	_check(DatosAntes.diferencia(hoy, hoy).is_empty(), "sin cambios no hay parche")
