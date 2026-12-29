extends SceneTree
## Cartas y eventos propios de época con fechas y bandos (repaso conjunto 2, R1 · C-G1, C-G2, D-G1/E2, E1, E3; 29-dic-2026). Antes cada
## entrada entraba si su rango de años enteros tocaba el gobierno y los eventos se repartían por todo el mandato en el orden del archivo:
## realistas con cartas patriotas y al revés, la guerra del Pacífico hasta 1886, la Unidad Popular en 1974-1976 y en la Junta, cartas del
## régimen militar con Allende, 1989 en la Apertura y 112 de 882 eventos fuera de su propia ventana. (1) Bandos de la Independencia;
## (2) guerra del Pacífico; (3) 1973 con mes y día: Allende hasta el 1973-09-11 y la Junta desde ese día; (4) la Apertura sin la
## transición; (5) los 79 gobiernos: ningún evento propio fuera de su ventana, calculada aquí desde los datos, sin el código que la coloca;
## (6) el mazo de los gobiernos cortos sigue lleno. La ventana se calcula aquí a mano a propósito: así la prueba falla con el código viejo.
## Segunda vuelta (29-dic-2026, revisión de 48 partidas): (7) cartas con fecha en los relevos (1823, 1885-1886, 1891, 1958, 1964, 1975,
## 1981, 1985 y los 11 de marzo de 1994 a 2018) y (8) jugando cada semana de varios gobiernos enteros, ninguna carta propia está en la mano
## fuera de su propia fecha (antes una carta que tocaba el gobierno unos días quedaba todo el mandato: 22 % de las semanas en mano caían
## fuera) y la mano sigue llena, también en los mazos chicos (Prieto, la Primera Junta, Alessandri 1932); (9) las decisiones de las
## mecánicas que nombran un evento propio lo encuentran en el escenario (GDScript lo deja fuera si no cabe).

const REALISTAS := ["gob_osorio_1814", "gob_marco_del_pont_1815"]
const PATRIOTAS := ["gob_primera_junta_1810", "gob_carrera_1811", "gob_junta_1813", "gob_lastra_1814", "gob_carrera_1814", "gob_ohiggins_1817"]
const DE_PATRIOTAS := ["esc_c_ind_congreso", "esc_c_ind_periodico", "esc_c_ind_instituto", "esc_c_ind_biblioteca", "esc_c_ind_libertad_vientres",
	"esc_c_ind_reglamento", "esc_c_ind_aduana_talcahuano", "esc_c_ind_agente_buenos_aires", "esc_c_ind_escuadra", "esc_c_ind_legion_merito",
	"esc_c_ind_titulos_nobleza", "esc_c_ind_academia_militar", "esc_c_ind_libertad_imprenta", "esc_c_ind_escuelas_pueblos", "esc_c_ind_batallones",
	"esc_c_ind_ejercito", "esc_c_ind_aduana", "esc_g_ind_corsarios"]
const DE_REALISTAS := ["esc_c_ind_vindicacion", "esc_c_ind_audiencia_restablecida", "esc_c_ind_cerrar_instituto", "esc_g_ind_montoneras"]
const UP := ["esc_g_up_desabastecimiento", "esc_g_up_jap", "esc_g_up_mercado_negro", "esc_g_up_cordones", "esc_g_up_dialogo_dc", "esc_g_up_emision",
	"esc_g_up_tomas_fundos"]
