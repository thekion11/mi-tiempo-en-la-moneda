class_name MotorEmpresas
extends RefCounted
## Empresas del Estado (V3-04, sistemas v3 D): las 36 empresas reales de data/empresas_estado.json y su resultado. El resultado anual
## base de cada una ya está dentro de la caja fiscal de partida, así que aquí solo se suma su desvío: las ligadas a un precio
## (Codelco y ENAMI al cobre, ENAP al petróleo con margen invertido) ganan o pierden según el precio frente a su media y su elasticidad.
## Cada `cada_semanas` semanas de gobierno el desvío acumulado entra a `fiscal`: el desvío por precio acotado a ± tope_precio_periodo y el
## aporte de gestión con rendimientos decrecientes sin tope duro (curva log, Estado empresario v2, §DU). La economía ya no mueve la caja
## con el cobre, para no contarlo dos veces. Cifras en data/leyes.json › empresas_estado.
## Acciones por empresa de control total (V3-06..V3-08): retiro de utilidades, potenciar (aporte de capital), modernizar (obra con
## plazo), expandir, tarifa del servicio, dotación (recortar puede traer huelga) y gerente (técnico u operador político, que puede
## dar escándalo). Estado solo tras la primera acción: estado.extra["empresas"] = {id: {cap, retiro, tarifa, dot, gerente, exp,
## mod_lista, mod_cap, ult}}; cada decisión es una entrada «ext» (módulo «empresas», accion, a = id, b = parámetro). Azar propio sembrado.
## Crear (a = sector, b = modelo), privatizar, cerrar y cambiar el modelo (V3-09, P07-09) y el retiro anual (V3-10) viven en
## EmpresasPropiedad (`prop`), con las mismas entradas «ext». Huelgas y escándalos con decisión y empleo regional: EmpresasEpisodios (`epi`, r12).

