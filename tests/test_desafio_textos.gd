extends SceneTree
## Desafío de la semana v2 (docs/DECISIONES.md › «Desafío de la semana v2», punto «Sin textos del jugador»): el código del resultado
## (MAM1:, para pegar en Reddit) no lleva lo que escribió el jugador en la partida (nombres de una línea de Metro y de sus estaciones),
## se valida igual, y dos partidas que solo difieren en esos textos dan el mismo código y el mismo puntaje validado.

const LINEA := "Linea Zorzal Quimerico"
const ESTACION := "Plaza Ornitorrinco Azul"

var _fallos := 0
var datos: Dictionary
var hd := ""


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _jugar(clave: String, nombres: Dictionary) -> MotorTurno:
	## Partida del bot experto; en la primera semana con una propuesta del Comité al alcance la aprueba con `nombres` (la misma en las tres).
	var cond := DesafioSemanal.condiciones(clave, datos["leyes"], datos["regiones"], datos["ideologia"])
	var m := Partida.crear(datos, int(cond["semilla"]), Partida.partido_nuevo(DesafioSemanal.partido(cond, datos), datos["leyes"]))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var aprobada := false
	var n := 0
	while m.estado.etapa in MotorTurno.ETAPAS_JUEGO and n < 80:
		if not aprobada and m.estado.etapa == "gobierno" and not m.estado.propuestas_abiertas.is_empty():
			var pid: String = m.estado.propuestas_abiertas[0]
			if m.estado.pa_actual >= int(m.catalogo_propuestas[pid]["costo_pa"]):
				for v in m.catalogo_propuestas[pid]["variantes"]:
					if bool(m.aprobar_propuesta(pid, String(v["id"]), "", {}, nombres)["ok"]):
						aprobada = true
						break
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
		n += 1
	_check(aprobada, "la partida aprobó una propuesta del Comité con nombres %s" % [nombres])
	return m


func _correr() -> void:
	datos = Datos.cargar_todo()
	hd = CodigoDesafio.huella_datos(datos)
	var clave := "2027-W03"
	var a := _jugar(clave, {"linea": LINEA, "estaciones": [ESTACION, "Barrio Mantarraya"]})
	var b := _jugar(clave, {"linea": "Otra linea cualquiera", "estaciones": ["Uno", "", "Tres"]})
	var c := _jugar(clave, {})
	_check(JSON.stringify(a.estado.entradas).contains(LINEA) and JSON.stringify(a.estado.entradas).contains(ESTACION), "el guardado de la partida sí guarda los nombres propios")
	_check(a.estado.calcular_huella() != c.estado.calcular_huella(), "los nombres sí cambian la huella del estado (por eso el código se arma sin ellos)")
	var ca := DesafioVerificar.carga(a, datos, hd)
	var cod_a := CodigoDesafio.codigo(ca)
	var leida: Variant = CodigoDesafio.leer(cod_a)
	var json := JSON.stringify(leida)
	_check(leida is Dictionary, "el código se lee")
	_check(not json.contains(LINEA) and not json.contains(ESTACION) and not json.contains("Mantarraya") and not json.contains("Zorzal"), "el código decodificado no trae los nombres escritos")
	_check(not JSON.stringify(ca).contains(LINEA), "la carga tampoco")
	_check(JSON.stringify(a.estado.entradas).contains(LINEA), "armar el código no toca el guardado de la partida")
	var va := CodigoDesafio.validar_texto(cod_a, datos, clave)
	_check(bool(va["ok"]), "el código sin textos se valida: %s" % va.get("texto", ""))
	_check(int(va["resumen"].get("puntaje", -1)) == int(a.estado.resultado_final["puntaje"]), "el puntaje validado es el de la partida (%s vs %d)" % [va["resumen"].get("puntaje"), int(a.estado.resultado_final["puntaje"])])
	var cod_b := CodigoDesafio.codigo(DesafioVerificar.carga(b, datos, hd))
	var cod_c := CodigoDesafio.codigo(DesafioVerificar.carga(c, datos, hd))
	_check(cod_a == cod_b and cod_a == cod_c, "tres partidas que solo difieren en los nombres dan el mismo código")
	var vb := CodigoDesafio.validar_texto(cod_b, datos, clave)
	var vc := CodigoDesafio.validar_texto(cod_c, datos, clave)
	_check(bool(vb["ok"]) and bool(vc["ok"]) and int(vb["resumen"]["puntaje"]) == int(va["resumen"]["puntaje"]) and int(vc["resumen"]["puntaje"]) == int(va["resumen"]["puntaje"]), "y el mismo puntaje validado")
	_check(int(a.estado.resultado_final["puntaje"]) == int(c.estado.resultado_final["puntaje"]), "los nombres no cambian el puntaje de la partida")
	# un código al que alguien le mete nombres a mano: el validador los quita antes de reproducir y da lo mismo
	var mano: Dictionary = JSON.parse_string(JSON.stringify(ca))
	for e in mano["entradas"]:
		if String(e.get("tipo", "")) == "aprobar_propuesta":
			e["nombres"] = {"linea": "Agregado a mano", "estaciones": ["X"]}
	var vm := DesafioVerificar.validar(datos, mano, hd, clave)
	_check(bool(vm["ok"]) and int(vm["resumen"]["puntaje"]) == int(va["resumen"]["puntaje"]), "los textos no cuentan para validar: %s" % vm["motivo"])
	# la tabla: el intento propio guarda la huella del código, así pegar el propio código no lo repite
	var r := RankingDesafio.resultado_de(a, datos)
	_check(String(r["huella"]) == String(ca["huella"]) and String(r["codigo"]) == cod_a, "el intento propio lleva la huella del código")
	_check(String(va["resumen"]["huella"]) == String(ca["huella"]), "la huella validada es la del código")
	for m in [a, b, c]:
		(m as MotorTurno).cerrar()
	if _fallos == 0:
		print("test_desafio_textos: OK")
	else:
		print("test_desafio_textos: %d FALLOS" % _fallos)
	quit(1 if _fallos > 0 else 0)