const GUERRA := ["esc_g_gp_bloqueo", "esc_g_gp_enrolamiento", "esc_g_gp_salitreras", "esc_g_gp_ocupacion_lima", "esc_g_rep_guerra_finanzas"]
const SIN_ELLAS := {  # (7) gobierno -> cartas propias que no le tocan con la fecha exacta del relevo
	"gob_ohiggins_1817": ["esc_c_org_congreso_constituyente", "esc_c_org_intendentes", "esc_c_ind_asambleas", "esc_c_org_abolir_esclavitud"],
	"gob_santa_maria_1881": ["esc_c_rep_pedagogico", "esc_c_rep_plan_obras"],
	"gob_jorge_montt_1891": ["esc_c_rep_universidad", "esc_c_rep_facultades", "esc_c_rep_escuela_normal", "esc_c_rep_mineria", "esc_c_rep_amnistia"],
	"gob_ibanez_1952": ["esc_c_ale_chilenizacion"],
	"gob_alessandri_rodriguez_1958": ["esc_c_ale_minvu", "esc_c_ale_sindicatos_campesinos", "esc_c_ale_juntas_vecinos", "esc_c_ale_reforma_educacional",
		"esc_c_cri_credito_minero", "esc_c_pre_caja_habitacion"],
	"gob_reformas_1975": ["esc_c_rm_isapres", "esc_c_rm_codigo_aguas", "esc_c_rm_devolucion_empresas", "esc_c_rm_conara", "esc_g_rm_quiebra_financiera"],
	"gob_crisis_1981": ["esc_c_rm_capitalismo_popular", "esc_c_rm_acuerdo_nacional"],
	"gob_presidencia_1994": ["esc_c_tr_reparacion", "esc_c_tr_ley_indigena", "esc_c_tr_p900", "esc_c_tr_seguro_cesantia"],
	"gob_presidencia_2006": ["esc_c_s21_reconstruccion", "esc_c_s21_posnatal", "esc_c_s21_voto_voluntario"],
	"gob_presidencia_2010": ["esc_c_s21_fin_binominal", "esc_c_s21_reforma_tributaria", "esc_c_s21_inclusion_escolar"],
	"gob_presidencia_2014": ["esc_c_s21_aula_segura", "esc_c_s21_ciencia", "esc_c_s21_transformacion_digital"],
}
const SEMANAS := ["gob_ohiggins_1817", "gob_aylwin_1990", "gob_alessandri_rodriguez_1958", "gob_reformas_1975", "gob_presidencia_2006",
	"gob_prieto_1831", "gob_primera_junta_1810", "gob_alessandri_1932"]  # (8) jugados semana a semana, enteros
const CORTOS := ["gob_lastra_1814", "gob_carrera_1814", "gob_osorio_1814", "gob_marco_del_pont_1815", "gob_blanco_encalada_1826", "gob_junta_1973",
	"gob_alessandri_1924", "gob_republica_socialista_1932", "gob_plebiscito_1988"]

var fallos := 0
var _cache := {}


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _esc(datos: Dictionary, gob: String) -> Dictionary:
	if not _cache.has(gob):
		_cache[gob] = Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	return _cache[gob]


func _ids(esc: Dictionary) -> Array:
	var out: Array = []
	for c in esc.get("cartas", []):
		out.append(String(c["id"]))
	for ev in esc.get("eventos", []):
		out.append(String(ev["id"]))
	return out


func _ninguno(datos: Dictionary, gob: String, prohibidos: Array, que: String) -> void:
	var hay := _ids(_esc(datos, gob)).filter(func(id: String) -> bool: return prohibidos.has(id))
	_check(hay.is_empty(), "%s no recibe %s: %s" % [gob, que, str(hay)])


func _dia_de(datos: Dictionary, gob: String, id: String) -> int:
	for ev in _esc(datos, gob).get("eventos", []):
		if String(ev["id"]) == id:
			return int(ev["dia_objetivo"])
	return 0


func _dias(f: String) -> int:
	return EpocaEventos._dias(f, (Epoca.indice()["escenario"] as Dictionary).get("eventos", {}))


func _g(gob: String) -> Dictionary:
	return Epoca.gobierno(Epoca.epoca_de(gob), gob)


func _bandos(datos: Dictionary) -> void:
	## (1) Realistas sin lo patriota y patriotas sin lo realista; la Reconquista sí tiene lo suyo.
	for gob in REALISTAS:
		_ninguno(datos, gob, DE_PATRIOTAS, "cartas ni eventos patriotas")
	for gob in PATRIOTAS:
		_ninguno(datos, gob, DE_REALISTAS, "cartas ni eventos realistas")
	_check(_ids(_esc(datos, "gob_osorio_1814")).has("esc_c_ind_vindicacion") and _ids(_esc(datos, "gob_marco_del_pont_1815")).has("esc_c_ind_cerrar_instituto"),
		"la Reconquista conserva sus cartas")
	_check(_ids(_esc(datos, "gob_ohiggins_1817")).has("esc_c_ind_escuadra") and _ids(_esc(datos, "gob_ohiggins_1817")).has("esc_c_ind_instituto"),
		"O'Higgins conserva las suyas")
	_ninguno(datos, "gob_garcia_carrasco_1808", ["esc_c_ind_congreso", "esc_c_ind_comercio_libre"], "cartas de la Junta de 1810")
	_ninguno(datos, "gob_primera_junta_1810", ["esc_c_col_socorro_virrey", "esc_c_col_real_audiencia", "esc_g_col_pleito"], "cartas ni eventos de la Corona")
	_ninguno(datos, "gob_prieto_1831", ["esc_c_ind_congreso", "esc_g_ind_reclutamiento"], "cartas ni eventos de la Independencia")