var catalogo: Dictionary = {}  # data/empresas_estado.json (lo asigna Partida.armar)
var _ref: WeakRef
var _azar := RandomNumberGenerator.new()
var prop: EmpresasPropiedad  # crear, privatizar, cerrar, modelo y retiro anual (V3-09, V3-10, P07-09)
var epi: EmpresasEpisodios  # huelgas y escándalos con decisión, empleo regional (r12, §R12-EMP)
var rebaja: RebajaEmpresas  # bajar impuestos con lo que ganan (registro, entrada 31)
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)
	prop = EmpresasPropiedad.new(p_motor)
	epi = EmpresasEpisodios.new(p_motor)
	rebaja = RebajaEmpresas.new(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("empresas_estado", {})
	return _cfg_c


func empresas() -> Array:
	## Empresas vigentes: las reales (sin las cerradas o vendidas; las vendidas en parte, con su parte) más las creadas en la partida.
	return prop.vigentes(catalogo.get("empresas", []))


func factor(e: Dictionary) -> float:
	## Multiplicador del resultado por el precio ligado: 1 + elasticidad × (precio / media − 1); 1 si no está ligada a un precio del juego.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var liga: Variant = e.get("ligada_a", null)
	var el: Dictionary = _cfg().get("elasticidad", {})
	if liga == null or not el.has(String(liga)):
		return 1.0
	var media := _m.economia.media(String(liga))
	if media <= 0.0:
		return 1.0
	return 1.0 + float(el[String(liga)]) * (_m.economia.valor(String(liga)) / media - 1.0)


func resultado_anual(e: Dictionary) -> float:
	## Resultado anual de la empresa hoy, en puntos fiscales: base × factor del precio + |base| × (multiplicador de gestión − 1 + modelo).
	var base := float(e["resultado_anual_ilustrativo"])
	return base * factor(e) + absf(base) * (multiplicador(String(e["id"])) - 1.0 + prop.resultado_modelo(String(e["id"])))


func desvio_semanal() -> float:
	## Suma de (resultado de hoy − base) / semanas del año de las reales, más el resultado completo de las creadas, menos el flujo
	## perdido de las vendidas o cerradas: el desvío bruto por semana, antes de la curva (ver aporte_anual).
	var p := _partes()
	return float(p["precio"]) + float(p["gestion"])


func _partes() -> Dictionary:
	## {precio, gestion} por semana: desvío por precio del cobre o el petróleo (base × (factor − 1)) y el resto (gestión, modelos, creadas,
	## vendidas o cerradas). Mismo cálculo que resultado_anual por empresa (ver EmpresasPartes, que lo hace con tablas, §EX).
	return _tablas_partes.partes(self, _ref.get_ref() as MotorTurno)


var _tablas_partes := EmpresasPartes.new()


func rendimiento() -> float:
	## Bono sobre la parte positiva del aporte de gestión: tecnologías (bono.recurrente.rendimiento_empresas) más habilidades, con tope_rendimiento.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c: Dictionary = _cfg().get("curva", {})
	var r := _m.mod.tecnologias.recurrente("rendimiento_empresas") + _m.mod.habilidad.mod("rendimiento_empresas")
	return clampf(r, 0.0, float(c.get("tope_rendimiento", 0.0)))


func curva(x: float) -> float:
	## Rendimientos decrecientes sin techo (§DU), al año: lineal hasta `lineal_hasta` y luego lineal_hasta + escala × ln(1 + exceso / escala);
	## las pérdidas entran enteras.
	var c: Dictionary = _cfg().get("curva", {})
	var esc := float(c.get("escala_anual", 0.0))
	var lin := float(c.get("lineal_hasta", 0.0))
	if x <= lin or esc <= 0.0:
		return x
	return lin + esc * log(1.0 + (x - lin) / esc)


func aporte_anual() -> Dictionary:
	## Lo que las empresas agregan a la caja al año a este ritmo: {precio (acotado), gestion_bruta, gestion (con rendimiento y curva), total}.
	var c := _cfg()
	var p := _partes()
	var sem := float(c["semanas_por_anio"])
	var per := sem / float(c["cada_semanas"])
	var tp := float(c["tope_precio_periodo"]) * per
	var g := float(p["gestion"]) * sem
	var ge := _con_curva(g)
	var pr := clampf(float(p["precio"]) * sem, -tp, tp)
	return {"precio": pr, "gestion_bruta": g, "gestion": ge, "total": pr + ge}


func _con_curva(bruta: float) -> float:
	return curva(bruta * (1.0 + rendimiento()) if bruta > 0.0 else bruta)


func resumen() -> Dictionary:
	## Solo salida: {total_base, total_hoy, utilidad, deficit, n} del conjunto, en puntos fiscales al año.
	var base := 0.0
	var hoy := 0.0
	var ut := 0
	var de := 0
	for e in empresas():
		base += float(e["resultado_anual_ilustrativo"])
		var r := resultado_anual(e)
		hoy += r
		if r >= 0.0:
			ut += 1
		else:
			de += 1
	return {"total_base": base, "total_hoy": hoy, "utilidad": ut, "deficit": de, "n": empresas().size()}


func amanecer() -> void:
	## En gobierno, cada `cada_semanas` semanas suma a la caja el aporte de esas semanas (precio acotado, gestión con la curva).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	if c.is_empty() or empresas().is_empty() or _m.estado.etapa != "gobierno":
		return
	prop.retiro_anual()
	epi.amanecer()
	if _m.estado.turno_actual % int(c["cada_semanas"]) != 0:
		return
	prop.periodo()
	rebaja.periodo(float(c["cada_semanas"]) / float(c["semanas_por_anio"]))
	var d := float(aporte_anual()["total"]) * float(c["cada_semanas"]) / float(c["semanas_por_anio"])
	d += _periodo_acciones()
	if not is_zero_approx(d):
		_m.fx.sumar_ind("fiscal", d, String(c["texto_motivo"]))


# --- Acciones por empresa (V3-06..V3-08) ---

func _acc() -> Dictionary:
	return _cfg().get("acciones", {})


func estado_de(id: String) -> Dictionary:
	## Estado de gestión de una empresa (copia con valores por defecto si aún no hay acciones; no crea la clave).
	var a := _acc()
	var base := {"cap": 0.0, "retiro": float(a.get("retiro_defecto", 0.0)), "tarifa": 0, "dot": 1.0, "gerente": "", "exp": 0, "mod_lista": -1, "mod_cap": 0.0, "ult": -1}
	var guardado: Dictionary = (_ref.get_ref() as MotorTurno).estado.extra.get("empresas", {}).get(id, {})
	base.merge(guardado, true)
	return base


func multiplicador(id: String) -> float:
	## 1 + capacidad ganada + efecto de la tarifa + efecto de la dotación + eficiencia del gerente (1 si no hubo acciones).
	var g: Variant = (_ref.get_ref() as MotorTurno).estado.extra.get("empresas", _VACIO).get(id)
	if g == null:
		return 1.0
	var a := _acc()
	var s: Dictionary = g  # = estado_de(id), sin armar la copia: los campos que faltan valen lo mismo que en estado_de
	var mult := 1.0 + float(s.get("cap", 0.0)) + float(s.get("tarifa", 0)) * float(a["tarifa"]["resultado"])
	mult += (1.0 - float(s.get("dot", 1.0))) / float(a["dotacion"]["paso"]) * float(a["dotacion"]["resultado_por_paso"])
	var ger := String(s.get("gerente", ""))
	if ger != "":
		mult += float(a["nombrar"][ger]["eficiencia"])
	return mult


const _VACIO := {}


func buscar(id: String) -> Dictionary:
	## Registro del catálogo con ese id ({} si no existe).
	var lista := empresas()
	if not is_same(lista, _bx_lista) or lista.size() != _bx_n:  # índice por id de la lista vigente (la misma mientras la propiedad no cambie)
		_bx_lista = lista
		_bx_n = lista.size()
		_bx = {}
		for e in lista:
			var k := String(e["id"])
			if not _bx.has(k):
				_bx[k] = e  # la primera con ese id, como el recorrido
	var r: Variant = _bx.get(id)
	return r if r != null else {}


var _bx_lista: Variant = null
var _bx_n := -1
var _bx: Dictionary = {}


func verificar(accion: String, id: String, b: String) -> Dictionary:
	## ¿Se puede hacer `accion` sobre la empresa `id` con parámetro `b`? {ok} o {ok:false, razon} (texto en razones.gd).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if accion in EmpresasPropiedad.ACCIONES:
		return prop.verificar(accion, id, b)
	if accion in RebajaEmpresas.ACCIONES:
		return rebaja.verificar(accion, id)
	if accion == "episodio":
		return epi.verificar(id, b) if _m.estado.etapa == "gobierno" else {"ok": false, "razon": "empresa_sin_gobierno"}
	var a := _acc()
	var e := buscar(id)
	if a.is_empty() or e.is_empty() or not (accion in ["retiro", "potenciar", "modernizar", "expandir", "tarifa", "dotacion", "nombrar"]):
		return {"ok": false, "razon": "empresa_invalida"}
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "empresa_sin_gobierno"}
	if String(e["control"]) != "total":
		return {"ok": false, "razon": "empresa_parcial"}
	var s := estado_de(id)
	if int(s["ult"]) == _m.estado.turno_actual:
		return {"ok": false, "razon": "empresa_ya_semana"}
	var cf := costo(accion, id)
	if cf > 0.0 and _m.estado.ind("fiscal") < cf:
		return {"ok": false, "razon": "empresa_sin_caja"}
	match accion:
		"retiro":
			if not b.is_valid_int() or not (float(int(b)) in a["retiros"]) or int(b) == roundi(float(s["retiro"]) * 100.0):
				return {"ok": false, "razon": "empresa_parametro"}
		"modernizar":
			if int(s["mod_lista"]) >= 0:
				return {"ok": false, "razon": "empresa_obra_en_curso"}
		"tarifa":
			var t := int(s["tarifa"]) + (1 if b == "subir" else -1)
			if not (b in ["subir", "bajar"]) or t < int(a["tarifa"]["min"]) or t > int(a["tarifa"]["max"]):
				return {"ok": false, "razon": "empresa_tope" if b in ["subir", "bajar"] else "empresa_parametro"}
		"dotacion":
			var d := float(s["dot"]) + (1.0 if b == "mas" else -1.0) * float(a["dotacion"]["paso"])
			if not (b in ["mas", "menos"]) or d < float(a["dotacion"]["min"]) - float(a["dotacion"]["paso"]) / 2.0 or d > float(a["dotacion"]["max"]) + float(a["dotacion"]["paso"]) / 2.0:
				return {"ok": false, "razon": "empresa_tope" if b in ["mas", "menos"] else "empresa_parametro"}
		"nombrar":
			if not (a["nombrar"].get(b) is Dictionary) or String(s["gerente"]) == b:
				return {"ok": false, "razon": "empresa_parametro"}
	return {"ok": true}


