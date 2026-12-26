extends SceneTree
## Legitimidad en vez de aprobación (R1-dictadura, 22-dic-2026; sim/escenario_legitimidad.gd, sim/epoca_legitimidad.gd; docs/EPOCAS.md ›
## Legitimidad): los gobiernos del régimen militar traen el campo «legitimidad» con presiones fechadas y con fuente, y los demás no; la
## presión resta cada semana con su motivo y la partida queda por debajo de la misma partida sin el campo; replay e instantánea iguales;
## campos malos rechazados; sin «Mejor que el original» ni logros que celebran; sin elección presidencial ni debate del presupuesto en las
## épocas sin Congreso; rótulo «Legitimidad», hoja de memoria con la fuente y «Recordar», aviso de contexto en la hoja de inicio y final sobrio.

const REGIMEN := ["gob_junta_1973", "gob_reformas_1975", "gob_crisis_1981", "gob_apertura_1985", "gob_plebiscito_1988"]
const OTROS := ["gob_allende_1970", "gob_aylwin_1990", "gob_valdivia_1541", "gob_ibanez_1927"]
const CON_CONGRESO := ["evt_elecciones_a4", "evt_presupuesto_a1", "evt_presupuesto_a2", "evt_vota_presupuesto_a1"]

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _esc(datos: Dictionary, gob: String) -> Dictionary:
	return Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)


func _partido(datos: Dictionary, esc: Variant) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["previa"] = true
	partido["semana_partido"] = true
	if esc != null:
		partido["escenario"] = esc
	return partido


func _foto(m: MotorTurno) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _campos(datos: Dictionary) -> void:
	for gob in REGIMEN:
		var esc := _esc(datos, gob)
		var leg := EscenarioLegitimidad.de(esc)
		_check(Escenario.errores(esc, datos).is_empty(), "%s: válido con la legitimidad (%s)" % [gob, str(Escenario.errores(esc, datos))])
		_check(String(leg.get("rotulo", "")) == "legitimidad" and float(leg.get("deriva_semanal", 0.0)) > 0.0, "%s: se mide por legitimidad" % gob)
		var ps: Array = leg.get("presiones", [])
		_check(not ps.is_empty() and ps.all(func(p: Dictionary) -> bool: return String(p.get("fuente", "")) != "" and int(p["desde"]) >= 1 and int(p["desde"]) <= int(p["hasta"])), "%s: presiones con fuente y semanas en orden" % gob)
		_check(EscenarioLegitimidad.epilogo(esc).contains("1988"), "%s: epílogo de memoria con el plebiscito" % gob)
		_check(esc.has(EscenarioCamaras.SIN), "%s: sin Congreso" % gob)
		var q: Array = esc.get("quitar_eventos", [])
		var mv: Dictionary = esc.get("mover_eventos", {})
		for id in CON_CONGRESO:
			_check(q.has(id) and not mv.has(id), "%s: sin «%s» (supone un Congreso)" % [gob, id])
		var txt := JSON.stringify(leg).to_lower()
		_check(not txt.contains("víctima") or txt.contains("reconoció a las víctimas"), "%s: ninguna presión cuenta víctimas" % gob)
	var ids := {}
	for p in EscenarioLegitimidad.de(_esc(datos, "gob_crisis_1981")).get("presiones", []):
		ids[String(p["id"])] = p
	_check(ids.has("protestas") and ids.has("crisis_1982") and ids.has("onu") and ids.has("vicaria"), "1981: protestas, crisis de 1982, ONU y Vicaría (%s)" % str(ids.keys()))
	_check(ids.has("protestas") and int(ids["protestas"]["desde"]) > 100, "1981: las protestas empiezan en 1983, no al inicio")
	var ids75 := {}
	for p in EscenarioLegitimidad.de(_esc(datos, "gob_reformas_1975")).get("presiones", []):
		ids75[String(p["id"])] = p
	_check(ids75.has("recesion_1975") and int(ids75["recesion_1975"]["desde"]) == 1, "1975: la recesión pesa desde el inicio")
	for gob in OTROS:
		var esc := _esc(datos, gob)
		_check(not EscenarioLegitimidad.hay(esc), "%s: se mide por aprobación" % gob)
	var ue := _esc(datos, "gob_allende_1970")
	_check(not (ue.get("quitar_eventos", []) as Array).has("evt_elecciones_a4") and (ue.get("mover_eventos", {}) as Dictionary).has("evt_presupuesto_a1"), "con Congreso siguen la elección y el presupuesto")
	var val := _esc(datos, "gob_valdivia_1541")
	_check((val.get("quitar_eventos", []) as Array).has("evt_presupuesto_a1") and not (val.get("mover_eventos", {}) as Dictionary).has("evt_presupuesto_a1"), "la Colonia tampoco tiene debate del presupuesto")