func _guerra(datos: Dictionary) -> void:
	## (2) Santa María sin bloqueo ni enrolamiento, y lo que le queda de la guerra antes del Tratado de Ancón (1883-10-20). La ocupación de
	## Lima (17-ene-1881 a Ancón) sigue con él: su medidor «Frente de guerra» la nombra («Lima está ocupada…»).
	_ninguno(datos, "gob_santa_maria_1881", ["esc_g_gp_bloqueo", "esc_g_gp_enrolamiento"], "el bloqueo ni el enrolamiento")
	var g := _g("gob_santa_maria_1881")
	var ancon := _dias("1883-10-20") - _dias(String(g["desde"])) + 1
	for id in GUERRA:
		var d := _dia_de(datos, "gob_santa_maria_1881", id)
		_check(d <= ancon, "Santa María: %s antes de Ancón (día %d de %d)" % [id, d, ancon])
	var p := _g("gob_pinto_1876")
	var lima := _dia_de(datos, "gob_pinto_1876", "esc_g_gp_ocupacion_lima")
	_check(lima == 0 or lima >= _dias("1881-01-17") - _dias(String(p["desde"])) + 1, "Pinto: la ocupación de Lima después de su toma (día %d)" % lima)


func _golpe_1973(datos: Dictionary) -> void:
	## (3) Allende sin el régimen y con la Unidad Popular antes del 11-sep-1973; la Junta sin la Unidad Popular.
	_ninguno(datos, "gob_junta_1973", UP, "los eventos de la Unidad Popular")
	var rm := _ids(_esc(datos, "gob_allende_1970")).filter(func(id: String) -> bool: return id.begins_with("esc_c_rm_") or id.begins_with("esc_g_rm_"))
	_check(rm.is_empty(), "Allende no recibe cartas ni eventos del régimen militar: %s" % str(rm))
	var golpe := _dias("1973-09-11") - _dias(String(_g("gob_allende_1970")["desde"])) + 1
	var vistos := 0
	for id in UP:
		var d := _dia_de(datos, "gob_allende_1970", id)
		vistos += 1 if d > 0 else 0
		_check(d < golpe, "Allende: %s antes del 11-sep-1973 (día %d, golpe el %d)" % [id, d, golpe])
	_check(vistos == UP.size(), "Allende recibe los 7 eventos de la Unidad Popular (%d)" % vistos)
	_ninguno(datos, "gob_frei_1964", ["esc_c_up_area_social", "esc_c_up_cut", "esc_c_up_nacionalizacion"], "cartas de la Unidad Popular")
	_check(_ids(_esc(datos, "gob_junta_1973")).has("esc_c_rm_libertad_precios"), "la Junta conserva las cartas del régimen")


func _apertura(datos: Dictionary) -> void:
	## (4) La Apertura (1985-1990) sin los eventos ni las cartas de la transición, que siguen en 1990.
	_ninguno(datos, "gob_apertura_1985", ["esc_g_tr_huelga_hambre", "esc_g_tr_retorno", "esc_c_tr_fosis", "esc_c_tr_indultos", "esc_c_tr_p900", "esc_c_tr_reforma_laboral"],
		"la transición")
	var ids := _ids(_esc(datos, "gob_aylwin_1990"))
	_check(ids.has("esc_g_tr_retorno") and ids.has("esc_c_tr_fosis"), "1990 conserva la transición")


func _limite(v: Variant, fin: bool) -> int:
	if v is String:
		return _dias(String(v))
	return _dias("%d-%s" % [int(v), "12-31" if fin else "01-01"])


