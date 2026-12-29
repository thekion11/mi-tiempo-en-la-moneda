extends SceneTree
## Motor de épocas, revisión del 22-dic-2026 (docs/EPOCAS.md, «Fechas fijas»): los eventos genéricos anclados a una fecha civil (Fiestas
## Patrias, Cuenta Pública, Ley de Presupuestos, aniversarios…) caen en esa fecha de la época y no en el día del mandato contado desde el
## 11 de marzo. (1) Los 79 escenarios: `mover_eventos` con la fecha de cada evento y la Cuenta Pública del 21 de mayo de 1925 a 2016;
## (2) EpocaEventos.fechas_fijas: la k-ésima vez desde el inicio y fuera si pasa del mandato; (3) la partida de 1938: Fiestas Patrias en la
## semana del 18-sep-1939 (fecha de la cabecera), la Cuenta Pública el 21-may-1939 y su hito, replay e instantánea iguales; (4) el
## catálogo normal y el índice compartido no cambian (copias); (5) partida corta: los eventos movidos no se comprimen; (6) campos malos
## rechazados en GDScript y en Python; (7) clasificación revisada (mitad del mandato solo en mandatos de 4 años, camioneros, incendio,
## gripe aviar); (8) el estilo del presidente real sin notas del dataset; (9) plantillas de error en orden estable.

const GOB_1938 := "gob_aguirre_cerda_1938"  # empieza el 24-dic-1938
const FP1 := "evt_fiestas_patrias_a1"
const CP1 := "evt_cuenta_publica_a1"
const CARPETA := "user://test_epocas_fechas"

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _partido(datos: Dictionary, esc: Variant, corta := false) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["previa"] = true
	partido["semana_partido"] = true
	if corta:
		partido["duracion"] = "corta"
	if esc != null:
		partido["escenario"] = esc
	return partido


func _esc(datos: Dictionary, gob: String) -> Dictionary:
	return Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)


func _foto(m: MotorTurno) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _por_id(datos: Dictionary) -> Dictionary:
	var out := {}
	for ev in datos["eventos"]:
		out[String(ev["id"])] = ev
	return out


func _mes_dia(ff: Dictionary, anio: int) -> String:
	var md := String(ff["dia"])
	var mejor := 0
	for k in (ff.get("por_anio", {}) as Dictionary).keys():
		if int(k) <= anio and int(k) >= mejor:
			mejor = int(k)
			md = String(ff["por_anio"][k])
	return md


