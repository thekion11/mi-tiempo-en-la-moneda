extends SceneTree
## «{candidato} votó contra ti» detiene algo real (registro de la semana 29-dic-2026, punto 14: «la Corte Suprema dice que detuvo tu
## decreto, y no detiene nada»; sim/fallo_suprema.gd). Sin decretos ni obras el fallo nunca aparece y, pasada la espera, se descarta;
## con decretos, detiene el más reciente (lo nombra y le devuelve la mitad de sus efectos); si lo último fue una obra en construcción,
## la paraliza; un decreto ya detenido no se detiene dos veces; y el perfil del ministro que nombraste pesa en la probabilidad
## (independiente > neutro > cercano > 0), como dice el diseño de instituciones §5. Repaso 29-dic: se revierte la mitad de lo que de
## verdad ganaste al dictarlo (con su escala y en su región; lo que costó no vuelve), sin sus efectos a futuro; solo un decreto que
## rigió (no una cadena nacional, una gira ni una carta que nunca rigió); y la obra se detiene sin avanzar ni retroceder, la vista dice
## «Detenida por la Corte Suprema» (no «por un imprevisto») y la marca se borra al terminar la pausa.

const TIPO := "tu_juez_falla_en_contra"
const D1 := "hac_regla_fiscal"
const D2 := "eco_pyme_credito"
const OBRA := "obr_hospital_regional"

var _fallos := 0
var datos: Dictionary


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO SUPREMA: ", msg)