func _ventanas(datos: Dictionary) -> void:
	## (5) Cada evento propio de los 79 gobiernos cae en el cruce de su rango con el período real del gobierno, [desde, hasta).
	var por_id := {}
	for x in (Epoca.indice()["escenario"]["propias"] as Dictionary)["eventos"]:
		por_id[EpocaPropias.PREFIJO_EVENTO + String(x["evento"]["id"])] = x
	var total := 0
	var fuera: Array = []
	for ep in Epoca.indice()["epocas"]:
		for g0 in ep["gobiernos"]:
			var gob := String(g0["id"])
			var esc := _esc(datos, gob)
			var g := _g(gob)
			var d0 := _dias(String(g["desde"]))
			var fin := _dias(String(g["hasta"]))
			var dur := EscenarioCalendario.dias_mandato(esc, datos["leyes"])
			var dur_gob := maxi(fin - d0, 1)
			for ev in esc.get("eventos", []):
				var x: Dictionary = por_id.get(String(ev["id"]), {})
				if x.is_empty():
					continue
				total += 1
				var a := maxi(_limite(x["desde"], false), d0)
				var b := mini(_limite(x["hasta"], true), maxi(fin - 1, d0))
				var lo := a - d0
				var hi := b - d0
				if dur_gob >= dur:
					lo = lo * (dur - 1) / dur_gob
					hi = hi * (dur - 1) / dur_gob
				var dia := int(ev["dia_objetivo"])
				if a > b or dia < lo + 1 or dia > hi + 1:
					fuera.append("%s en %s (día %d, ventana %d-%d)" % [ev["id"], gob, dia, lo + 1, hi + 1])
	_check(total >= 300, "eventos propios colocados en los 79 gobiernos (%d)" % total)
	_check(fuera.is_empty(), "%d de %d eventos propios fuera de su ventana: %s" % [fuera.size(), total, str(fuera.slice(0, 6))])
	print("eventos propios colocados: %d; fuera de su ventana: %d" % [total, fuera.size()])


func _mazo(datos: Dictionary) -> void:
	## (6) Los gobiernos cortos, que pierden cartas del bando contrario, siguen con la mano llena: el piso del mazo (EscenarioCartas.reservar).
	var tamano := int(datos["leyes"]["mano"]["tamano"])
	for gob in CORTOS:
		var m := Partida.crear(datos, 7, _partido(datos, _esc(datos, gob)))
		var e := m.estado
		m.elegir_gabinete(e.gabinete.duplicate())
		var cortas := 0
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for _s in range(12):
			if not (e.etapa in MotorTurno.ETAPAS_JUEGO):
				break
			cortas += 1 if e.mano.size() < tamano else 0
			Bots.jugar_turno(m, "experto", rng)
			m.terminar_turno()
		_check(cortas == 0 and m.catalogo_cartas.size() >= tamano * 2, "%s: mano llena (%d semanas cortas, %d cartas)" % [gob, cortas, m.catalogo_cartas.size()])


func _relevos(datos: Dictionary) -> void:
	## (7) Con la fecha exacta del relevo, la carta o el evento ya no toca al gobierno anterior o siguiente.
	for gob in SIN_ELLAS:
		_ninguno(datos, gob, SIN_ELLAS[gob], "lo de otro gobierno del mismo año")
	_check(_ids(_esc(datos, "gob_frei_1964")).has("esc_c_ale_minvu") and _ids(_esc(datos, "gob_freire_1823")).has("esc_c_org_abolir_esclavitud")
		and _ids(_esc(datos, "gob_presidencia_2010")).has("esc_c_s21_reconstruccion") and _ids(_esc(datos, "gob_crisis_1981")).has("esc_g_rm_quiebra_financiera"),
		"las cartas y eventos siguen con su gobierno")


func _rango(datos: Dictionary, gob: String, x: Dictionary) -> Array:
	## [primer, último] día del mandato (1 = inicio) en que vale la carta propia `x`, calculado aquí a mano: el cruce de su rango con el
	## período real del gobierno, comprimido como los eventos; si su rango sigue después del fin real, hasta el final del mandato del juego.
	var g := _g(gob)
	var d0 := _dias(String(g["desde"]))
	var fin := _dias(String(g["hasta"]))
	var dur := EscenarioCalendario.dias_mandato(_esc(datos, gob), datos["leyes"])
	var dur_gob := maxi(fin - d0, 1)
	var lo := maxi(_limite(x["desde"], false), d0) - d0
	var hi := mini(_limite(x["hasta"], true), fin - 1) - d0
	if dur_gob >= dur:
		lo = lo * (dur - 1) / dur_gob
		hi = hi * (dur - 1) / dur_gob
	return [lo + 1, dur if _limite(x["hasta"], true) >= fin - 1 else hi + 1]


func _mano_fuera(m: MotorTurno, rangos: Dictionary, dpt: int, fuera: Array, gob: String) -> int:
	## Cartas propias en la mano esta semana; anota en `fuera` las que no tocan ningún día de la semana.
	var e := m.estado
	if e.etapa != "gobierno":
		return 0
	var d0 := (e.turno_actual - 1) * dpt + 1
	var d1 := e.turno_actual * dpt
	var n := 0
	for c in e.mano:
		var r: Variant = rangos.get(String(c["id"]))
		if r == null:
			continue
		n += 1
		if d1 < int(r[0]) or d0 > int(r[1]):
			fuera.append("%s: %s en la semana %d (días %d-%d, su fecha %s)" % [gob, c["id"], e.turno_actual, d0, d1, str(r)])
	return n