func _escenarios(datos: Dictionary) -> void:
	## (1) Cada evento movido cae en su fecha de la época (cabecera con el calendario del escenario) y ningún id se mueve y se quita a la vez.
	var fijas: Dictionary = Epoca.indice()["escenario"]["eventos_genericos"]["fecha_fija"]
	var gen: Dictionary = Epoca.indice()["escenario"]["eventos_genericos"]
	var dur_hoy := int(datos["leyes"]["hemiciclo"]["duracion_mandato_dias"])
	var dia_hoy := {}
	for ev in datos["eventos"]:
		dia_hoy[String(ev["id"])] = ev.get("dia_objetivo")
	_check(fijas.size() >= 70 and fijas.has(FP1) and fijas.has(CP1), "la clasificación trae las fechas fijas (%d)" % fijas.size())
	var afectados := 0
	var total := 0
	for e in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(e["id"]))
		for g in p["gobiernos"]:
			total += 1
			var esc := Epoca.a_escenario(datos, p, String(g["id"]))
			_check(Escenario.errores(esc, datos).is_empty(), "%s: escenario válido (%s)" % [g["id"], str(Escenario.errores(esc, datos))])
			var mv: Dictionary = esc.get("mover_eventos", {})
			if mv.is_empty():
				continue
			afectados += 1
			var l: Dictionary = Escenario.aplicar(datos, esc)["leyes"]
			var q: Array = esc.get("quitar_eventos", [])
			for id in mv.keys():
				var f := Barras.fecha_iso(l, "gobierno", 1, int(mv[id]))
				if (gen.get("desde_el_fin", []) as Array).has(id):  # repaso conjunto 2, R1 · E6: a la misma distancia del fin que en el juego
					_check(int(l["hemiciclo"]["duracion_mandato_dias"]) - int(mv[id]) == dur_hoy - int(dia_hoy[id]) and not q.has(id), "%s: «%s» a %d días del fin" % [g["id"], id, int(l["hemiciclo"]["duracion_mandato_dias"]) - int(mv[id])])
				elif (gen.get("en_curso", []) as Array).has(id):  # al azar desde el 1 de enero de su «desde»
					_check(f == "%d-01-01" % int(gen["desde"][id]) and not q.has(id), "%s: «%s» puede salir desde el %s" % [g["id"], id, f])
				else:
					_check(fijas.has(id) and f.substr(5) == _mes_dia(fijas[id], int(f.left(4))) and not q.has(id), "%s: «%s» cae el %s (%s)" % [g["id"], id, f, str(fijas.get(id))])
	_check(total == 79 and afectados >= 40, "gobiernos con eventos en fechas de la época: %d de %d" % [afectados, total])
	var l38: Dictionary = Escenario.aplicar(datos, _esc(datos, GOB_1938))["leyes"]
	var mv38: Dictionary = _esc(datos, GOB_1938)["mover_eventos"]
	_check(Barras.fecha_iso(l38, "gobierno", 1, int(mv38[FP1])) == "1939-09-18" and int(mv38[FP1]) == 269, "1938: Fiestas Patrias del año 1 el 18-sep-1939, día 269 (%s)" % str(mv38.get(FP1)))
	_check(Barras.fecha_iso(l38, "gobierno", 1, int(mv38[CP1])) == "1939-05-21", "1938: la Cuenta Pública del año 1 el 21-may-1939 (Constitución de 1925, art. 56)")
	var a90 := _esc(datos, "gob_aylwin_1990")
	_check(Barras.fecha_iso(Escenario.aplicar(datos, a90)["leyes"], "gobierno", 1, int(a90["mover_eventos"][CP1])) == "1990-05-21", "1990: la Cuenta Pública el 21 de mayo")
	var m91 := _esc(datos, "gob_jorge_montt_1891")
	_check(Barras.fecha_iso(Escenario.aplicar(datos, m91)["leyes"], "gobierno", 1, int(m91["mover_eventos"][CP1])).ends_with("-06-01"), "1891: la Cuenta Pública el 1 de junio (Constitución de 1833, art. 52)")
	_check(not (_esc(datos, "gob_presidencia_2018").get("mover_eventos", {}) as Dictionary).has(CP1), "2018: la Cuenta Pública sigue el 1 de junio (Ley 21.011)")
	var hoy := _esc(datos, "gob_presidencia_2026")
	_check(not hoy.has("mover_eventos") and not hoy.has("calendario"), "el gobierno de hoy no mueve eventos")
	var col := _esc(datos, "gob_valdivia_1541")
	_check(Escenario.errores(col, datos).is_empty() and (col["quitar_eventos"] as Array).size() == 361, "la Colonia quita 361 eventos (con los 15 de rasgo, «Vuelve a arder el mismo cerro», con el terremoto de hoy, desde 1965, y los 7 titulares de la hoja de ruta y los 27 eventos de la vitrina, la sede del jugador incluida) y valida sin tope de reglas.json")