func _init() -> void:
	await process_frame  # se cambia el idioma a inglés (ObrasLista.detenida): sin el árbol en marcha, Godot aborta al salir
	datos = Datos.cargar_todo()
	_sin_decretos()
	_decreto()
	_regional()
	_decretos()
	_obra()
	_perfiles()
	print("FALLO SUPREMA: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _motor(semilla: int) -> MotorTurno:
	## Gobierno con un ministro independiente de la Suprema nombrado y su fallo en contra programado para esta semana.
	var m := AyudaV2.gobierno(datos, semilla)
	var nom := m.mod.nom
	_check(nom.activo(), "la quina corre en esta partida")
	var s := nom.st()
	var x := nom.candidato("q_larrondo")
	s["jefes"]["ministro_suprema"] = {"id": "q_larrondo", "nombre": String(x["nombre"]), "cargo": "Ministro de la Corte Suprema", "sem": m.eventos.semana_abs(),
		"perfil": nom.perfil_de(x), "indep": int(x["independencia"]), "cerc": int(x["cercania"]), "merito": int(x["merito"]), "c": m.estado.ciclo, "rem": false}
	s["prog"] = [{"sem": m.eventos.semana_abs(), "tipo": TIPO, "cargo": "ministro_suprema", "cand": "q_larrondo"}]
	return m


func _jugar(m: MotorTurno, id: String, region: String = "") -> void:
	m.estado.mano.append(m._cartas_por_id[id])
	m.estado.pa_actual = 99
	var r := m.jugar_carta(m.estado.mano.size() - 1, "", region)
	_check(bool(r.get("ok", false)) and not r.has("representado"), "%s se juega y rige (%s)" % [id, str(r.get("razon", ""))])


func _fallo(m: MotorTurno) -> Dictionary:
	## Corre la semana de los nombrados y devuelve el fallo en contra si llegó ({} si no).
	NombramientosSenado.semana(m, m.mod.nom, m.mod.nom.st(), m.eventos.semana_abs())
	for e in m.mod.nom.eventos_semana():
		if String(e["id"]).begins_with(Nombramientos.PREFIJO + TIPO):
			return e
	return {}


func _sin_decretos() -> void:
	var m := _motor(9100)
	var vistos := 0
	for _k in range(12):  # semanas reales de gobierno sin jugar cartas: el fallo no tiene qué detener
		m.estado.semanas_en_crisis = 0
		m.terminar_turno()
		vistos += m.ultimos_eventos.filter(func(e: Dictionary) -> bool: return String(e["id"]).begins_with(Nombramientos.PREFIJO + TIPO)).size()
		vistos += m.mod.nom.pendientes().filter(func(e: Dictionary) -> bool: return String(e["id"]).begins_with(Nombramientos.PREFIJO + TIPO)).size()
	_check(vistos == 0, "sin decretos ni obras el fallo no aparece (%d veces)" % vistos)
	var s := m.mod.nom.st()
	_check((s["prog"] as Array).size() == 1, "el fallo sigue esperando algo que detener")
	var sem := m.eventos.semana_abs()
	var espera := int(m.mod.nom.cfg()["eventos"][TIPO].get("detiene", {}).get("espera_semanas", 52))
	for k in range(espera + 2):
		NombramientosSenado.semana(m, m.mod.nom, s, sem + k)
		_check(m.mod.nom.eventos_semana().is_empty(), "semana +%d: sin decretos no llega el fallo" % k)
	_check((s["prog"] as Array).is_empty(), "pasada la espera, el fallo sin objeto se descarta")
	m.cerrar()


func _decreto() -> void:
	var m := _motor(9200)
	_jugar(m, D1)
	_jugar(m, D2)
	_jugar(m, "pol_cadena")  # una cadena nacional no es un decreto: el fallo no la toca
	var cfg: Dictionary = m.mod.nom.cfg()["eventos"][TIPO].get("detiene", {"revierte_ind": [], "revierte": 0.0, "obra_dias": -1})  # en main no existe: falla, no se cae
	var rec: Dictionary = {}
	for r in m.mod.nom.leer().get("rigen", []):
		if String(r["carta"]) == D2:
			rec = r
	_check(not rec.is_empty(), "al dictarlo con un fallo en espera queda medido lo que de verdad cambió")
	var gano := {}
	for x in rec.get("ef", []):
		gano[String(x["ind"])] = float(x["delta"])
	var f0 := m.estado.ind("fiscal")
	var k0 := m.estado.ind("capital")
	var a0 := m.estado.ind("aprobacion")
	var ev := _fallo(m)
	var titulo := String(m._cartas_por_id[D2]["titulo"])
	_check(not ev.is_empty(), "con decretos, llega el fallo")
	_check(String(ev.get("descripcion", "")).contains("«%s»" % titulo), "el fallo nombra el decreto más reciente, no la cadena nacional (%s)" % ev.get("descripcion", ""))
	_check(not String(ev.get("descripcion", "")).contains(String(m._cartas_por_id[D1]["titulo"])), "y no el anterior")
	_check(is_equal_approx(m.estado.ind("fiscal"), f0), "revertir no devuelve la caja que el decreto costó (%.2f -> %.2f)" % [f0, m.estado.ind("fiscal")])
	_check(absf(m.estado.ind("capital") - k0 + 0.5 * float(gano.get("capital", 99.0))) < 0.0001, "el capital ganado vuelve a la mitad (%.2f de %.2f)" % [m.estado.ind("capital") - k0, gano.get("capital", 0.0)])
	_check(absf(m.estado.ind("aprobacion") - a0 + 0.5 * float(gano.get("aprobacion", 99.0))) < 0.05, "la aprobación ganada vuelve a la mitad (%.2f de %.2f)" % [m.estado.ind("aprobacion") - a0, gano.get("aprobacion", 0.0)])
	var lista: Array = ev.get("efectos", [])
	_check(lista.any(func(e: Dictionary) -> bool: return String(e["ind"]) == "capital" and absf(float(e["delta"]) + 0.5 * float(gano.get("capital", 0.0))) < 0.01), "la hoja muestra lo que se pierde")
	_check(not lista.any(func(e: Dictionary) -> bool: return String(e["ind"]) == "fiscal"), "y no promete devolver la caja")
	var reg: Array = m.estado.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a["tipo"]) == "fallo_suprema")
	_check(reg.size() == 1 and String(reg[0]["detalle"]["carta"]) == D2 and String(reg[0]["detalle"]["tipo"]) == "decreto", "queda en el registro qué decreto se detuvo")
	_check(bool(m.mod.nom.decidir(String(ev.get("id", "")), 1).get("ok", false)), "se responde el fallo (acatar en silencio)")
	m.estado.registrar_accion("carta", {"id": "hac_ajuste_gasto", "region": ""})  # una carta que quedó en el registro sin regir (delegación anulada, representada)
	m.mod.nom.st()["prog"] = [{"sem": m.eventos.semana_abs(), "tipo": TIPO, "cargo": "ministro_suprema", "cand": "q_larrondo"}]
	var ev2 := _fallo(m)
	_check(String(ev2.get("descripcion", "")).contains("«%s»" % String(m._cartas_por_id[D1]["titulo"])),
		"un decreto detenido no se vuelve a detener ni se detiene uno que nunca rigió: el siguiente fallo cae sobre el anterior (%s)" % ev2.get("descripcion", ""))
	m.cerrar()
	var m0 := AyudaV2.gobierno(datos, 9210)
	m0.estado.mano.append(m0._cartas_por_id[D2])
	m0.estado.pa_actual = 99
	m0.jugar_carta(m0.estado.mano.size() - 1, "", "")
	_check(not m0.mod.nom.leer().has("rigen"), "sin un fallo en espera no se guarda nada (el estado de siempre)")
	m0.cerrar()