func _semanas(datos: Dictionary) -> void:
	## (8) Gobiernos enteros, semana a semana: ninguna carta propia en la mano fuera de su fecha y la mano llena.
	var por_id := {}
	for x in (Epoca.indice()["escenario"]["propias"] as Dictionary)["cartas"]:
		por_id[String(x["carta"]["id"])] = x
	var tamano := int(datos["leyes"]["mano"]["tamano"])
	for gob in SEMANAS:
		var esc := _esc(datos, gob)
		var rangos := {}
		for c in esc.get("cartas", []):
			rangos[String(c["id"])] = _rango(datos, gob, por_id[String(c["id"])])
		var m := Partida.crear(datos, 11, _partido(datos, esc))
		var e := m.estado
		m.elegir_gabinete(e.gabinete.duplicate())
		var dpt := int(m.catalogo_leyes["hemiciclo"]["dias_por_turno"])
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var fuera: Array = []
		var en_mano := 0
		var cortas := 0
		var semanas := 0
		for _s in range(m.turnos_mandato() + int(datos["leyes"]["hemiciclo"]["semanas_campana"]) + 1):
			if not (e.etapa in MotorTurno.ETAPAS_JUEGO):
				break
			semanas += 1 if e.etapa == "gobierno" else 0
			en_mano += _mano_fuera(m, rangos, dpt, fuera, gob)
			cortas += 1 if e.mano.size() < tamano else 0
			Bots.jugar_turno(m, "experto", rng)
			_mano_fuera(m, rangos, dpt, fuera, gob)  # también lo que entró a la mano durante la semana
			m.terminar_turno()
		_check(fuera.is_empty(), "%s: %d semanas con una carta propia fuera de su fecha en la mano: %s" % [gob, fuera.size(), str(fuera.slice(0, 3))])
		_check(cortas == 0 and en_mano > 0, "%s: mano llena (%d semanas cortas) y con cartas propias (%d)" % [gob, cortas, en_mano])
		print("%s: %d semanas de gobierno, %d cartas propias en la mano, %d fuera de su fecha, %d semanas cortas" % [gob, semanas, en_mano, fuera.size(), cortas])


func _mecanicas(datos: Dictionary) -> void:
	## (9) Cada decisión de una mecánica que nombra un evento propio («esc_g_…») lo encuentra colocado en el escenario de sus gobiernos (se
	## colocan primero, como los de fecha); solo puede faltar si no queda ninguna semana libre en el período real (Fernández Albano, 3
	## semanas). Las que nombran hechos de otro gobierno de la misma mecánica (la Reconquista) quedan fuera a propósito.
	var dpt := int(datos["leyes"]["hemiciclo"]["dias_por_turno"])
	for x in (Epoca.indice()["escenario"]["propias"] as Dictionary).get("mecanicas", []):
		for gob in x["gobiernos"]:
			var esc := _esc(datos, String(gob))
			var g := _g(String(gob))
			var semanas := (_dias(String(g["hasta"])) - _dias(String(g["desde"])) + dpt - 1) / dpt
			var ids := {}
			var ocupadas := {}
			for ev in esc.get("eventos", []):
				ids[String(ev["id"])] = true
				var dia := int(ev.get("dia_objetivo", 0))
				if dia > 0 and (dia - 1) / dpt < semanas:
					ocupadas[(dia - 1) / dpt] = true
			var faltan: Array = []
			for dx in (x["medidor"] as Dictionary).get("decisiones", []):
				var id := String(dx["evento"])
				if id.begins_with(EpocaPropias.PREFIJO_EVENTO) and not ids.has(id):
					faltan.append(id)
			_check(faltan.is_empty() or ocupadas.size() >= semanas, "%s: decisiones de su mecánica sin colocar con semanas libres: %s (%d de %d semanas ocupadas)"
				% [gob, str(faltan), ocupadas.size(), semanas])


func _partido(datos: Dictionary, esc: Dictionary) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["previa"] = true
	partido["semana_partido"] = true
	partido["escenario"] = esc
	return partido


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_bandos(datos)
	_guerra(datos)
	_golpe_1973(datos)
	_apertura(datos)
	_ventanas(datos)
	_relevos(datos)
	_mecanicas(datos)
	_mazo(datos)
	_semanas(datos)
	if fallos > 0:
		print("test_epoca_propias_fechas: %d fallos" % fallos)
		quit(1)
		return
	print("test_epoca_propias_fechas OK")
	quit(0)