func _unidad(datos: Dictionary) -> void:
	## (2) La k-ésima vez desde el inicio (incluido) y fuera si pasa del mandato; los ya quitados no se mueven y siguen en el orden del catálogo.
	var cfg: Dictionary = Epoca.indice()["escenario"]
	var dur := int(datos["leyes"]["hemiciclo"]["duracion_mandato_dias"])
	var r: Array = EpocaEventos.fechas_fijas(datos, cfg, "1938-12-25", [])
	_check(int(r[0].get("evt_navidad_a1", 0)) == 365 and (r[1] as Array).has("evt_navidad_a4"), "desde el 25-dic-1938: Navidad del año 1 el día 365 y la del año 4 (24-dic-1942, día %d) fuera" % (dur + 1))
	r = EpocaEventos.fechas_fijas(datos, cfg, "1938-12-24", [])
	_check(int(r[0].get("evt_navidad_a1", 0)) == 1 and not (r[1] as Array).has("evt_navidad_a4"), "si el mandato empieza el 24 de diciembre, Navidad del año 1 es el día 1")
	r = EpocaEventos.fechas_fijas(datos, cfg, "1938-12-24", ["evt_terremoto", FP1])
	var orden: Array = (datos["eventos"] as Array).map(func(ev: Dictionary) -> String: return String(ev["id"])).filter(func(id: String) -> bool: return (r[1] as Array).has(id))
	_check(not (r[0] as Dictionary).has(FP1) and (r[1] as Array).has(FP1) and r[1] == orden, "lo ya quitado no se mueve y la lista sigue el orden del catálogo")
	var hoy := String(datos["leyes"]["calendario"]["fecha_inicio_mandato"])
	r = EpocaEventos.fechas_fijas(datos, cfg, hoy, [])
	var por_id := _por_id(datos)
	var dif := 0
	for id in (r[0] as Dictionary).keys():
		dif = maxi(dif, absi(int(r[0][id]) - int(por_id[id]["dia_objetivo"])))
	_check((r[1] as Array).is_empty() and dif <= 1, "con la fecha del juego, a lo más un día de diferencia (los bisiestos) y nada fuera")


func _jugar(datos: Dictionary, esc: Dictionary, semilla: int, hasta: String, corta := false) -> MotorTurno:
	var m := Partida.crear(datos, semilla, _partido(datos, esc, corta))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	for _s in range(m.turnos_mandato()):
		if m.estado.etapa != "gobierno" or (hasta != "" and m.estado.eventos_ocurridos.has(hasta)):
			break
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	return m


func _semana_de(m: MotorTurno, id: String) -> Array:
	## [primer día, último día] (AAAA-MM-DD) de la semana en que ocurrió `id`, con el reloj de la cabecera.
	var w := int(m.estado.eventos_ocurridos.get(id, 0))
	var dpt := m.estado.dias_por_turno
	return [Barras.fecha_iso(m.catalogo_leyes, "gobierno", w, (w - 1) * dpt + 1), Barras.fecha_iso(m.catalogo_leyes, "gobierno", w, w * dpt)]


func _partida_1938(datos: Dictionary) -> void:
	## (3) y (4): la partida de 1938 con bots.
	var esc := _esc(datos, GOB_1938)
	var m := Partida.crear(datos, 41, _partido(datos, esc))
	var cp: Array = Hitos.lista(m).filter(func(h: Dictionary) -> bool: return String(h["id"]) == "cuenta_publica")
	_check(cp.size() == 1 and String(cp[0]["fecha_iso"]) == "1939-05-21", "el hito de la Cuenta Pública dice 21-may-1939 (%s)" % str(cp))
	var por_id := _por_id(datos)
	var en_motor := {}
	for ev in m.catalogo_eventos:
		en_motor[String(ev["id"])] = ev
	_check(int(en_motor[FP1]["dia_objetivo"]) == 269 and int(por_id[FP1]["dia_objetivo"]) == 192 and not is_same(en_motor[FP1], por_id[FP1]), "el motor usa una copia con el día 269; el evento de los datos sigue en el 192")
	_check(is_same(en_motor["evt_lluvias"], por_id["evt_lluvias"]), "los eventos que no se mueven son los mismos objetos")
	var n := Partida.crear(datos, 41, _partido(datos, null))
	_check(int(n.eventos._por_id[FP1]["dia_objetivo"]) == 192 and int(m.eventos._por_id[FP1]["dia_objetivo"]) == 269, "una partida normal después de una de época tiene su índice con el día 192 (índice compartido sin tocar)")
	n.cerrar()
	m.cerrar()
	var j := _jugar(datos, esc, 41, FP1)
	var cps := _semana_de(j, CP1)
	_check(j.estado.eventos_ocurridos.has(CP1) and String(cps[0]) <= "1939-05-21" and "1939-05-21" <= String(cps[1]), "la Cuenta Pública ocurre en la semana del 21-may-1939 (%s)" % str(cps))
	var fp := _semana_de(j, FP1)
	_check(j.estado.eventos_ocurridos.has(FP1) and String(fp[0]) <= "1939-09-18" and "1939-09-18" <= String(fp[1]), "Fiestas Patrias ocurre en la semana del 18-sep-1939 según la cabecera (%s)" % str(fp))
	var g: Dictionary = JSON.parse_string(JSON.stringify(j.estado.exportar_guardado("h")))
	var r := Partida.reproducir(datos, g)
	_check(r != null and _foto(r) == _foto(j), "reproducir el guardado de 1938 da la misma partida")
	var rest := Instantanea.restaurar(datos, int(j.estado.semilla), Instantanea.leer(Instantanea.tomar(j, "h", "s")))
	_check(rest != null and _foto(rest) == _foto(j), "la instantánea de 1938 restaura la misma partida")
	var dia_rest := 0
	for ev in rest.catalogo_eventos:
		if String(ev["id"]) == FP1:
			dia_rest = int(ev["dia_objetivo"])
	_check(dia_rest == 269, "la instantánea trae Fiestas Patrias en el día 269 (%d)" % dia_rest)


