class_name Coleccion
extends RefCounted
## Colección entre partidas (mejora 3 del estudio de mercado, dueño 8-dic-2026: «si lanza las mejoras de estudio de mercado»):
## los finales con nombre (data/leyes.json › finales) y los logros (MotorLogros) que el jugador ya alcanzó alguna vez, guardados
## en user://coleccion.json, aparte de la partida (no toca el guardado ni la huella). Las partidas «con trucos» no suman.
## Los ids son estables para conectarlos más adelante con Google Play Games / Steam: `al_desbloquear` recibe («final» | «logro», id).
## 14-dic-2026: también guarda los logros para rejugar (LogrosCarrera; en «logros», con ids que no chocan con los del gobierno) y su
## progreso en «progreso» = {partidas, mandatos, mejores: {campo: mejor marca}, contados: {semilla:ciclo:etapa: true}}. Un archivo viejo
## sin «progreso» se lee igual (parte de cero); cada fin de periodo cuenta una sola vez aunque la pantalla se abra de nuevo.
## 29-dic-2026: «progreso» guarda también tus mejores gobiernos terminados en «gobiernos» = [{nombre, tramo, puntaje, clave}], para elegir uno
## como recuerdo al empezar otra partida (RecuerdoLegado).
## 22-dic-2026 (§FD): una partida con escenario no suma aquí; tiene sus logros aparte (LogrosEscenario).

const ARCHIVO := "coleccion.json"

static var prefijo := "user://"  # solo lo cambian las pruebas, para no tocar la colección real
static var al_desbloquear := Callable()  # gancho para una futura integración con logros de tienda


static func ruta() -> String:
	return prefijo + ARCHIVO


static func cargar() -> Dictionary:
	## {finales: {id: fecha}, logros: {id: fecha}, progreso: {partidas, mandatos, mejores, contados}}; vacía si no existe o está dañada.
	var base := {"finales": {}, "logros": {}, "quitados": {}, "progreso": {"partidas": 0, "mandatos": 0, "mejores": {}, "contados": {}, "gobiernos": []}}
	if not FileAccess.file_exists(ruta()):
		return base
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta()))
	if not (d is Dictionary):
		return base
	for k in ["finales", "logros", "quitados"]:
		if (d as Dictionary).get(k) is Dictionary:
			base[k] = d[k]
	var p: Variant = (d as Dictionary).get("progreso")
	if p is Dictionary:
		for k in ["partidas", "mandatos"]:
			if p.get(k) is float or p.get(k) is int:
				base["progreso"][k] = int(p[k])
		for k in ["mejores", "contados"]:
			if p.get(k) is Dictionary:
				base["progreso"][k] = p[k]
		if p.get("gobiernos") is Array:
			base["progreso"]["gobiernos"] = p["gobiernos"]
	return base


