extends SceneTree
## V3-09, V3-10 y P07-09: crear empresa con modelo (servicio, Estado empresario, mixta) por ley, privatizar (parcial y total) y cerrar;
## el modelo cambia el resultado en el sentido esperado; las creadas suman su resultado completo; vender da caja una vez y pierde el
## flujo; el gancho de la Ley de Presupuestos fija retiros; el directorio fija el retiro anual si no hay ley; replay idéntico.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var m: MotorTurno = null
	var rng := RandomNumberGenerator.new()
	for sd in range(5650, 5670):
		rng.seed = sd
		m = Partida.crear(datos, sd, GeneradorPartido.construir_partido("Emp", "EMP", "metropolitana", resp, datos["ideologia"]))
		_check(String(m.mod.empresas.verificar("crear", "litio", "comercial").get("razon", "")) == "empresa_sin_gobierno", "en campaña no se crean empresas")
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			break
	_check(m.estado.etapa == "gobierno", "un bot llega al gobierno")
	var me: MotorEmpresas = m.mod.empresas
	var pr: Dictionary = datos["leyes"]["empresas_estado"]["propiedad"]
	_check(bool(m.mod.trucos.aplicar("capital", 60.0)["ok"]) and bool(m.mod.trucos.aplicar("fiscal", 40.0)["ok"]), "trucos para tener capital y caja")
	_check(not m.estado.extra.has("empresas_prop"), "sin actuar no hay estado de propiedad")
	var n0: int = me.empresas().size()
	var d0 := me.desvio_semanal()
	_check(String(me.actuar("crear", "litio", "inventado").get("razon", "")) == "empresa_parametro", "modelo inexistente")
	var f0 := m.estado.ind("fiscal")
	var c0 := m.estado.ind("capital")
	_check(bool(me.actuar("crear", "litio", "comercial")["ok"]), "crear la Empresa Nacional del Litio como Estado empresario")
	_check(m.estado.ind("fiscal") < f0 and m.estado.ind("capital") < c0, "crear cuesta caja y capital")
	_check(me.empresas().size() == n0 + 1 and not me.buscar("creada_litio").is_empty(), "la creada aparece en la lista")
	_check(me.desvio_semanal() > d0, "la creada rentable suma su resultado completo a la caja")
	_check(String(me.actuar("crear", "litio", "servicio").get("razon", "")) == "empresa_ya_creada", "un sector no se crea dos veces")
	_check(bool(me.actuar("crear", "farmacia", "servicio")["ok"]) and bool(me.actuar("crear", "aerolinea", "mixta")["ok"]), "crear servicio y mixta")
	_check(bool(me.actuar("crear", "energia", "mixta").get("ok", false)), "§FB: sin tope de empresas creadas")
	var lit := me.resultado_anual(me.buscar("creada_litio"))
	var far := me.resultado_anual(me.buscar("creada_farmacia"))
	_check(lit > float(pr["sectores"]["litio"]["resultado"]) and far < float(pr["sectores"]["farmacia"]["resultado"]), "Estado empresario rinde más y servicio público menos")
	_check(int(me.buscar("creada_aerolinea")["participacion_estado"]) < 100, "la mixta tiene socio privado")
	_check(is_equal_approx(float(me.estado_de("creada_litio")["retiro"]), float(pr["modelos"]["comercial"]["retiro_anual"]) / 100.0), "el retiro parte con el del modelo")
	# Modelo de una empresa real.
	var cod := me.buscar("codelco")
	var rc := me.resultado_anual(cod)
	_check(bool(me.actuar("modelo", "codelco", "comercial")["ok"]) and me.resultado_anual(me.buscar("codelco")) > rc, "Codelco como Estado empresario rinde más")
	_check(String(me.actuar("modelo", "codelco", "servicio").get("razon", "")) == "empresa_ya_semana", "una ley por empresa por semana")
	# Privatizar y cerrar.
	f0 = m.estado.ind("fiscal")
	var d1 := me.desvio_semanal()
	_check(bool(me.actuar("privatizar", "metro", "parcial")["ok"]), "venta parcial del Metro")
	_check(m.estado.ind("fiscal") > f0, "la venta entra a la caja")
	_check(String(me.buscar("metro")["control"]) == "parcial", "tras vender, el Estado ya no controla")
	_check(String(me.actuar("tarifa", "metro", "subir").get("razon", "")) == "empresa_parcial", "una parcial ya no se gestiona")
	var bm := 0.0
	for e in datos["empresas_estado"]["empresas"]:
		if String(e["id"]) == "metro":
			bm = float(e["resultado_anual_ilustrativo"])
	_check(is_equal_approx(me.desvio_semanal() - d1, -float(pr["privatizar"]["parcial"]) * bm / float(datos["leyes"]["empresas_estado"]["semanas_por_anio"])) or bm == 0.0, "se pierde el flujo de la parte vendida")
	m.terminar_turno()
	_check(bool(me.actuar("privatizar", "metro", "total")["ok"]) and me.buscar("metro").is_empty(), "privatizar el resto lo saca de la lista")
	_check(bool(me.actuar("cerrar", "efe")["ok"]) and me.buscar("efe").is_empty(), "cerrar EFE")
	_check(String(me.actuar("cerrar", "efe").get("razon", "")) == "empresa_invalida", "una cerrada no existe")
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con leyes de empresas es idéntico")
	# V3-10: gancho de la Ley de Presupuestos y retiro del directorio.
	_check(not bool(me.fijar_retiros_ley(2026, {"codelco": 33})["ok"]), "retiro fuera de la lista")
	_check(bool(me.fijar_retiros_ley(2026, {"codelco": 100})["ok"]) and is_equal_approx(float(me.estado_de("codelco")["retiro"]), 1.0), "la ley fija el retiro")
	_check(me.prop.retiro_fijado(2026) == "ley", "el año queda fijado por ley")
	var dir_ok := false
	for _i in range(110):
		Bots.jugar_turno(m, "codicioso", rng)
		for k in ["aprobacion", "capital", "cohesion", "fiscal"]:
			if m.estado.ind(k) < 50.0:
				m.mod.trucos.aplicar(k, 30.0)  # sostiene el gobierno hasta el plazo de la ley del año siguiente
		m.terminar_turno()
		if m.estado.etapa != "gobierno":
			break
		var v: Dictionary = m.mod.ley_presupuestos.ventana()
		if bool(v["abierta"]) and me.prop.retiro_fijado(int(v["anio"])) == "directorio":
			dir_ok = true
			break
	_check(dir_ok and me.prop.retiro_fijado(2026) == "ley", "sin ley, el directorio fija el retiro anual en el plazo; el año con ley no se toca")
	for r in ["empresa_sin_capital", "empresa_ya_creada"]:
		_check(Razones.TEXTOS.has(r), "la razón %s tiene texto" % r)
	if _fallos == 0:
		print("PRUEBA DE MODELO Y PROPIEDAD DE EMPRESAS SUPERADA")
	quit(1 if _fallos > 0 else 0)
