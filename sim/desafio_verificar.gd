class_name DesafioVerificar
extends RefCounted
## Desafío de la semana v2 (24-dic-2026, docs/DECISIONES.md › «Desafío de la semana v2»): resultado verificable sin servidor.
## `carga` arma lo que viaja en el código del resultado (semana, versión de los datos, huella del partido inicial, semilla, entradas del
## guardado sin los textos que escribió el jugador, puntaje, final y huella final; nada del jugador). `validar` lo comprueba en cualquier copia del juego: reconstruye el
## partido de esa semana con DesafioSemanal, reproduce la partida con el replay determinista de siempre y exige que termine el periodo,
## sin trucos, con la misma huella y el mismo puntaje. `resumen` saca de una partida terminada lo que muestran el texto y la tabla.

const FORMATO := "desafio-mis-anos-en-la-moneda"
const VERSION := 1
const LARGO_HUELLA := 16
const LARGO_DATOS := 12
const MAX_ENTRADAS := 20000  # una partida corta tiene unas pocas centenas; más es un código fabricado
const FINALES := ["fin_mandato", "crisis", "derrota_electoral"]
const RAZONES := ["formato", "otra_semana", "otra_version", "danado", "sin_terminar", "trucos", "alterado"]


static func huella_partido(partido: Dictionary) -> String:
	## Huella corta del partido inicial (con su escenario): dos copias del juego con los mismos datos y reglas del desafío la calculan igual.
	return "%08X" % DesafioSemanal.fnv32(JSON.stringify(EstadoSimulacion.normalizar(partido), "", true))


static func partido_de_semana(clave: String, datos: Dictionary) -> Dictionary:
	## El partido con que empieza el desafío de la semana `clave`, tal como lo arma la interfaz al tocar «Jugar el desafío».
	var cond := DesafioSemanal.condiciones(clave, datos["leyes"], datos["regiones"], datos["ideologia"])
	return Partida.partido_nuevo(DesafioSemanal.partido(cond, datos), datos["leyes"])


static func carga(motor: MotorTurno, datos: Dictionary, huella_datos: String) -> Dictionary:
	## Lo que lleva el código de una partida de desafío terminada ({} si no es un desafío).
	var est := motor.estado
	var d: Variant = est.partido.get("desafio")
	if not (d is Dictionary):
		return {}
	var semana := String(d["semana"])
	var partido := partido_de_semana(semana, DatosAntes.para(datos, est.partido))  # el de una empezada antes, con los datos de entonces
	var huella := huella_partido(partido)
	partido.merge(_reglas(est.partido))
	var entradas := sin_textos(est.entradas)
	var fin := {"puntaje": int(est.resultado_final.get("puntaje", 0)), "final": est.etapa, "huella": est.calcular_huella().left(LARGO_HUELLA)}
	if con_textos(est.entradas):  # la huella (y por si acaso el puntaje) se toma de la partida sin los textos: la misma que reproduce `validar`
		var m := Partida.reproducir(datos, {"version": ValidarGuardado.VERSION, "huella_datos": huella_datos, "semilla": est.semilla, "partido": partido, "entradas": entradas})
		if m != null:
			fin = {"puntaje": int(m.estado.resultado_final.get("puntaje", 0)), "final": m.estado.etapa, "huella": m.estado.calcular_huella().left(LARGO_HUELLA)}
			m.cerrar()
	return {"formato": FORMATO, "v": VERSION, "semana": semana, "datos": huella_datos.left(LARGO_DATOS), "partido": huella,
		"semilla": est.semilla, "entradas": entradas, "puntaje": fin["puntaje"], "final": fin["final"], "huella": fin["huella"]}.merged(_reglas(est.partido))


static func _reglas(x: Dictionary) -> Dictionary:
	## La marca de un desafío empezado antes de un cambio de reglas (ReglasGuardado): se verifica con las reglas con que se jugó.
	var v: Variant = x.get(ReglasGuardado.MARCA)
	return {} if v == null else {ReglasGuardado.MARCA: int(v) if v is float else v}


static func sin_textos(entradas: Array) -> Array:
	## Copia de las entradas sin lo que escribió el jugador: el único texto libre del guardado son los nombres de una línea de Metro
	## y sus estaciones («aprobar_propuesta» › «nombres», o «b» en una línea libre); queda el marcador fijo {} (= sin nombres propios: los de siempre). El partido
	## (con el nombre del partido o del personaje) no viaja en el código: se rearma con la semana.
	var out := entradas.duplicate(true)
	for e in out:
		if e is Dictionary and str(e.get("tipo")) == "aprobar_propuesta" and e.has("nombres"):
			e["nombres"] = {}
		elif e is Dictionary and str(e.get("tipo")) == "ext" and str(e.get("modulo")) == LineasLibres.MODULO:
			e["b"] = ""  # líneas libres: ahí van los nombres (sim/lineas_libres.gd)
	return out


static func con_textos(entradas: Array) -> bool:
	## ¿Alguna entrada trae un nombre escrito por el jugador? (si no, la partida sin textos es la misma y no hay que reproducirla)
	for e in entradas:
		if e is Dictionary and str(e.get("tipo")) == "aprobar_propuesta" and e.get("nombres") is Dictionary:
			var n := LineasJugador.nombres_limpios(e["nombres"])
			if String(n["linea"]) != "" or (n["estaciones"] as Array).any(func(x: Variant) -> bool: return String(x) != ""):
				return true
		if e is Dictionary and str(e.get("tipo")) == "ext" and str(e.get("modulo")) == LineasLibres.MODULO and str(e.get("b", "")) != "":
			return true
	return false


