extends SceneTree
## La cancha del barrio cuando el deporte está olvidado (registro de la semana del 29-dic, punto 49; docs/DECISIONES.md §VC): una exigencia
## concreta de los vecinos que solo llega con el deporte en el tramo «Olvidado» de la vitrina (docs/VITRINA.md), y que se cumple con una carta de
## deporte de su área.

var _fallos := 0
const ID := "cancha_sin_arcos"


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO VOZ CANCHA: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _libres(m: MotorTurno) -> Array[String]:
	var c := m.mod.ciudadanos
	return c._libres(m, c.estado(), c.cfg()["concretas"], 1, m.eventos.semana_abs())


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var d: Dictionary = datos["leyes"]["voz_ciudadana"]
	_check((d["concretas"] as Dictionary).has(ID), "existe la carta de la cancha")
	if not (d["concretas"] as Dictionary).has(ID):
		print("test_voz_cancha: %d fallos" % _fallos)
		quit(1)
		return
	var f: Dictionary = d["concretas"][ID]
	_check(String(f.get("vitrina", {}).get("area", "")) == "deporte" and (f["vitrina"]["tramos"] as Array).has("olvidado"), "llega solo con el deporte olvidado")
	var cumple := (datos["cartas"] as Array).filter(func(ca: Dictionary) -> bool: return String(ca.get("area", "")) == "deporte" and String(ca.get("categoria", "")) == String(f["categoria"]))
	_check(not cumple.is_empty(), "hay una carta de deporte que la cumple")
	var m := AyudaV2.gobierno(datos, 7, [])
	m.terminar_turno()
	var v := m.mod.vitrina
	var st := v._st()
	st["n"]["deporte"] = 60.0
	_check(not _libres(m).has(ID), "con el deporte que se nota, los vecinos no reclaman por la cancha")
	st["n"]["deporte"] = 20.0
	_check(String(v.tramo(v.nivel("deporte"))["id"]) == "olvidado", "nivel 20 es «Olvidado»")
	_check(_libres(m).has(ID), "con el deporte olvidado, la cancha puede llegar")
	var c := m.mod.ciudadanos  # y llega de verdad: todo lo demás ya visto
	var s := c.estado()
	s["ab"] = []
	s["n"] = 0
	for g in ["concretas", "ambiguas", "nombres"]:
		for id in d[g]:
			if id != ID:
				s["vis"][id] = m.eventos.semana_abs()
	s["vis"].erase(ID)
	c._llega_exigencia(m, c.cfg(), s, m.eventos.semana_abs())
	_check(c.abiertas().any(func(x: Dictionary) -> bool: return String(x["id"]) == ID), "la carta de la cancha llega")
	LiberarMotor.liberar(m)
	print("test_voz_cancha: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)