func _regional() -> void:
	## La reversión respeta la escala y el alcance con que se jugó: un subsidio regional en Aysén devuelve la mitad de lo que subió Aysén,
	## no la mitad de su +7 nominal a todo el país; y su efecto a futuro (los precios suben) ya no llega.
	var m := _motor(9500)
	var ays := m.regiones.catalogo.map(func(r: Dictionary) -> String: return String(r["id"])).find("aysen")
	var r0 := m.regiones.aprobaciones(m.estado)[ays]
	var a0 := m.estado.ind("aprobacion")
	_jugar(m, "cur_vivienda_subsidio_pie", "aysen")
	var subio := m.regiones.aprobaciones(m.estado)[ays] - r0
	_check(subio > 0.1, "el subsidio sube la aprobación de Aysén (%.2f)" % subio)
	var subio_nac := m.estado.ind("aprobacion") - a0
	var dif := m.estado.pendientes.filter(func(p: Dictionary) -> bool: return String(p.get("origen", "")) == "cur_vivienda_subsidio_pie").size()
	_check(dif == 1, "el subsidio deja su efecto a futuro programado")
	var r1 := m.regiones.aprobaciones(m.estado)[ays]
	var a1 := m.estado.ind("aprobacion")
	var ev := _fallo(m)
	var ap: Array = (ev.get("efectos", []) as Array).filter(func(e: Dictionary) -> bool: return String(e["ind"]) == "aprobacion")
	print("FALLO SUPREMA: subsidio en Aysén: subió %.2f (nacional %.3f); la hoja revierte %s" % [subio, subio_nac, str(ap)])
	_check(ap.size() == 1 and absf(float(ap[0]["delta"]) - (m.estado.ind("aprobacion") - a1)) < 0.01, "la hoja muestra lo que baja la aprobación nacional (%s)" % str(ap))
	_check(absf(m.regiones.aprobaciones(m.estado)[ays] - r1 + 0.5 * subio) < 0.05, "Aysén pierde la mitad de lo que ganó (%.2f de %.2f)" % [m.regiones.aprobaciones(m.estado)[ays] - r1, subio])
	_check(absf(m.estado.ind("aprobacion") - a1) <= absf(subio_nac) * 0.6 + 0.01, "a nivel nacional se pierde a lo más la mitad de lo ganado (%.3f de %.3f), no 3,5 puntos" % [m.estado.ind("aprobacion") - a1, subio_nac])
	_check(m.estado.pendientes.filter(func(p: Dictionary) -> bool: return String(p.get("origen", "")) == "cur_vivienda_subsidio_pie").is_empty(), "su efecto a futuro ya no llega")
	m.cerrar()


func _decretos() -> void:
	## Qué cuenta como decreto: ni la cadena nacional, ni giras, mesas, cumbres o campañas; sí los planes, subsidios y programas.
	var cfg: Dictionary = datos["leyes"]["instituciones"]["quina"]["eventos"][TIPO].get("detiene", {})
	var n := 0
	var sin_ley := 0
	for c in datos["cartas"]:
		if c["requisitos"].get("ley") == null and c.get("abre_propuesta_comite") == null and c.get("obra") == null and not (c["efectos"] as Array).is_empty():
			sin_ley += 1
		if FalloSuprema.es_decreto(c, cfg):
			n += 1
	_check(n < sin_ley and n >= 200, "decretos: %d de %d cartas sin ley" % [n, sin_ley])
	var por_id := {}
	for c in datos["cartas"]:
		por_id[String(c["id"])] = c
	for id in ["pol_cadena", "pol_gira", "pol_dialogo", "ext_alianza_pacifico", "cur_salud_vacunacion_escolar", "cur_economia_feria_emprendimiento", "real_obra_cur_ohiggins_condominio_el_sol"]:
		_check(not FalloSuprema.es_decreto(por_id[id], cfg), "%s no es un decreto" % id)
	for id in [D1, D2, "cur_vivienda_subsidio_pie", "sal_listas_espera", "real_obra_conc_camino_de_la_madera"]:
		_check(FalloSuprema.es_decreto(por_id[id], cfg), "%s es un decreto" % id)


