extends SceneTree
## Escala de Chile (dueño, 15-dic-2026: «¿consideraste cuántos alcaldes, instituciones del Estado, gobernadores tiene Chile?» y «me refiero
## que faltarán personajes»). Revisa: las cifras del Estado que modela la partida coinciden con las verificadas (BCN, Servel, Ley 20.990,
## Ley 20.840: 16 regiones, 56 provincias, 346 comunas, 345 municipios, 16 gobernadores, 16 delegados regionales y 40 provinciales, 155
## diputados en 28 distritos, 50 senadores en 16 circunscripciones) y por región; cada región tiene gobernador, delegado presidencial y
## tres alcaldes (la capital primero); cada uno de los 12 jefes de institución existe con cara, ficha, líneas y agenda; los delegados se
## nombran (capital, espera, memoria del que sale y del que llega) y su gestión mueve la región; las reglas de AutoridadesEstado empujan
## las agendas; los eventos de jefes y delegados salen dentro del cupo compartido (nunca junto a otra decisión, con su ventana); el
## replay da la misma huella; y la ficha de la región y la vista «Instituciones» los muestran con su cara.

const CIFRAS := {"regiones": 16, "provincias": 56, "comunas": 346, "municipios": 345, "gobernadores": 16, "delegados": 16,
	"delegados_provinciales": 40, "diputados": 155, "distritos": 28, "senadores": 50, "circunscripciones": 16, "jefes": 12}
## BCN, «División político-administrativa» (consulta 15-dic-2026): [capital, provincias, comunas] por región.
const BCN := {"arica": ["Arica", 2, 4], "tarapaca": ["Iquique", 2, 7], "antofagasta": ["Antofagasta", 3, 9], "atacama": ["Copiapó", 3, 9],
	"coquimbo": ["La Serena", 3, 15], "valparaiso": ["Valparaíso", 8, 38], "metropolitana": ["Santiago", 6, 52], "ohiggins": ["Rancagua", 3, 33],
	"maule": ["Talca", 4, 30], "nuble": ["Chillán", 3, 21], "biobio": ["Concepción", 3, 33], "araucania": ["Temuco", 2, 32],
	"losrios": ["Valdivia", 2, 12], "loslagos": ["Puerto Montt", 4, 30], "aysen": ["Coyhaique", 4, 10], "magallanes": ["Punta Arenas", 4, 11]}
const INSTITUCIONES := ["contraloria", "bancocentral", "ministeriopublico", "cortesuprema", "tribunalconstitucional", "servel",
	"consejotransparencia", "defensoriapenal", "indh", "carabineros", "pdi", "fuerzasarmadas"]
const DE_EMPUJE := ["delegados", "instituciones"]

var _fallos := 0
var datos: Dictionary
var partido: Dictionary


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO ESCALA: ", msg)