func _malos(datos: Dictionary) -> void:
	var base: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	var r := Escenario.reglas(datos)
	var dias := int(datos["leyes"]["hemiciclo"]["duracion_mandato_dias"])
	var ok := {"id": "onu", "desde": 1, "hasta": 10, "semanal": 0.2, "texto": "Condena de la ONU"}
	var muchos: Array = []
	for _i in range(int(r["max_presiones_legitimidad"]) + 1):
		muchos.append(ok)
	var malos: Array = [[], {"rotulo": "carisma"}, {"rotulo": "legitimidad", "extra": 1}, {"rotulo": "legitimidad", "deriva_semanal": -1},
		{"rotulo": "legitimidad", "deriva_semanal": float(r["max_semanal_legitimidad"]) + 1.0}, {"rotulo": "legitimidad", "deriva_semanal": true},
		{"rotulo": "legitimidad", "deriva_semanal": NAN}, {"rotulo": "legitimidad", "presiones": {}}, {"rotulo": "legitimidad", "presiones": [5]},
		{"rotulo": "legitimidad", "presiones": [_con(ok, "desde", 0)]}, {"rotulo": "legitimidad", "presiones": [_con(ok, "desde", 11)]},
		{"rotulo": "legitimidad", "presiones": [_con(ok, "hasta", dias + 1)]}, {"rotulo": "legitimidad", "presiones": [_con(ok, "texto", "")]},
		{"rotulo": "legitimidad", "presiones": [_con(ok, "texto", "ver www.x.cl")]}, {"rotulo": "legitimidad", "presiones": [_con(ok, "puntos", 1)]},
		{"rotulo": "legitimidad", "presiones": [_con(ok, "semanal", "1")]}, {"rotulo": "legitimidad", "presiones": muchos},
		{"rotulo": "legitimidad", "epilogo": "x".repeat(int(r["max_epilogo_legitimidad"]) + 1)}]
	for malo in malos:
		var e := base.duplicate(true)
		e[EscenarioLegitimidad.CAMPO] = malo
		_check(not Escenario.errores(e, datos).is_empty(), "legitimidad mala rechazada: %s" % str(malo).left(90))
	var bueno := base.duplicate(true)
	bueno[EscenarioLegitimidad.CAMPO] = {"rotulo": "legitimidad", "deriva_semanal": 0.5, "texto_deriva": "Aislamiento", "presiones": [ok, _con(_con(ok, "desde", dias), "hasta", dias)]}
	_check(Escenario.errores(bueno, datos).is_empty(), "legitimidad buena aceptada: %s" % str(Escenario.errores(bueno, datos)))
	var seg := base.duplicate(true)
	seg[EscenarioLegitimidad.CAMPO] = {"rotulo": "legitimidad", "deriva_semanal": 1e9}
	_check(not Escenario.errores(seg, datos, false).is_empty(), "la seguridad acota la deriva sin reglas.json")
	_check(not Escenario.forma_valida(_con(base, EscenarioLegitimidad.CAMPO, [])), "forma: el campo es un objeto")


func _con(d: Dictionary, k: String, v: Variant) -> Dictionary:
	var c := d.duplicate(true)
	c[k] = v
	return c