func actuar(accion: String, id: String, b: String = "") -> Dictionary:
	## Ejecuta una acción sobre una empresa y la registra en el guardado. {ok, texto} o {ok:false, razon} sin cambiar nada.
	var v := verificar(accion, id, b)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "empresas", "accion": accion, "a": id, "b": b})
	return {"ok": true, "texto": _ejecutar(accion, id, b)}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo empresas (la cola de decisiones, §FB, tiene sus propias entradas).
	if (_ref.get_ref() as MotorTurno).mod.cola_empresas.reproducir(ent):
		return
	if bool(verificar(String(ent["accion"]), String(ent["a"]), String(ent["b"]))["ok"]):
		_ejecutar(String(ent["accion"]), String(ent["a"]), String(ent["b"]))


func _ejecutar(accion: String, id: String, b: String) -> String:
	if accion in RebajaEmpresas.ACCIONES:
		return rebaja.aplicar(accion, id)
	if accion == "episodio":
		return epi.resolver(id, b)
	if accion in EmpresasPropiedad.ACCIONES:
		var t := prop.aplicar(accion, id, b)
		(_ref.get_ref() as MotorTurno).estado.registrar_accion("empresa", {"accion": accion, "id": id, "b": b})
		return t
	return _aplicar(accion, id, b)