static func _forma(c: Variant) -> bool:
	if not (c is Dictionary):
		return false
	var x: Dictionary = c
	for k in ["formato", "semana", "datos", "partido", "final", "huella"]:
		if not (x.get(k) is String):
			return false
	for k in ["v", "semilla", "puntaje"]:
		if not ((x.get(k) is int) or (x.get(k) is float)) or not is_finite(float(x[k])):
			return false
	return String(x["formato"]) == FORMATO and int(x["v"]) == VERSION and x.get("entradas") is Array and (x["entradas"] as Array).size() <= MAX_ENTRADAS


static func validar(datos: Dictionary, c: Variant, huella_datos: String, semana: String = "") -> Dictionary:
	## {ok, motivo, resumen}: motivo es uno de RAZONES (vacía si ok). Con `semana` exige que el resultado sea de esa semana.
	if not _forma(c):
		return {"ok": false, "motivo": "formato", "resumen": {}}
	var x: Dictionary = c
	if semana != "" and String(x["semana"]) != semana:
		return {"ok": false, "motivo": "otra_semana", "resumen": {"semana": String(x["semana"])}}
	if DesafioSemanal.semana_de_clave(String(x["semana"])).is_empty():
		return {"ok": false, "motivo": "formato", "resumen": {}}
	if int(x["semilla"]) != DesafioSemanal.semilla(String(x["semana"])):
		return {"ok": false, "motivo": "alterado", "resumen": {}}  # la semilla sale de la semana: otra semilla es una semana cambiada a mano
	var partido := partido_de_semana(String(x["semana"]), DatosAntes.para(datos, x))
	if String(x["datos"]) != huella_datos.left(LARGO_DATOS) or String(x["partido"]) != huella_partido(partido):
		return {"ok": false, "motivo": "otra_version", "resumen": {}}
	partido.merge(_reglas(x))
	var g := {"version": ValidarGuardado.VERSION, "huella_datos": huella_datos, "semilla": int(x["semilla"]), "partido": partido, "entradas": sin_textos(x["entradas"])}  # sin textos del jugador, como en `carga`
	if not ValidarGuardado.guardado_valido(g):
		return {"ok": false, "motivo": "danado", "resumen": {}}
	var m := Partida.reproducir(datos, g)
	if m == null:
		return {"ok": false, "motivo": "danado", "resumen": {}}
	var razon := ""
	if m.estado.ciclo != 1 or not FINALES.has(m.estado.etapa):
		razon = "sin_terminar"
	elif m.mod.trucos.con_trucos():
		razon = "trucos"
	elif m.estado.calcular_huella().left(LARGO_HUELLA) != String(x["huella"]) or int(m.estado.resultado_final.get("puntaje", 0)) != int(x["puntaje"]) or m.estado.etapa != String(x["final"]):
		razon = "alterado"
	var r := resumen(m) if razon == "" else {}
	m.cerrar()
	return {"ok": razon == "", "motivo": razon, "resumen": r}


static func resumen(motor: MotorTurno) -> Dictionary:
	## Lo que se cuenta de una partida de desafío terminada: semana, escenario, puntaje, final, indicadores clave, la crisis (calidad y
	## decisiones), leyes aprobadas, cartas jugadas, obras y huella corta. Sin nombres.
	var est := motor.estado
	var d: Dictionary = est.partido.get("desafio", {})
	var r := {"semana": String(d.get("semana", "")), "escenario": String(d.get("escenario", "")), "modificador": String(d.get("modificador", "")),
		"puntaje": int(est.resultado_final.get("puntaje", 0)), "final": est.etapa, "semanas": mini(int(est.resultado_final.get("turnos", est.turno_actual)), motor.turnos_mandato()),
		"huella": est.calcular_huella().left(LARGO_HUELLA), "obras": int(est.resultado_final.get("obras", 0))}
	for k in ["aprobacion", "fiscal", "capital", "cohesion"]:
		r[k] = snappedf(est.ind(k), 0.1)
	var leyes := 0
	var cartas := 0
	for a in est.registro_acciones:
		var t := String(a.get("tipo", ""))
		if t == "votacion" and a.get("detalle") is Dictionary and bool((a["detalle"] as Dictionary).get("aprobada", false)):
			leyes += 1
	for e in est.entradas:
		if String(e.get("tipo", "")) == "jugar":
			cartas += 1
	r["leyes"] = leyes
	r["cartas"] = cartas
	r["crisis"] = _crisis(motor)
	return r


static func _crisis(motor: MotorTurno) -> Dictionary:
	## La crisis central: tipo, calidad («bueno», «medio», «malo»), si se dejó sola y las opciones elegidas en orden ({} si no alcanzó a estallar).
	var sala := motor.mod.sala
	var hist: Array = (sala.estado() as Dictionary).get("hist", [])
	if hist.is_empty():
		return {}
	var h: Dictionary = hist[0]
	var b: Dictionary = sala.cfg()["balance"]
	var pts := float(h["pts"])
	var ops: Array[String] = []
	var etapas: Array = sala.tipo(String(h["tipo"])).get("etapas", [])
	for i in range((h["dec"] as Array).size()):
		var idx := int(h["dec"][i])
		if i < etapas.size() and idx >= 0 and idx < (etapas[i]["opciones"] as Array).size():
			ops.append(String(etapas[i]["opciones"][idx]["id"]))
	return {"tipo": String(h["tipo"]), "calidad": "bueno" if pts >= float(b["bueno"]) else ("malo" if pts <= float(b["malo"]) else "medio"),
		"auto": bool(h["auto"]), "opciones": ops}