func _partida(datos: Dictionary) -> void:
	var esc := _esc(datos, "gob_crisis_1981")
	var sin := esc.duplicate(true)
	sin.erase(EscenarioLegitimidad.CAMPO)
	var m := Partida.crear(datos, 21, _partido(datos, esc))
	var m0 := Partida.crear(datos, 21, _partido(datos, sin))
	_check(m.estado.etapa == "gobierno" and m0.estado.etapa == "gobierno", "las dos partidas empiezan en el gobierno")
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	m0.elegir_gabinete(m0.estado.gabinete.duplicate())
	var deriva := String(EscenarioLegitimidad.de(esc)["texto_deriva"])
	var con_motivo := false
	var total_deriva := 0.0
	for _s in range(30):
		m.terminar_turno()
		m0.terminar_turno()
		for f in m.motivos_semana():
			con_motivo = con_motivo or String(f["causa"]) == deriva
		for f in m.fx.motivos_de("aprobacion")["filas"]:
			con_motivo = con_motivo or String(f["causa"]) == deriva
			total_deriva += float(f["delta"]) if String(f["causa"]) == deriva else 0.0
	_check(con_motivo, "la presión sale en los motivos de la semana con su texto")
	# Integración de las rondas 12 a 14: sin jugar, las dos partidas llegan al piso ideológico (cerca de 21-22) antes de la semana 30 y desde
	# ahí el azar de los eventos decide cuál queda una décima arriba; la presión se mide en lo que resta cada semana, no en el final.
	_check(total_deriva < 0.0, "la presión baja la legitimidad (%.1f en 30 semanas; final %.1f frente a %.1f sin el campo)" % [total_deriva, m.estado.ind("aprobacion"), m0.estado.ind("aprobacion")])
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h")))
	_check(ValidarGuardado.guardado_valido(g), "el guardado con legitimidad valida")
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and _foto(rep) == _foto(m), "reproducir el guardado da la misma partida")
	var rest := Instantanea.restaurar(datos, int(m.estado.semilla), Instantanea.leer(Instantanea.tomar(m, "h", "s")))
	_check(rest != null and _foto(rest) == _foto(m), "la instantánea restaura la misma partida")
	var n := Partida.crear(datos, 21, _partido(datos, null))
	n.terminar_turno()
	_check(not EscenarioLegitimidad.hay(n.estado.partido.get("escenario")), "una partida normal no se mide por legitimidad")
	# logros: jugando como el gobernante con buena legitimidad, ni «Mejor que el original» ni los que celebran
	LogrosEscenario.prefijo = "user://prueba_legitimidad_"
	var cond := {}
	for l in LogrosEscenario.catalogo():
		cond[String(l["id"])] = l["condicion"]
	var inf := EpocaModos.info(datos, Epoca.epoca_de("gob_crisis_1981"), "gob_crisis_1981", esc)
	var como := EpocaModos.con_modo(esc, EpocaModos.JUGAR_COMO, inf)
	var mc := Partida.crear(datos, 22, _partido(datos, como))
	var mc0 := Partida.crear(datos, 22, _partido(datos, _sin_leg(como)))
	for x in [mc, mc0]:
		x.mandato.finalizar("fin_mandato")
		x.estado.resultado_final["aprobacion"] = 95.0
	for id in ["esc_mejor", "esc_respaldo", "esc_mandato", "esc_directo"]:
		_check(cond.has(id) and bool(cond[id].get("celebra", false)), "«%s» está marcado como celebración" % id)
		_check(not LogrosEscenario.cumple(mc, cond.get(id, {})), "jugando como la Junta no se da «%s»" % id)
	for l in LogrosEscenario.catalogo():
		_check(not String(l["id"]).begins_with("esc_ep_") or not LogrosEscenario.cumple(mc, l["condicion"]), "jugando como la Junta no se da «%s» (R25)" % l["id"])
	_check(LogrosEscenario.cumple(mc0, cond["esc_mejor"]), "sin el campo, el mismo modo sí daría «Mejor que el original» (la regla es la legitimidad)")
	_check(not LogrosEscenario.revisar(mc, "2026-12-22").has("esc_mejor"), "revisar no suma «Mejor que el original» en el régimen")
	# final sobrio
	var det := FinLegitimidad.detalle(mc)
	_check(det.contains("legitimidad") and not det.contains("aprobación"), "final: %s" % det)
	var sec := FinLegitimidad.seccion(mc)
	_check(sec != null and _textos(sec).contains("1988"), "final: lo que vino después, con el plebiscito")
	if sec != null:
		sec.free()
	_check(SeccionHistoria.resultado(mc).contains("legitimidad"), "«Tu partida» dice legitimidad: %s" % SeccionHistoria.resultado(mc))
	for x in [m, m0, rep, rest, n, mc, mc0]:
		if x != null:
			x.cerrar()


func _sin_leg(e: Dictionary) -> Dictionary:
	var c := e.duplicate(true)
	c.erase(EscenarioLegitimidad.CAMPO)
	return c