func ejecutar_desde_cola(accion: String, id: String, b: String) -> String:
	## Ejecuta una decisión ya verificada que estaba en la cola (§FB): no es una entrada del guardado, la reproduce el amanecer.
	return _ejecutar(accion, id, b)


func capitalizar(id: String) -> void:
	## Una ley que crearía una empresa que ya existe la capitaliza (§FB): suma la capacidad de un aporte de capital, sin cobrar caja.
	var s := estado_de(id)
	s["cap"] = _crecer(float(s["cap"]), float(_acc()["potenciar"]["capacidad"]))
	_guardar(id, s)


func fijar_retiro(id: String, frac: float) -> void:
	## Fija el retiro de utilidades (0–1) de una empresa sin pasar por la decisión semanal (Ley de Presupuestos, directorio, creación).
	var s := estado_de(id)
	s["retiro"] = frac
	_guardar(id, s)


func marcar_semana(id: String) -> void:
	## Anota que la empresa ya tuvo su decisión de esta semana.
	var s := estado_de(id)
	s["ult"] = (_ref.get_ref() as MotorTurno).estado.turno_actual
	_guardar(id, s)


func fijar_retiros_ley(anio: int, retiros: Variant) -> Dictionary:
	## Gancho de V3-10 para la Ley de Presupuestos: retiros {id: porcentaje} del año `anio` (ver EmpresasPropiedad.fijar_retiros_ley).
	return prop.fijar_retiros_ley(anio, retiros)


func _aplicar(accion: String, id: String, b: String) -> String:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var a := _acc()
	var cfg: Dictionary = a[accion]
	var motivo := String(a["texto_motivo"])
	var s := estado_de(id)
	var texto := ""
	var cf := costo(accion, id)
	if cf > 0.0:
		_m.fx.sumar_ind("fiscal", -cf, motivo)
	match accion:
		"retiro":
			s["retiro"] = float(int(b)) / 100.0
			texto = "Retiro de utilidades fijado en %s %%." % b
		"potenciar":
			s["cap"] = _crecer(float(s["cap"]), float(cfg["capacidad"]))
			texto = "Aporte de capital hecho: la empresa rinde más."
		"modernizar":
			s["mod_lista"] = _m.estado.turno_actual + int(cfg["semanas"])
			s["mod_cap"] = float(cfg["capacidad"])
			texto = "Modernización en marcha: lista en %d semanas." % int(cfg["semanas"])
		"expandir":
			s["cap"] = _crecer(float(s["cap"]), float(cfg["capacidad"]))
			s["exp"] = int(s["exp"]) + 1
			_m.fx.delta_aprobacion(float(cfg["aprobacion"]), "")
			epi.empleo(id, "expandir")
			texto = "Expansión inaugurada: más cobertura y algo de aprobación."
		"tarifa":
			var paso := 1 if b == "subir" else -1
			s["tarifa"] = int(s["tarifa"]) + paso
			_m.fx.delta_aprobacion(-float(paso) * float(cfg["aprobacion"]), "")
			texto = "Tarifa al alza: mejor resultado, menos aprobación." if paso > 0 else "Tarifa a la baja: más aprobación, menos resultado."  # frases enteras: «Tarifa %s.» calzaba con cualquier texto que empiece por «Tarifa»
		"dotacion":
			var paso2 := 1.0 if b == "mas" else -1.0
			s["dot"] = float(s["dot"]) + paso2 * float(cfg["paso"])
			texto = "Dotación %s." % ("aumentada" if paso2 > 0.0 else "recortada")
			epi.empleo(id, "contratar" if paso2 > 0.0 else "recortar")
			if paso2 > 0.0:
				_m.fx.delta_aprobacion(float(cfg["aprobacion_mas"]), "")
			else:
				_azar.seed = Huella.fnv32("%d:%d:%d:%s:huelga" % [_m.estado.semilla, _m.estado.ciclo, _m.estado.turno_actual, id])
				var fac := float(a["nombrar"][String(s["gerente"])].get("huelga_factor", 1.0)) if String(s["gerente"]) != "" else 1.0
				if _azar.randf() < float(cfg["prob_huelga"]) * fac:
					_m.fx.delta_aprobacion(float(cfg["huelga_aprobacion"]), "")
					_m.fx.sumar_ind("capital", float(cfg["huelga_capital"]), motivo)
					epi.abrir(id, "huelga")
					texto += " Los sindicatos van a huelga."
		"nombrar":
			s["gerente"] = b
			_m.fx.sumar_ind("capital", float(cfg[b]["capital"]), motivo)
			texto = "Nuevo gerente general: %s." % String(cfg[b]["texto"])
	s["ult"] = _m.estado.turno_actual
	_guardar(id, s)
	_m.estado.registrar_accion("empresa", {"accion": accion, "id": id, "b": b})
	return texto


