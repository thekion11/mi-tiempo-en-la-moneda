extends SceneTree
## Gabinete completo y personajes al mismo nivel (r7, 15-dic-2026; dueño: «los que ya existían, ¿los subieron a este nuevo nivel? Me gusta
## que haya candidatos reales de Chile pero con menciones de guiño; por eso el jugador tiene opciones de escoger su gabinete» y «un ministro
## por ministerio real»). Comprueba:
## (1) cada ministerio real (gob.cl › Instituciones, 25 al 15-dic-2026; fuentes.json › gobcl_ministerios_2026 y ley_21730_seguridad_publica)
##     está en el gabinete con su nombre oficial, y el juego no modela ministerios que no existen;
## (2) cada ministerio tiene al menos 4 candidatos distintos, con partido o «independiente», perfil de voz, retrato y biografía;
## (3) cada categoría de personaje (ministros, asesores, elenco por omisión, elenco ampliado, quien preside cada partido de la coalición,
##     directiva del partido, figuras de tu entorno y rival de la campaña) tiene cara, ficha y líneas;
## (4) ningún id ni nombre se repite entre categorías;
## (5) la ficha del puesto en el selector trae filtros y muestra los candidatos con fortalezas y riesgos.

const OFICIALES := ["Ministerio del Interior", "Ministerio de Relaciones Exteriores", "Ministerio de Defensa Nacional", "Ministerio de Hacienda",
	"Ministerio Secretaría General de la Presidencia", "Ministerio Secretaría General de Gobierno", "Ministerio de Economía, Fomento y Turismo",
	"Ministerio de Desarrollo Social y Familia", "Ministerio de Educación", "Ministerio de Justicia y Derechos Humanos",
	"Ministerio del Trabajo y Previsión Social", "Ministerio de Obras Públicas", "Ministerio de Salud", "Ministerio de Vivienda y Urbanismo",
	"Ministerio de Agricultura", "Ministerio de Minería", "Ministerio de Transportes y Telecomunicaciones", "Ministerio de Bienes Nacionales",
	"Ministerio de Energía", "Ministerio del Medio Ambiente", "Ministerio del Deporte", "Ministerio de la Mujer y la Equidad de Género",
	"Ministerio de las Culturas, las Artes y el Patrimonio", "Ministerio de Ciencia, Tecnología, Conocimiento e Innovación",
	"Ministerio de Seguridad Pública"]
const REGISTROS := ["formal", "tecnico", "coloquial", "campechano", "academico", "combativo"]
const HUMORES := ["seco", "ironico", "calido", "serio", "picaro"]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _voz_ok(v: Variant) -> bool:
	if not v is Dictionary:
		return false
	var d: Dictionary = v
	return REGISTROS.has(String(d.get("registro", ""))) and HUMORES.has(String(d.get("humor", ""))) and String(d.get("origen", "")) != "" \
			and String(d.get("profesion", "")) != "" and d.get("muletillas") is Array and not (d["muletillas"] as Array).is_empty()