func _corta(datos: Dictionary) -> void:
	## (5) Partida corta: los hechos del escenario se comprimen, los eventos movidos no (van atados al calendario) y los que caen después del
	## gobierno corto no llegan.
	var esc := _esc(datos, GOB_1938)
	var pc := _partido(datos, esc, true)
	var c: Dictionary = EscenarioEventos.para_partido(esc, pc, datos["leyes"])
	_check(c["mover_eventos"] == esc["mover_eventos"] and c["eventos"] != esc["eventos"], "para_partido comprime los hechos y deja mover_eventos igual")
	var m := _jugar(datos, esc, 43, "", true)
	var oc := m.estado.eventos_ocurridos
	var fp := _semana_de(m, FP1)
	_check(oc.has(FP1) and String(fp[0]) <= "1939-09-18" and "1939-09-18" <= String(fp[1]), "en la partida corta Fiestas Patrias sigue en septiembre de 1939 (%s)" % str(fp))
	_check(not oc.has("evt_fiestas_patrias_a2") and not oc.has("evt_presupuesto_a2"), "lo que cae después del año corto no ocurre")


func _invalidos(datos: Dictionary) -> void:
	## (6) Campos malos en GDScript y en Python.
	var base: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	var dur := int(datos["leyes"]["hemiciclo"]["duracion_mandato_dias"])
	var alea := ""
	var camp := ""
	for ev in datos["eventos"]:
		if alea == "" and String(ev["tipo"]) == "cadena":  # uno al azar de gobierno sí se mueve (día desde el que puede salir; repaso conjunto 2)
			alea = String(ev["id"])
		if camp == "" and String(ev["tipo"]) == "programado" and String(ev.get("etapa", "")) == "campana":
			camp = String(ev["id"])
	var dcamp := EscenarioEventos.dias_etapa(datos["leyes"], "campana")
	var malos := [  # [campos de la raíz, texto del error]
		[{"mover_eventos": {"evt_no_existe": 10}}, "No se puede mover el evento"],
		[{"mover_eventos": {alea: 10}}, "No se puede mover el evento"],
		[{"mover_eventos": {"esc_ev_1990_rettig": 10}}, "No se puede mover el evento"],
		[{"mover_eventos": {FP1: 10}, "quitar_eventos": [FP1]}, "No se puede mover el evento"],
		[{"mover_eventos": {FP1: 0}}, "va de 1 a %d" % dur],
		[{"mover_eventos": {FP1: dur + 1}}, "va de 1 a %d" % dur],
		[{"mover_eventos": {FP1: 2.5}}, "va de 1 a"],
		[{"mover_eventos": {FP1: "10"}}, "va de 1 a"],
		[{"mover_eventos": {camp: dcamp + 1}}, "va de 1 a %d" % dcamp],
	]
	for c in malos:
		var e := base.duplicate(true)
		e.merge(c[0], true)
		var errs := Escenario.errores(e, datos, false)
		_check(errs.any(func(t: String) -> bool: return t.contains(String(c[1]))), "la seguridad rechaza %s con «%s» (hay %s)" % [str(c[0]).left(80), c[1], str(errs)])
		_check(not errs.is_empty() and ErroresEscenario.texto(errs[0]) == errs[0], "en español el mensaje queda igual")
	var buenos := [{"mover_eventos": {FP1: 1, "evt_presupuesto_a1": dur}}, {"mover_eventos": {FP1: 300.0}}, {"mover_eventos": {camp: dcamp}}]
	for b in buenos:
		var e := base.duplicate(true)
		e.merge(b, true)
		_check(Escenario.errores(e, datos).is_empty(), "válido: %s (%s)" % [str(b), str(Escenario.errores(e, datos))])
	var e2 := base.duplicate(true)
	e2["mover_eventos"] = [FP1]
	_check(not Escenario.forma_valida(e2), "mover_eventos que no es objeto: forma no válida")
	var m := Partida.crear(datos, 5, _partido(datos, e2))
	_check(not m.estado.partido.has("escenario"), "Partida.crear no aplica un escenario con mover_eventos mal formado")
	m.cerrar()
	var muchos := {}
	for ev in datos["eventos"]:
		muchos[String(ev["id"])] = 1
	muchos["evt_x_extra"] = 1
	var e3 := base.duplicate(true)
	e3["mover_eventos"] = muchos
	_check(Escenario.errores(e3, datos, false).any(func(t: String) -> bool: return t.contains("y el juego tiene")), "más eventos que el catálogo: rechazado antes de recorrerlos")
	# Python: los mismos casos
	DirAccess.make_dir_recursive_absolute(CARPETA)
	var validar := ProjectSettings.globalize_path("res://tools/validar_escenarios.py")
	var casos: Array = malos.map(func(c: Array) -> Array: return [c[0], 1]) + buenos.map(func(b: Dictionary) -> Array: return [b, 0])
	for i in range(casos.size()):
		var e := base.duplicate(true)
		e.merge(casos[i][0], true)
		var ruta := ProjectSettings.globalize_path("%s/caso_%d.json" % [CARPETA, i])
		var f := FileAccess.open(ruta, FileAccess.WRITE)
		f.store_string(JSON.stringify(e))
		f.close()
		var out: Array = []
		_check(OS.execute("python3", [validar, ruta], out, true) == int(casos[i][1]), "Python %s %s: %s" % ["rechaza" if casos[i][1] else "acepta", str(casos[i][0]).left(70), "".join(out).left(300)])
		DirAccess.remove_absolute(ruta)
	var esc: Dictionary = JSON.parse_string(JSON.stringify(_esc(datos, GOB_1938)))  # como lo deja «Copiar texto» y lo lee quien lo importa
	_check(Escenario.errores(esc, datos).is_empty(), "el escenario de 1938 sigue válido tras el ida y vuelta por JSON (días como decimales)")
	var ruta := ProjectSettings.globalize_path("%s/ep_1938.json" % CARPETA)
	var f2 := FileAccess.open(ruta, FileAccess.WRITE)
	f2.store_string(JSON.stringify(esc))
	f2.close()
	var out2: Array = []
	_check(OS.execute("python3", [validar, ruta], out2, true) == 0, "Python acepta el escenario de 1938 con mover_eventos: %s" % "".join(out2).left(300))
	var ficha: Array = []
	_check(OS.execute("python3", [ProjectSettings.globalize_path("res://tools/ficha_escenario.py"), ruta], ficha) == 0 and "".join(ficha) == FichaEscenario.texto(esc, datos)
			and FichaEscenario.texto(esc, datos).contains("- Eventos del juego en fechas de la época: %d" % (esc["mover_eventos"] as Dictionary).size()), "la ficha dice cuántos eventos van en fechas de la época, igual en Python")
	DirAccess.remove_absolute(ruta)