func _obra() -> void:
	var m := _motor(9300)
	_jugar(m, D1)
	_jugar(m, OBRA, "metropolitana")
	var o: Dictionary = {}
	for x in m.estado.obras_en_curso:
		if String(x["carta_id"]) == OBRA:
			o = x
	_check(not o.is_empty(), "la obra queda en construcción")
	if o.is_empty():
		m.cerrar()
		return
	var dias := int(o["dias_totales"])
	var f0 := m.estado.ind("fiscal")
	var ev := _fallo(m)
	var cfg: Dictionary = m.mod.nom.cfg()["eventos"][TIPO].get("detiene", {"revierte_ind": [], "revierte": 0.0, "obra_dias": -1})  # en main no existe: falla, no se cae
	_check(String(ev.get("descripcion", "")).contains("«%s»" % String(o["nombre"])), "lo último fue la obra: el fallo la nombra (%s)" % ev.get("descripcion", ""))
	var semanas := ceili(float(cfg["obra_dias"]) / float(m.estado.dias_por_turno))
	_check(int(o.get("pausa", 0)) == semanas and int(o["dias_totales"]) == dias, "la obra se detiene %d semanas sin cambiar su largo (pausa %d, %d -> %d días)" % [semanas, int(o.get("pausa", 0)), dias, int(o["dias_totales"])])
	_check(is_equal_approx(m.estado.ind("fiscal"), f0), "detener la obra no toca el decreto anterior")
	_check(String(o.get("pausa_por", "")) == "suprema", "la obra queda marcada como detenida por la Corte Suprema (%s)" % o.get("pausa_por", ""))
	Idioma.aplicar("es")
	var txt := ObrasLista.detenida(m, o)
	_check(txt.begins_with("Detenida por la Corte Suprema: ") and not txt.contains("imprevisto"), "la vista dice que la detuvo la Corte Suprema (%s)" % txt)
	Idioma.aplicar("en")
	txt = ObrasLista.detenida(m, o)
	_check(txt.begins_with("Halted by the Supreme Court: "), "en inglés: “Halted by the Supreme Court” (%s)" % txt)
	Idioma.aplicar("es")
	var av := int(o["dias_avanzados"])
	var fase := int(o["fase"])
	for _k in range(3):
		m.estado.semanas_en_crisis = 0
		m.terminar_turno()
	_check(int(o["dias_avanzados"]) == av and int(o["fase"]) >= fase, "detenida no avanza ni retrocede de fase (%d -> %d días, fase %d -> %d)" % [av, int(o["dias_avanzados"]), fase, int(o["fase"])])
	_check((m.mod.nom.leer().get("detenidos", []) as Array).has("%d:%s" % [m.estado.ciclo, String(o["id"])]), "queda detenida en este gobierno (con su ciclo)")
	for _k in range(semanas):  # termina la pausa: la marca se borra con ella
		if int(o.get("pausa", 0)) <= 0 or not m.estado.obras_en_curso.has(o):
			break
		m.estado.semanas_en_crisis = 0
		m.terminar_turno()
	_check(int(o.get("pausa", 0)) <= 0 and not o.has("pausa_por"), "al terminar la pausa se borra la marca de la Corte Suprema (pausa %d, %s)" % [int(o.get("pausa", 0)), o.get("pausa_por", "-")])
	m.cerrar()


func _perfiles() -> void:
	## El perfil del ministro que nombraste pesa en la probabilidad de que llegue el fallo (NombramientosSenado.nombrar).
	var m := AyudaV2.gobierno(datos, 9400)
	var nom := m.mod.nom
	var tasa := {}
	for cand in ["q_larrondo", "q_oyanedel", "q_cienfuegos"]:  # independiente, neutro, cercano
		var x := nom.candidato(cand)
		var n := 0
		for k in range(400):
			nom.st()["prog"] = []
			NombramientosSenado.nombrar(m, nom, {"cargo": "ministro_suprema", "ini": 1000 + k, "clave": "ministro_suprema@%d" % (1000 + k), "motivo": "edad"}, x, {})
			n += (nom.st()["prog"] as Array).filter(func(p: Dictionary) -> bool: return String(p["tipo"]) == TIPO).size()
		tasa[nom.perfil_de(x)] = float(n) / 400.0
	_check(tasa.keys().size() == 3, "hay un candidato de cada perfil (%s)" % str(tasa))
	_check(float(tasa.get("independiente", 0)) > float(tasa.get("neutro", 0)) and float(tasa.get("neutro", 0)) > float(tasa.get("cercano", 0)) and float(tasa.get("cercano", 0)) > 0.0,
		"independiente > neutro > cercano > 0 (%s)" % str(tasa))
	m.cerrar()
