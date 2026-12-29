extends SceneTree
## Ser gobierno u oposición inclina el apoyo inicial (semana del 29-dic-2026, ítem 64; sim/escenario_apoyo.gd, docs/EPOCAS.md): los escenarios
## de época traen «apoyo_inicial» con los bandos del gobierno histórico arriba y los de oposición abajo (pesos de indice.json ›
## escenario.apoyo_posicion), el bando de gobierno parte más contento al entrar a tu coalición y el de oposición menos, la satisfacción
## sigue convergiendo como siempre; sin el campo (hoy, escenarios del editor, guardados viejos) todo parte en coalicion.satisfaccion_inicial;
## guardado, replay e instantánea iguales; campos malos rechazados.

const GOB := "gob_allende_1970"

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _partido(datos: Dictionary, esc: Variant) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	if esc != null:
		partido["escenario"] = esc
	return partido


func _foto(m: MotorTurno) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _escenarios(datos: Dictionary) -> void:
	## Todos los gobiernos: el campo nombra solo partidos agregados, con los pesos de su posición (alias_bloque de esa posición).
	var cfg: Dictionary = Epoca.indice().get("escenario", {})
	var pesos: Dictionary = cfg.get("apoyo_posicion", {})
	var alias: Dictionary = cfg.get("alias_bloque", {})
	var aprox: Dictionary = ((cfg.get("cascara", {}) as Dictionary).get("institucionales", {}) as Dictionary).get("bloque_aproximado", {})  # designados de 2000 (EpocaDesignados)
	_check(float(pesos.get("gobierno", 0.0)) > 0.0 and float(pesos.get("oposicion", 0.0)) < 0.0 and not pesos.has("dividido"), "pesos: gobierno arriba, oposición abajo, dividido igual")
	var con := 0
	var malos := 0
	for e in Epoca.indice().get("epocas", []):
		for gi in e.get("gobiernos", []):
			var esc := Epoca.a_escenario(datos, Epoca.cargar(String(e["id"])), String(gi["id"]))
			var a: Dictionary = esc.get(EscenarioApoyo.CAMPO, {})
			con += 1 if not a.is_empty() else 0
			var al_inicio: Dictionary = (cfg.get("apoyo_inicio", {}) as Dictionary).get(String(gi["id"]), {})
			for p in (esc["partidos"] as Dictionary).get("agregar", []):
				var esperado := 0.0
				for pos in pesos.keys():
					if String(p.get("alias_bloque", "")) in [String(alias.get(pos, "")), String(aprox.get(pos, ""))]:
						esperado = float(pesos[pos])
				for bid in al_inicio.keys():  # posición al empezar el gobierno, si el paquete trae la de otro momento
					if String(p["id"]) == Epoca.PREFIJO + String(bid):
						esperado = float(pesos.get(String(al_inicio[bid]), 0.0))
				if float(a.get(String(p["id"]), 0.0)) != esperado or (esperado == 0.0 and a.has(String(p["id"]))):
					malos += 1
			if not Escenario.errores(esc, datos).is_empty():
				malos += 1
	_check(con >= 70 and malos == 0, "apoyo inicial según la posición en los gobiernos (%d con el campo, %d diferencias o errores)" % [con, malos])


func _balmaceda(datos: Dictionary) -> void:
	## Revisión del 29-dic: el paquete de Balmaceda 1886 trae las posiciones de la guerra civil de 1891. Al asumir lo apoyaba la Coalición
	## Liberal y su rival era la candidatura de Vergara (liberales disidentes); las fuentes no coinciden en nacionales y radicales, y el
	## Partido Democrático se fundó en 1887: esos parten sin inclinación (indice.json › escenario.apoyo_inicio). El alias del bloque no cambia.
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de("gob_balmaceda_1886"), "gob_balmaceda_1886")
	var a: Dictionary = esc.get(EscenarioApoyo.CAMPO, {})
	_check(float(a.get("ep_liberal_gobiernista_1886", 0.0)) > 0.0, "Balmaceda 1886: los liberales de gobierno parten más contentos (%s)" % str(a))
	_check(float(a.get("ep_liberal_opositor_1886", 0.0)) < 0.0, "Balmaceda 1886: los disidentes de Vergara parten menos contentos")
	for bid in ["ep_nacional_1886", "ep_radical_1886", "ep_conservador_1886", "ep_democratico_1887"]:
		_check(not a.has(bid), "Balmaceda 1886: %s parte sin inclinación" % bid)
	var alias := {}
	for p in (esc["partidos"] as Dictionary).get("agregar", []):
		alias[String(p["id"])] = String(p.get("alias_bloque", ""))
	_check(alias.get("ep_nacional_1886", "") == "Oposición", "Balmaceda 1886: el bloque del Partido Nacional sigue siendo el del paquete (%s)" % alias.get("ep_nacional_1886", ""))
	_check(Escenario.errores(esc, datos).is_empty(), "Balmaceda 1886: el escenario sigue siendo válido")
	var otro := Epoca.a_escenario(datos, Epoca.epoca_de("gob_jorge_montt_1891"), "gob_jorge_montt_1891")
	_check(not (otro.get(EscenarioApoyo.CAMPO, {}) as Dictionary).is_empty(), "la corrección es solo de Balmaceda 1886: Jorge Montt 1891 sigue con su inclinación")