func _init() -> void:
	datos = Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	partido = GeneradorPartido.construir_partido("Escala", "ESC", "metropolitana", resp, datos["ideologia"])
	_cifras()
	_regiones()
	_jefes()
	var m := _gobierno(100)
	_check(m != null, "la partida de prueba llega al gobierno")
	if m != null:
		_delegados(m)
		_reglas(m)
		_interfaz(m)
		m.cerrar()
	_mandatos_y_replay()
	print("test_escala_chile: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _gobierno(semilla: int) -> MotorTurno:
	var m := Partida.crear(datos, semilla, partido)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	while m.estado.etapa in ["previa", "campana"] and not m.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		m.cerrar()
		return null
	return m


func _semana(m: MotorTurno) -> void:
	m.estado.semanas_en_crisis = 0
	m.terminar_turno()


func _cifras() -> void:
	var m := Partida.armar(datos, 3)
	var c := m.mod.autoridades.cifras()
	for k in CIFRAS:
		_check(int(c.get(k, -1)) == int(CIFRAS[k]), "%s: el juego modela %s y la cifra verificada es %d" % [k, str(c.get(k)), CIFRAS[k]])
	var comunas := 0
	for d in datos["leyes"]["distritos_electorales"]["distritos"]:
		comunas += (d["comunas"] as Array).size()
	_check(comunas == 346, "los 28 distritos reúnen las 346 comunas (%d)" % comunas)
	var dip := 0
	for r in datos["leyes"]["congreso_electo"]["diputados_por_region"]:
		dip += int(datos["leyes"]["congreso_electo"]["diputados_por_region"][r])
	_check(dip == 155, "diputados por región suman 155 (%d)" % dip)
	var ids_f := {}
	for f in datos["fuentes"]:
		ids_f[String(f["id"])] = f
	for fid in ["bcn_division_politica_2026", "uchile_glosario_municipios_2024", "ley_20990_delegados", "ley_21073_texto_interior", "interior_delegaciones_provinciales"]:
		_check(ids_f.has(fid) and String(ids_f[fid].get("fecha_consulta", "")) == "2026-12-15", "fuente %s con fecha de consulta 15-dic-2026" % fid)
	m.cerrar()


func _regiones() -> void:
	var m := Partida.armar(datos, 3)
	var voz := m.mod.voz
	_check(voz.na == 3, "tres alcaldes por región (%d)" % voz.na)
	var delegados_vistos := {}
	for r in m.regiones.catalogo:
		var rid := String(r["id"])
		var i: int = voz.idx[rid]
		var rg: Dictionary = voz.datos["regiones"][rid]
		_check(String(rg.get("capital", "")) == String(BCN[rid][0]) and int(rg.get("provincias", 0)) == int(BCN[rid][1]) and int(rg.get("comunas", 0)) == int(BCN[rid][2]),
			"%s: capital, provincias y comunas como la BCN" % rid)
		_check((voz.gob[i] as Array).size() == 2 and String(voz.gobernador(i).get("nombre", "")) != "", "%s: gobernador regional en ejercicio y su relevo" % rid)
		_check(not FichasPersonajes.base(m, String(voz.gobernador(i)["id"])).is_empty(), "%s: el gobernador tiene ficha" % rid)
		_check((voz.alc[i] as Array).size() == 3 and String(voz.alc[i][0]["comuna"]) == String(BCN[rid][0]), "%s: tres alcaldes, el de la capital primero" % rid)
		for a in voz.alc[i]:
			_check(not FichasPersonajes.base(m, String(a["id"])).is_empty(), "%s: el alcalde %s tiene ficha" % [rid, a["id"]])
		var d := m.mod.delegados.delegado(rid)
		_check(d != "" and not delegados_vistos.has(d), "%s: un delegado presidencial propio (%s)" % [rid, d])
		delegados_vistos[d] = true
		var pd := m.mod.agendas.personaje(d)
		_check(String(pd.get("grupo", "")) == "delegados" and String(pd.get("region", "")) == rid, "%s: el delegado es del elenco y de su región" % rid)
		_check(RostroRasgos.catalogo().has(d), "%s: el delegado tiene cara en el catálogo" % rid)
	_check(m.mod.delegados.todos.size() > m.mod.delegados.iniciales.size(), "hay delegados de reemplazo para nombrar")
	m.cerrar()


func _jefes() -> void:
	var m := Partida.armar(datos, 3)
	var au := m.mod.autoridades
	var reglas_de := {}
	for r in datos["leyes"]["autoridades_estado"]["reglas"]:
		reglas_de[String(r["pid"])] = true
	for inst in INSTITUCIONES:
		var j := au.jefe_de(inst)
		_check(not j.is_empty(), "%s: tiene jefe" % inst)
		if j.is_empty():
			continue
		var id := String(j["id"])
		_check(not m.mod.instituciones.institucion(inst).is_empty(), "%s: la institución existe en data/instituciones.json" % inst)
		_check(RostroRasgos.catalogo().has(id) and not RostroRasgos.de(id).is_empty(), "%s: cara en el catálogo de rostros" % id)
		var cara := PersonajePixel.new()
		cara.id = id
		cara.nombre = String(j["nombre"])
		_check(cara.clave() == id and not cara.rasgos().is_empty() and not cara.cuadricula().is_empty(), "%s: PersonajePixel arma su cara por id" % id)
		cara.free()
		for sit in ["saludo", "apoyo", "critica", "amenaza"]:
			_check((j["lineas"].get(sit, []) as Array).size() >= 4 and m.mod.agendas.linea(id, sit, "x") != "", "%s: líneas de %s" % [id, sit])
		var f := FichasPersonajes.base(m, id)
		_check(String(f.get("grupo", "")) == "instituciones" and f.has("lealtad") and f.has("rasgo"), "%s: ficha con lealtad, ambición, competencia y rasgo" % id)
		_check(reglas_de.has(id), "%s: alguna regla de autoridades_estado reacciona a tus acciones" % id)
		var ag := m.mod.agendas.agendas().filter(func(a: Dictionary) -> bool: return String(a["pid"]) == id)
		_check(ag.size() == 1 and not m.mod.agendas.evento_de(String(ag[0]["evento"])).is_empty(), "%s: su agenda tiene evento" % id)
	_check(au.vista().size() == 12, "la vista trae a los 12 jefes")
	m.cerrar()


func _delegados(m: MotorTurno) -> void:
	var dl := m.mod.delegados
	var rid := "maule"
	var antes := dl.delegado(rid)
	var cands := dl.candidatos(rid)
	_check(not cands.is_empty() and not cands.has(antes), "hay candidatos y no incluyen al delegado actual")
	m.estado.indicadores["capital"] = 50.0
	var cap := m.estado.ind("capital")
	var nuevo := String(cands[0])
	var rel_nuevo := float(m.mod.profundidad.estado_de(nuevo).get("relacion", 0.0))
	var r := dl.nombrar(rid, nuevo)
	_check(bool(r["ok"]) and dl.delegado(rid) == nuevo and String(r["sale"]) == antes, "nombrar cambia al delegado de la región")
	_check(m.estado.ind("capital") < cap, "nombrar cuesta capital")
	_check(dl.espera(rid) > 0 and String(dl.verificar(rid, antes)["razon"]) == "delegado_espera", "después hay que esperar para volver a cambiarlo")
	_check(float(m.mod.profundidad.estado_de(nuevo)["relacion"]) > rel_nuevo, "quien llega lo agradece (memoria y relación)")
	_check(not (m.mod.profundidad.estado_de(antes)["memoria"] as Array).is_empty(), "quien sale lo recuerda")
	_check(not dl.candidatos("biobio").has(nuevo), "un delegado en ejercicio no se ofrece en otra región")
	_check(String(dl.verificar("region_x", nuevo)["razon"]) == "delegado_invalido", "región desconocida")
	# Calidad: un delegado muy competente y leal suma aprobación en su región en el pase.
	var s: Dictionary = m.mod.profundidad.estado_de(nuevo, true)
	s["competencia"] = 95.0
	s["lealtad"] = 95.0
	_check(dl.calidad(nuevo) > 0.5, "calidad alta con competencia y lealtad altas (%.2f)" % dl.calidad(nuevo))
	var sv := {"coop": {}, "g": []}
	for i in range(m.mod.voz.ids.size()):
		sv["g"].append(50.0)
	var i_maule: int = m.mod.voz.idx[rid]
	var ap0: float = m.regiones.aprobaciones(m.estado)[i_maule]
	dl.pase(sv)
	_check(float(sv["coop"].get(rid, 0.0)) > 0.0, "su gestión acelera las obras de la región")
	_check(m.regiones.aprobaciones(m.estado)[i_maule] > ap0, "y sube la aprobación de la región")


func _reglas(m: MotorTurno) -> void:
	var au := m.mod.autoridades
	var cfg: Dictionary = m.catalogo_leyes["autoridades_estado"]
	while m.estado.turno_actual < int(cfg["semana_minima"]) or m.estado.turno_actual % int(cfg["cada_semanas"]) != 0:
		_semana(m)
	var pm: Dictionary = m.estado.extra["agendas"]["p"]
	var ev_emco := _evento_de(m, "emco_brito")
	var ev_bc := _evento_de(m, "bc_wenzel")
	var antes_emco := int(pm.get(ev_emco, 0))
	var antes_bc := int(pm.get(ev_bc, 0))
	m.estado.indicadores["fiscal"] = 10.0
	m.economia.ajustar({"inflacion": 6.0})
	m.estado.extra["aes"]["ult"] = {}
	au.amanecer()
	_check(int(pm.get(ev_emco, 0)) > antes_emco, "la caja muy baja empuja la advertencia del Estado Mayor Conjunto")
	_check(int(pm.get(ev_bc, 0)) > antes_bc, "la inflación alta empuja el alza de tasa del Banco Central (%.1f)" % m.economia.valor("inflacion"))
	var tras := int(pm.get(ev_emco, 0))
	au.amanecer()
	_check(int(pm.get(ev_emco, 0)) == tras, "el enfriamiento evita empujar dos veces la misma regla")
	_check(not m.mod.agendas.empujar("emco_brito", "alza_tasa", 10), "no se empuja una agenda que el personaje no tiene")


func _evento_de(m: MotorTurno, pid: String) -> String:
	for a in m.mod.agendas.agendas():
		if String(a["pid"]) == pid:
			return String(a["evento"])
	return ""


func _interfaz(m: MotorTurno) -> void:
	var ui := VozRegionUI.crear(m, "araucania")
	var est: Array = ui.find_children("Estructura", "Label", true, false)
	_check(est.size() == 1 and String((est[0] as Label).text).begins_with("Capital: Temuco · 2 provincias · 32 comunas · 32 municipios"), "la ficha de la región dice su estructura real")
	_check(ui.find_children("Delegado_*", "", true, false).size() == 1 and ui.find_children("CambiarDelegado", "", true, false).size() == 1, "la ficha muestra al delegado y el botón para cambiarlo")
	_check(ui.find_children("*", "PersonajePixel", true, false).size() == 5, "delegado, gobernador y tres alcaldes con cara")
	ui.free()
	var j := JefesEstadoUI.crear(m)
	_check(j.find_children("Jefe_*", "", true, false).size() == 12 and j.find_children("*", "PersonajePixel", true, false).size() == 12, "la vista «Instituciones» trae a los 12 jefes con cara")
	var textos := PackedStringArray()
	for l in j.find_children("*", "Label", true, false):
		textos.append(String((l as Label).text))
	var todo := " ".join(textos)
	_check(todo.contains("16 regiones · 56 provincias · 346 comunas · 345 municipios") and todo.contains("155 diputados en 28 distritos y 50 senadores en 16 circunscripciones"), "la vista muestra las cifras del Estado")
	j.free()


func _mandatos_y_replay() -> void:
	## Mandatos de bot: los eventos de jefes y delegados salen en el cupo (uno por semana como mucho, nunca junto a otra decisión, con su
	## ventana) y, a mitad de mandato, con un delegado nombrado, el replay da la misma huella.
	var cfg: Dictionary = datos["leyes"]["agendas_elenco"]
	var h := Datos.huella(datos)
	var total := 0
	var vistos := {}
	var probo := false
	for semilla in [100, 101, 102, 103]:
		var m := _gobierno(semilla)
		if m == null:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = semilla
		var ventana: Array[int] = []
		while m.estado.etapa == "gobierno" and m.estado.ciclo == 1:
			var ahora := m.eventos.semana_abs()
			var nuestros := 0
			var otras := 0
			for ev in m.ultimos_eventos:
				var pj: Dictionary = ev.get("personaje", {}) if ev.get("personaje") is Dictionary else {}
				if String(ev["id"]).begins_with("ag_") and DE_EMPUJE.has(String(pj.get("grupo", ""))):
					nuestros += 1
					total += 1
					vistos[String(pj["id"])] = true
					_check(String(ev.get("linea", "")) != "", "%s: el evento trae una línea del personaje" % ev["id"])
					for s in ventana:
						_check(ahora - s >= int(cfg["separacion_min"]), "semilla %d: dos eventos de jefes o delegados a %d semanas" % [semilla, ahora - s])
					ventana.append(ahora)
					var d := m.eventos.decidir(String(ev["id"]), 0)
					_check(bool(d["ok"]), "decidir %s" % ev["id"])
				elif ev.get("opciones", null) != null or ev.get("votacion", null) != null:
					otras += 1
			_check(nuestros <= 1, "semilla %d: %d eventos de jefes o delegados en una semana" % [semilla, nuestros])
			_check(nuestros == 0 or otras == 0, "semilla %d semana %d: evento de jefe o delegado junto a otra decisión" % [semilla, ahora])
			if m.estado.turno_actual == 40:
				var rid := String(m.regiones.catalogo[semilla % 16]["id"])
				var cands := m.mod.delegados.candidatos(rid)
				if not cands.is_empty():
					m.mod.delegados.nombrar(rid, String(cands[0]))
			if m.estado.turno_actual == 110 and not probo:
				probo = true
				var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(h)))
				var rep := Partida.reproducir(datos, g)
				_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con delegados y jefes a mitad de mandato es idéntico")
				if rep != null:
					_check(rep.mod.delegados.delegado(String(rep.regiones.catalogo[semilla % 16]["id"])) == m.mod.delegados.delegado(String(m.regiones.catalogo[semilla % 16]["id"])), "el replay repite el nombramiento")
					rep.cerrar()
			Bots.jugar_turno(m, "humano", rng)
			m.terminar_turno()
		m.cerrar()
	_check(probo, "se probó el replay")
	_check(total >= 2 and total <= 40, "eventos de jefes y delegados en 4 mandatos: %d (esperado de 2 a 40)" % total)
	print("  jefes y delegados en 4 mandatos: %d eventos de %d personajes" % [total, vistos.size()])