func _cap(v: float) -> float:
	return maxf(v, float(_acc()["capacidad_min"]))


func _crecer(cap: float, g: float) -> float:
	## Suma capacidad sin techo (§DU): la ganancia se divide por (1 + capacidad actual / escala_capacidad), cada vez más lenta.
	return _cap(cap + g / (1.0 + maxf(cap, 0.0) / float(_acc()["escala_capacidad"])))


func costo(accion: String, id: String) -> float:
	## Caja que cuesta la acción hoy (la expansión sube con cada expansión hecha).
	var a: Dictionary = _acc()[accion]
	var c := float(a.get("costo_fiscal", 0.0))
	if a.has("costo_creciente"):
		c *= 1.0 + float(a["costo_creciente"]) * float(int(estado_de(id)["exp"]))
	return c


func rinde(accion: String, id: String) -> Dictionary:
	## Lo que esa inversión le suma a la caja al año, hoy, y en cuántos años se paga: {anual, anios} (anios INF si no suma nada). Una empresa
	## chica rinde poco aunque suba el mismo porcentaje, y con la curva cada inversión rinde menos que la anterior.
	var cap := float(estado_de(id)["cap"])
	var anual := absf(float(buscar(id).get("resultado_anual_ilustrativo", 0.0))) * (_crecer(cap, float(_acc()[accion].get("capacidad", 0.0))) - cap)
	var bruta := float(aporte_anual()["gestion_bruta"])
	anual = _con_curva(bruta + anual) - _con_curva(bruta)
	return {"anual": anual, "anios": costo(accion, id) / anual if anual > 0.0 else INF}


func _guardar(id: String, s: Dictionary) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _m.estado.extra.has("empresas"):
		_m.estado.extra["empresas"] = {}
	_m.estado.extra["empresas"][id] = s


func _periodo_acciones() -> float:
	## Cada periodo: retiro distinto del de partida mueve caja y capacidad, obras listas suman capacidad y el operador puede dar escándalo.
	## Devuelve lo que el retiro agrega a la caja en el periodo.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var todos: Dictionary = _m.estado.extra.get("empresas", {})
	if todos.is_empty():
		return 0.0
	var a := _acc()
	var c := _cfg()
	var extra := 0.0
	for id in todos.keys():
		var e := buscar(String(id))
		if e.is_empty():
			continue
		var s := estado_de(String(id))
		var dif := float(s["retiro"]) - float(a["retiro_defecto"])
		extra += dif * maxf(resultado_anual(e), 0.0) * float(c["cada_semanas"]) / float(c["semanas_por_anio"])
		s["cap"] = _cap(float(s["cap"]) - dif * float(a["efecto_retiro_capacidad"]))
		if int(s["mod_lista"]) >= 0 and _m.estado.turno_actual >= int(s["mod_lista"]):
			s["cap"] = _crecer(float(s["cap"]), float(s["mod_cap"]))
			s["mod_lista"] = -1
			s["mod_cap"] = 0.0
		if String(s["gerente"]) != "":
			var g: Dictionary = a["nombrar"][String(s["gerente"])]
			_azar.seed = Huella.fnv32("%d:%d:%d:%s:escandalo" % [_m.estado.semilla, _m.estado.ciclo, _m.estado.turno_actual, String(id)])
			if _azar.randf() < float(g.get("escandalo_prob", 0.0)):
				_m.fx.delta_aprobacion(float(g["escandalo_aprobacion"]), "")
				_m.estado.registrar_accion("empresa", {"accion": "escandalo", "id": String(id), "b": ""})
				epi.abrir(String(id), "escandalo")
		_guardar(String(id), s)
	return extra