static func _guardar(c: Dictionary) -> void:
	var f := FileAccess.open(ruta(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(c))
	PremiosVisuales.olvidar()


static func quitar_premio(id: String, si: bool) -> void:
	## Recuerda qué premios visuales no quieres ver en tu retrato (PremiosVisuales).
	var c := cargar()
	if si:
		c["quitados"][id] = true
	else:
		(c["quitados"] as Dictionary).erase(id)
	_guardar(c)


static func registrar(final_id: String, logros: Array, fecha: String = "", c: Dictionary = {}) -> Dictionary:
	## Suma el final y los logros de una partida; devuelve {finales: [nuevos], logros: [nuevos]}. Idempotente. `c`: colección ya cargada
	## (se guarda siempre que se pase, para no perder el progreso que trae).
	var forzar := not c.is_empty()
	if c.is_empty():
		c = cargar()
	var nuevos := {"finales": [], "logros": []}
	if fecha == "":
		fecha = Time.get_date_string_from_system()
	var pares := [["finales", [final_id] if final_id != "" else []], ["logros", logros]]
	for par in pares:
		for id in par[1]:
			if not (c[par[0]] as Dictionary).has(String(id)):
				c[par[0]][String(id)] = fecha
				nuevos[par[0]].append(String(id))
				if al_desbloquear.is_valid():
					al_desbloquear.call("final" if par[0] == "finales" else "logro", String(id))
	if forzar or not (nuevos["finales"].is_empty() and nuevos["logros"].is_empty()):
		_guardar(c)
	return nuevos


const MAX_CONTADOS := 300  # fines de periodo recordados para no contarlos dos veces (los más viejos se olvidan)


static func registrar_partida(motor: MotorTurno) -> Dictionary:
	## Al ver la pantalla de fin: el final alcanzado, los logros del gobierno y los logros para rejugar que cumple el periodo (nada si
	## hubo trucos). Devuelve {finales: [nuevos], logros: [nuevos], carrera: [ids de logros para rejugar que cumple este periodo],
	## periodo_nuevo: true si es la primera vez que se cuenta este fin de periodo}.
	if motor.mod.trucos.con_trucos():
		return {"finales": [], "logros": [], "carrera": [], "periodo_nuevo": false}
	if LogrosEscenario.con_escenario(motor):  # §FD: una partida con escenario solo suma a sus logros aparte (ni colección, ni Steam, ni el contador)
		return {"finales": [], "logros": [], "carrera": [], "periodo_nuevo": false, "escenario": LogrosEscenario.revisar(motor)}
	var fin := motor.mandato.epilogo()
	var final_id := String(fin.get("id", ""))
	var sec_id := String((fin.get("reeleccion", {}) as Dictionary).get("id", ""))  # repaso 29-dic: la línea de reelección también se colecciona
	var leyes := motor.catalogo_leyes
	var c := cargar()
	var pr: Dictionary = c["progreso"]
	var e := motor.estado
	var clave := "%d:%d:%s" % [e.semilla, e.ciclo, e.etapa]
	var r: Dictionary = fin.get("resumen", Desenlaces.resumen(motor)) if Desenlaces.activo(leyes) else {}
	var periodo_nuevo := not (pr["contados"] as Dictionary).has(clave)
	if periodo_nuevo:
		pr["contados"][clave] = true
		pr["partidas"] = int(pr["partidas"]) + 1
		pr["mandatos"] = int(pr["mandatos"]) + (1 if e.etapa == "fin_mandato" else 0)
		while (pr["contados"] as Dictionary).size() > MAX_CONTADOS:
			pr["contados"].erase(pr["contados"].keys()[0])
	pr["gobiernos"] = con_gobierno(pr["gobiernos"], RecuerdoLegado.ficha(motor), leyes)
	var carrera: Array[String] = []
	if not r.is_empty():
		var vistos: int = (c["finales"] as Dictionary).size() + (0 if final_id == "" or (c["finales"] as Dictionary).has(final_id) else 1) + (0 if sec_id == "" or (c["finales"] as Dictionary).has(sec_id) else 1)
		var rc := LogrosCarrera.con_coleccion(r, vistos, int(pr["mandatos"]), int(pr["partidas"]))
		pr["mejores"] = LogrosCarrera.mejores(pr["mejores"], rc, leyes)
		carrera = LogrosCarrera.cumplidos(rc, leyes)
	var res := registrar(final_id, Array(motor.mod.logros.desbloqueados().keys()) + Array(carrera), "", c)
	if sec_id != "":
		registrar(sec_id, [], "", c)  # no entra en el aviso «Nuevo en tu colección: final …», que nombra el final principal
	res["carrera"] = carrera
	res["premios"] = PremiosVisuales.recien((c["logros"] as Dictionary).size() - (res["logros"] as Array).size(), (c["logros"] as Dictionary).size())
	res["periodo_nuevo"] = periodo_nuevo  # Estadisticas cuenta cada fin de periodo una sola vez
	return res


static func con_gobierno(gobiernos: Array, ficha: Dictionary, leyes: Dictionary) -> Array[Dictionary]:
	## La lista de tus mejores gobiernos con el de `ficha` (RecuerdoLegado.ficha; {} = ninguno). El mismo fin de periodo no entra dos veces.
	if not leyes.has("recuerdo_legado"):  # una partida empezada antes, con sus datos: no toca lo que ya hay anotado
		var igual: Array[Dictionary] = []
		igual.assign(gobiernos.filter(func(g: Variant) -> bool: return g is Dictionary))
		return igual
	var lista := gobiernos.filter(func(g: Variant) -> bool: return not (g is Dictionary) or g.get("clave") != ficha.get("clave", ""))
	if not ficha.is_empty():
		lista.append(ficha)
	var res := RecuerdoLegado.ofrecidos(lista, leyes)
	res.reverse()  # del peor al mejor: a igual puntaje, el más reciente queda al final
	return res


static func texto_nuevos(nuevos: Dictionary, titulo_final: String) -> String:
	## «Nuevo en tu colección: final «…» y 2 logros» ("" si nada es nuevo); con escenario, sus logros aparte (LogrosEscenario).
	if not (nuevos.get("escenario", []) as Array).is_empty():
		return LogrosEscenario.texto_nuevos(nuevos["escenario"])
	var partes: Array[String] = []
	if not (nuevos["finales"] as Array).is_empty():
		partes.append(Idioma.t("final «%s»") % titulo_final)
	if not (nuevos["logros"] as Array).is_empty():
		partes.append(Tema.cuantos((nuevos["logros"] as Array).size(), "logro", "logros"))
	for nombre: String in nuevos.get("premios", []):
		partes.append(Idioma.t("premio para tu retrato: %s") % nombre)
	return "" if partes.is_empty() else Idioma.t("Nuevo en tu colección: ") + Idioma.t(" y ").join(partes)