func _clasificacion(datos: Dictionary) -> void:
	## (7) Revisión de la clasificación.
	var q90: Array = _esc(datos, "gob_aylwin_1990")["quitar_eventos"]
	var q94: Array = _esc(datos, "gob_presidencia_1994").get("quitar_eventos", [])
	var q00: Array = _esc(datos, "gob_presidencia_2000").get("quitar_eventos", [])
	var q06: Array = _esc(datos, "gob_presidencia_2006").get("quitar_eventos", [])
	_check(not q90.has("evt_mitad_mandato_a3") and q94.has("evt_mitad_mandato_a3") and q00.has("evt_mitad_mandato_a3") and not q06.has("evt_mitad_mandato_a3"), "la mitad del mandato solo en mandatos de 4 años (1990 y 2006 sí; 1994 y 2000, de 6, no)")
	_check(Epoca.anios_mandato({"desde": "1990-03-11", "hasta": "1994-03-11"}) == 4 and Epoca.anios_mandato({"desde": "1994-03-11", "hasta": "2000-03-11"}) == 6 and Epoca.anios_mandato({"desde": "1938-12-24", "hasta": "1941-11-25"}) == 2, "años cumplidos de un mandato")
	_check(q90.has("evt_eco_paro_camioneros") and q90.has("evt_cri_incendio") and q90.has("evt_cad_incendio_urbano") and q90.has("evt_ext_gripe_aviar") and q90.has("evt_cad_precio_huevos"), "1990 sin peajes de autopistas, aviones cisterna arrendados ni influenza aviar")
	var q18: Array = _esc(datos, "gob_presidencia_2018").get("quitar_eventos", [])
	_check(not q18.has("evt_cri_incendio") and not q18.has("evt_ext_gripe_aviar") and not q18.has("evt_eco_paro_camioneros"), "2018 los tiene")