func _partida(datos: Dictionary) -> void:
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de(GOB), GOB)
	var a: Dictionary = esc.get(EscenarioApoyo.CAMPO, {})
	var gob := ""
	var opo := ""
	for id in a.keys():
		if float(a[id]) > 0.0 and gob == "":
			gob = String(id)
		elif float(a[id]) < 0.0 and opo == "":
			opo = String(id)
	_check(gob != "" and opo != "", "Allende trae un bando de gobierno y uno de oposición con apoyo inicial")
	var sin := esc.duplicate(true)
	sin.erase(EscenarioApoyo.CAMPO)
	var s0 := float(datos["leyes"]["coalicion"]["satisfaccion_inicial"])
	var m := Partida.crear(datos, 31, _partido(datos, esc))
	var m0 := Partida.crear(datos, 31, _partido(datos, sin))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	m0.elegir_gabinete(m0.estado.gabinete.duplicate())
	for x in [m, m0]:
		(x as MotorTurno).unirse_coalicion(gob)
		(x as MotorTurno).unirse_coalicion(opo)
	var sg := float(m.estado.coalicion[gob]["satisfaccion"])
	var so := float(m.estado.coalicion[opo]["satisfaccion"])
	_check(is_equal_approx(sg, s0 + float(a[gob])) and is_equal_approx(so, s0 + float(a[opo])), "el bando de gobierno parte en %.0f y el de oposición en %.0f (base %.0f)" % [sg, so, s0])
	_check(is_equal_approx(float(m0.estado.coalicion[gob]["satisfaccion"]), s0) and is_equal_approx(float(m0.estado.coalicion[opo]["satisfaccion"]), s0), "sin el campo, los dos parten en la base")
	_check(m.estado.apoyo_coalicion["camara"] != m0.estado.apoyo_coalicion["camara"] or m.estado.apoyo_coalicion["senado"] != m0.estado.apoyo_coalicion["senado"], "el apoyo en el Congreso cambia con la inclinación")
	for _s in range(12):
		m.terminar_turno()
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h")))
	_check(ValidarGuardado.guardado_valido(g), "el guardado con apoyo inicial valida")
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and _foto(rep) == _foto(m), "reproducir el guardado da la misma partida")
	var rest := Instantanea.restaurar(datos, int(m.estado.semilla), Instantanea.leer(Instantanea.tomar(m, "h", "s")))
	_check(rest != null and _foto(rest) == _foto(m), "la instantánea restaura la misma partida")
	var hoy := Partida.crear(datos, 31, _partido(datos, null))
	var pid := String((datos["coalicion"] as Array)[0]["id"])
	hoy.unirse_coalicion(pid)
	_check(is_equal_approx(float(hoy.estado.coalicion[pid]["satisfaccion"]), s0) and not ((datos["coalicion"] as Array)[0] as Dictionary).has(EscenarioApoyo.MARCA), "sin escenario, la base de siempre y el catálogo sin marca")


func _malos(datos: Dictionary) -> void:
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de(GOB), GOB)
	var pid := String(((esc["partidos"] as Dictionary)["agregar"] as Array)[0]["id"])
	for c in [[], {"nadie": 5}, {pid: "5"}, {pid: 1000}, {pid: -1000}, {pid: INF}]:
		var e := esc.duplicate(true)
		e[EscenarioApoyo.CAMPO] = c
		_check(not Escenario.errores(e, datos).is_empty(), "se rechaza apoyo_inicial %s" % str(c))
	var bien := esc.duplicate(true)
	bien[EscenarioApoyo.CAMPO] = {pid: -8.5}
	_check(Escenario.errores(bien, datos).is_empty() and Escenario.forma_valida(bien), "se acepta un apoyo dentro del rango")
	var lista := esc.duplicate(true)
	lista[EscenarioApoyo.CAMPO] = []
	_check(not Escenario.forma_valida(lista), "forma_valida rechaza un apoyo que no es objeto")


func _init() -> void:
	var datos := Datos.cargar_todo()
	_escenarios(datos)
	_balmaceda(datos)
	_partida(datos)
	_malos(datos)
	print("OK test_epocas_apoyo" if fallos == 0 else "FALLOS: %d" % fallos)
	quit(1 if fallos else 0)