func _textos(n: Node) -> String:
	var out := ""
	if n is Label:
		out += (n as Label).text + "\n"
	elif n is Button:
		out += (n as Button).text + "\n"
	for h in n.get_children():
		out += _textos(h)
	return out


func _interfaz(datos: Dictionary) -> void:
	var esc := _esc(datos, "gob_reformas_1975")
	_check(RotuloIndicador.largo(esc) == "Legitimidad" and RotuloIndicador.corto(esc) == "Legit.", "rótulo en un gobierno del régimen")
	_check(RotuloIndicador.largo({}) == "Aprobación" and RotuloIndicador.corto(null) == "Aprob.", "rótulo sin escenario")
	RotuloIndicador.fijar(esc)
	_check(RotuloIndicador.largo() == "Legitimidad" and TelonSemana.lineas_motivos([{"ind": "aprobacion", "delta": -1.5, "causa": "x"}])[0].begins_with("Legitimidad"), "la semana dice «Legitimidad»")
	RotuloIndicador.fijar(null)
	_check(RotuloIndicador.largo() == "Aprobación", "otra partida vuelve a «Aprobación»")
	_check(HojaInicio.con_memoria(esc) and HojaInicio.con_memoria(_esc(datos, "gob_pedro_montt_1906")), "aviso de contexto en el régimen y en un gobierno con matanzas (1907)")
	_check(not HojaInicio.con_memoria(Datos.leer_json("res://data/escenarios/chile_2025.json")), "chile_2025 no trae aviso de contexto")
	var padre := Control.new()
	root.add_child(padre)
	var hoja := HojaInicio.abrir(padre, esc, func(_c: Dictionary) -> void: pass)
	_check(hoja.find_child("AvisoContexto", true, false) != null, "la hoja «¿Desde dónde quieres jugar?» lleva el aviso de contexto")
	hoja.free()
	var h2 := HojaInicio.abrir(padre, Datos.leer_json("res://data/escenarios/chile_2025.json"), func(_c: Dictionary) -> void: pass)
	_check(h2.find_child("AvisoContexto", true, false) == null, "sin aviso en Chile 2025")
	h2.free()
	var ficha := FichaEscenario.texto(esc, datos)
	_check(ficha.contains("Se mide por legitimidad"), "la ficha dice que se mide por legitimidad")
	var ev: Dictionary = {}
	for e in esc.get("eventos", []):
		if bool(e.get("memoria", false)):
			ev = e
			break
	var vista := {"id": ev.get("id", ""), "titulo": ev.get("titulo", ""), "descripcion": ev.get("descripcion", ""), "hora": "10:00", "memoria": true,
		"historia": ev.get("historia", ""), "fuente": ev.get("fuente", ""), "fecha_real": (ev.get("meta", {}) as Dictionary).get("fecha_real", ""), "votacion": null, "efectos": []}
	var llamado := {"n": 0}
	var capa := OverlaysDia.evento(vista, func() -> void: llamado["n"] = int(llamado["n"]) + 1, {})
	padre.add_child(capa)
	var t := _textos(capa)
	_check(capa.name == "HojaMemoria" and t.contains("MEMORIA") and not t.contains("EVENTO ·") and t.contains(String(ev.get("fuente", "?"))), "la hoja de memoria muestra la fuente y no la hora")
	var b := capa.find_child("Recordar", true, false) as Button
	_check(b != null and b.text == "Recordar" and b.size.y >= 0.0 and b.custom_minimum_size.y >= 44.0, "botón «Recordar» táctil")
	if b != null:
		b.pressed.emit()
		b.pressed.emit()
	_check(int(llamado["n"]) == 1, "«Recordar» sigue una sola vez")
	_check(HojaMemoria.fecha("1973-09-11") == "11 de septiembre de 1973" and HojaMemoria.fecha("1974") == "1974", "fecha del aviso en palabras")
	padre.free()


func _init() -> void:
	var datos := Datos.cargar_todo()
	Idioma.aplicar("es")
	_campos(datos)
	_malos(datos)
	_partida(datos)
	_interfaz(datos)
	if FileAccess.file_exists("user://prueba_legitimidad_logros_escenario.json"):
		DirAccess.remove_absolute("user://prueba_legitimidad_logros_escenario.json")
	print("OK test_epocas_legitimidad" if fallos == 0 else "FALLOS: %d" % fallos)
	quit(1 if fallos else 0)