func _estilo(datos: Dictionary) -> void:
	## (8) Ninguna nota del dataset llega a un escenario.
	_check(EpocaModos.sin_notas("Estilo gerencial. Murió en 2024: utilizable desde 2029.") == "Estilo gerencial." and EpocaModos.sin_notas("Uno. Dos.") == "Uno. Dos.", "sin_notas quita solo la nota")
	for e in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(e["id"]))
		for g in p["gobiernos"]:
			var pr: Variant = (g.get("rival_historico", {}) as Dictionary).get("presidente_real")
			var est := String((pr as Dictionary).get("estilo", "")) if pr is Dictionary else ""
			_check(not est.to_lower().contains("utilizable") and not est.contains("Murió en"), "%s: el estilo no trae notas del dataset" % g["id"])
			var inf := EpocaModos.info(datos, p, String(g["id"]), Epoca.a_escenario(datos, p, String(g["id"])))
			var rv := String((inf[EpocaModos.ENFRENTAR] as Dictionary).get("estilo", ""))
			_check(not rv.to_lower().contains("utilizable"), "%s: el rival no trae notas del dataset" % g["id"])


func _plantillas() -> void:
	## (9) Orden de las plantillas compiladas: más texto fijo primero y, a igual largo, por la plantilla (sort_custom no es estable).
	var l: Array = ErroresEscenario._lista(ErroresEscenario.PLANTILLAS)
	var ok := true
	for i in range(1, l.size()):
		var a: Array = l[i - 1]
		var b: Array = l[i]
		ok = ok and (int(a[4]) > int(b[4]) or (int(a[4]) == int(b[4]) and String(a[1]) < String(b[1])))
	_check(ok and l.size() == ErroresEscenario.PLANTILLAS.size(), "plantillas en orden total")


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	_escenarios(datos)
	_unidad(datos)
	_partida_1938(datos)
	_corta(datos)
	_invalidos(datos)
	_clasificacion(datos)
	_estilo(datos)
	_plantillas()
	_check(Datos.huella(datos) == huella, "los datos y su huella no cambian")
	if fallos > 0:
		print("test_epocas_fechas: %d fallos" % fallos)
		quit(1)
		return
	print("test_epocas_fechas OK")
	quit(0)