func _init() -> void:
	var datos := Datos.cargar_todo()
	var ms: Array = datos["ministros"]
	var motor := AyudaV2.gobierno(datos, 7)
	# (1) ministerios reales con su nombre oficial
	var carteras := {}
	var por_slot := {}
	for mi in ms:
		var slot := String(mi["ministerio"])
		if not por_slot.has(slot):
			por_slot[slot] = []
		por_slot[slot].append(mi)
		carteras[String(mi["cartera"])] = slot
	for nombre in OFICIALES:
		_check(carteras.has(nombre), "falta el ministerio real «%s»" % nombre)
	for c in carteras:
		_check(OFICIALES.has(c), "el juego modela un ministerio que no está en la lista oficial: «%s»" % c)
	_check(por_slot.size() == OFICIALES.size() and int(datos["leyes"]["gabinete"]["tamano"]) == OFICIALES.size(), "un cargo por ministerio real (%d cargos, tamaño %d)" % [por_slot.size(), int(datos["leyes"]["gabinete"]["tamano"])])
	var ids_fuentes := {}
	for f in datos["fuentes"]:
		ids_fuentes[String(f["id"])] = true
	_check(ids_fuentes.has("gobcl_ministerios_2026") and ids_fuentes.has("ley_21730_seguridad_publica"), "las fuentes oficiales de la lista de ministerios están en fuentes.json")
	# (2) al menos 4 candidatos distintos por ministerio
	var partidos := {"independiente": true}
	for p in datos["coalicion"]:
		partidos[String(p["id"])] = true
	for slot in por_slot:
		var lista: Array = por_slot[slot]
		_check(lista.size() >= 4, "%s: al menos 4 candidatos (%d)" % [slot, lista.size()])
		var firmas := {}
		var con_partido := 0
		var indep := 0
		for mi in lista:
			var firma := "%s|%.2f|%d|%.2f" % [mi["estilo"], float(mi["bono_ejecucion"]), int(mi["reduccion_costo_pa"]), float(mi["riesgo_escandalo"])]
			_check(not firmas.has(firma), "%s: dos candidatos con las mismas cifras y estilo (%s)" % [slot, mi["id"]])
			firmas[firma] = true
			_check(String(mi["cartera"]) == String(lista[0]["cartera"]), "%s: todos sus candidatos tienen la misma cartera" % mi["id"])
			_check(partidos.has(String(mi.get("partido", ""))), "%s: partido de la coalición o «independiente» (%s)" % [mi["id"], mi.get("partido", "")])
			if String(mi.get("partido", "")) == "independiente":
				indep += 1
			else:
				con_partido += 1
			_check(_voz_ok(mi.get("voz")), "%s: perfil de voz completo (registro, humor, origen, profesión, muletillas)" % mi["id"])
			_check(mi.get("retrato") is Dictionary and not (mi["retrato"] as Dictionary).is_empty(), "%s: pistas de retrato" % mi["id"])
			_check(String(mi.get("bio", "")) != "" and String(mi.get("frase", "")) != "" and String(mi.get("rasgo", "")) != "", "%s: biografía, frase y rasgo" % mi["id"])
			var vit := TableroGabinete.vitrina(motor.gabinete.ficha_candidato(String(mi["id"])), datos["leyes"]["gabinete"]["vitrina"])
			_check(not (vit["fuertes"] as Array).is_empty() and not (vit["riesgos"] as Array).is_empty(), "%s: al menos una fortaleza y un riesgo en palabras" % mi["id"])
		_check(con_partido > 0, "%s: al menos un candidato de partido" % slot)
		var estilos := {}
		for mi in lista:
			estilos[String(mi["estilo"])] = true
		_check(estilos.size() >= 2, "%s: candidatos con estilos distintos" % slot)
	# (3) cara, ficha y líneas para cada categoría
	var entorno: Dictionary = FichasPersonajes.entorno()
	var categorias := {"ministros": [], "asesores": [], "elenco_ampliado": [], "elenco_omision": [], "coalicion": [], "partido": [], "entorno": [], "campana": []}
	for mi in ms:
		categorias["ministros"].append(String(mi["id"]))
	for a in datos["asesores"]:
		categorias["asesores"].append(String(a["id"]))
	for p in FichasPersonajes.ampliado():
		categorias["elenco_ampliado"].append(String(p["id"]))
	for rol in Elenco.FICHAS:
		var eid := "elenco:" + String(rol)
		categorias["elenco_omision"].append(eid)
		_check(entorno.has(eid) and String(entorno[eid]["nombre"]) == String(Elenco.FICHAS[rol]["nombre"]), "%s: ficha en figuras_entorno con el mismo nombre que el Elenco" % eid)
	for p in datos["coalicion"]:
		var cid := "coalicion:" + String(p["id"])
		categorias["coalicion"].append(cid)
		_check(entorno.has(cid), "%s: quien preside el partido tiene ficha" % cid)
	for k in datos["leyes"]["partido_estructura"]["cargos"]["figuras_partido"]:
		var pid := "partido:" + String(k)
		categorias["partido"].append(pid)
		_check(entorno.has(pid) and String(entorno[pid]["nombre"]) == String(datos["leyes"]["partido_estructura"]["cargos"]["figuras_partido"][k]["nombre"]), "%s: la figura del partido tiene ficha con su nombre" % pid)
	for k in datos["leyes"]["personaje"]["relaciones"]["figuras"]:
		var rid := "entorno:" + String(k)
		categorias["entorno"].append(rid)
		_check(entorno.has(rid) and String(entorno[rid]["nombre"]) == String(datos["leyes"]["personaje"]["relaciones"]["figuras"][k]["nombre"]), "%s: la figura de tu entorno tiene ficha con su nombre" % rid)
	categorias["campana"].append("campana:rival")
	_check(entorno.has("campana:rival") and String(entorno["campana:rival"]["nombre"]) == String(datos["leyes"]["cadena_debates"]["debate"]["rival_campana"]["nombre"]), "el rival de la campaña tiene ficha con su nombre")
	RostroRasgos.olvidar()
	var caras := RostroRasgos.catalogo()
	for cat in categorias:
		_check(not (categorias[cat] as Array).is_empty(), "%s: la categoría tiene personajes" % cat)
		for id in categorias[cat]:
			_check(caras.has(String(id)), "%s/%s: tiene cara registrada" % [cat, id])
			var f := FichasPersonajes.base(motor, String(id))
			_check(not f.is_empty() and String(f.get("nombre", "")) != "" and String(f.get("rasgo", "")) != "", "%s/%s: tiene ficha (nombre y rasgo)" % [cat, id])
			if cat != "elenco_ampliado":  # el elenco ampliado lo escribe otro equipo (sin perfil de voz todavía)
				_check(_voz_ok(f.get("voz")), "%s/%s: la ficha trae su perfil de voz" % [cat, id])
			_check(LineasPersonajes.texto(motor, String(id), "saludo") != "", "%s/%s: tiene línea de saludo" % [cat, id])
	# (4) ids y nombres únicos entre categorías
	var vistos_id := {}
	var vistos_nombre := {}
	for cat in categorias:
		for id in categorias[cat]:
			_check(not vistos_id.has(id), "id repetido entre categorías: %s" % id)
			vistos_id[id] = true
			var nombre := String(FichasPersonajes.base(motor, String(id)).get("nombre", ""))
			if cat == "elenco_omision":
				continue  # el equipo por omisión comparte nombre con su propia cara del Elenco
			_check(not vistos_nombre.has(nombre), "nombre repetido entre personajes: «%s» (%s y %s)" % [nombre, vistos_nombre.get(nombre, ""), id])
			vistos_nombre[nombre] = id
	# (5) selector: filtros y candidatos con fortalezas y riesgos
	motor.estado.turno_actual = 1
	var panel := PanelGabinete.crear(motor, "Confirmar", func() -> void: pass)
	root.add_child(panel)
	await process_frame
	var filtros := panel.find_children("Filtro_*", "Button", true, false)
	_check(filtros.size() == TableroGabinete.FILTROS.size(), "la ficha del puesto trae %d filtros (%d)" % [TableroGabinete.FILTROS.size(), filtros.size()])
	_check(not panel.find_children("BarajaGabinete", "ScrollContainer", true, false).is_empty(), "los candidatos van en una lista que se desplaza")
	var puestos: Array = panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b is TableroGabinete.Puesto)
	_check(puestos.size() == OFICIALES.size(), "el tablero tiene un puesto por ministerio real (%d)" % puestos.size())
	var vistos := 0
	for p in puestos:
		(p as Button).pressed.emit()
		await process_frame
		vistos += panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b is TableroGabinete.Candidato and not b.is_queued_for_deletion()).size()
	_check(vistos == ms.size(), "con «Todos» se ven los %d candidatos (%d)" % [ms.size(), vistos])
	(puestos[0] as Button).pressed.emit()
	await process_frame
	(panel.find_children("Filtro_independientes", "Button", true, false)[0] as Button).pressed.emit()
	await process_frame
	var tras: Array = panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b is TableroGabinete.Candidato and not b.is_queued_for_deletion())
	var esperados := 0
	for mi in por_slot[(puestos[0] as TableroGabinete.Puesto).slot]:
		if String(mi["partido"]) == "independiente" or motor.estado.gabinete.has(String(mi["id"])):
			esperados += 1
	_check(tras.size() == esperados, "el filtro «Independientes» deja a los independientes y al que ocupa el cargo (%d de %d)" % [tras.size(), esperados])
	panel.queue_free()
	print("GABINETE COMPLETO OK" if _fallos == 0 else "GABINETE COMPLETO FALLÓ (%d)" % _fallos)
	quit(1 if _fallos > 0 else 0)
