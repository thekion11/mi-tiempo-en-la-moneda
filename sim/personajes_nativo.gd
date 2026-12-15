class_name PersonajesNativo
extends RefCounted
## Ruta nativa (C++, clase NucleoPersonajes; docs/NATIVO.md) del amanecer de la profundidad de personajes (ProfundidadPersonajes.amanecer).
## Dueño, 15-dic-2026: «Reescribir en C++» (para bajar la semana de 2 ms a menos de 1 ms). Mismo resultado bit a bit que la ruta GDScript,
## que sigue intacta y es la única en web y donde no hay binario. En C++ van el pase de deriva (DerivaPersonajes.pase desde el recorrido),
## la lectura del registro hasta las reacciones de grupo (HechosPersonajes.leer) y el ánimo de quienes tocó; aquí quedan la preparación
## (señales, constantes de cada personaje), las promesas cumplidas, los arcos y lo que toca otros módulos (el núcleo lo pide de vuelta:
## salida de un ministro, sorteo del arco de escándalo, titular de un área, crear una ficha viva).

var _nat: Object = null
var _probado := false
var _k := PackedFloat64Array()  # [ambición base, competencia base, ¿de hacienda? (1/0), lealtad objetivo] por personaje del elenco
var _k_de: Array = []  # elenco con que se armó _k
var _k_firma := 0  # firma de tu ideología (DerivaPersonajes._obj_firma) con que se armó _k
var _par := PackedFloat64Array()  # tasas compuestas del pase (dependen solo de la sección y de pase_semanas)
var _grupos := {}  # id -> grupo de su ficha base, para los personajes del elenco (la traición excluye a algunos grupos)
var _grupos_de: Array = []  # elenco con que se armó _grupos
var _grupos_n := -1  # tamaño del catálogo de ministros con que se armó _grupos


static var _compartido: Array = []  # los dos últimos [sección de leyes, agendas, elenco ampliado, mociones del veto, NucleoPersonajes configurado con ellos]


func _nucleo(p: ProfundidadPersonajes, _m: MotorTurno) -> Object:
	## El núcleo de este motor. Configurarlo cuesta ~2 ms: se comparte entre los motores con la misma configuración (las reproducciones de
	## guardados) y, cuando pasa de un motor a otro, olvida lo que había preguntado al anterior (titulares y fichas de hacienda).
	if not _probado:
		_probado = true
		var cf := p.cfg()
		var ag := FichasPersonajes.agendas()
		var am := FichasPersonajes.ampliado()
		var mos: Variant = _m.catalogo_leyes.get("veto", {}).get("mociones", [])
		for c in _compartido:
			if is_same(c[0], cf) and is_same(c[1], ag) and is_same(c[2], am) and is_same(c[3], mos):
				_nat = c[4]
				_compartido.erase(c)
				_compartido.push_front(c)  # el más reciente adelante
				break
		if _nat == null:
			var o: Object = Nativo.crear("NucleoPersonajes")
			var tm := {}  # = HechosPersonajes._veto: título de cada moción de veto
			for mo in mos:
				tm[String(mo["id"])] = String(mo["titulo"])
			if o != null and bool(o.call("configurar", cf, ag, am, tm)):
				_nat = o
				_compartido.push_front([cf, ag, am, mos, o])
				_compartido.resize(mini(_compartido.size(), 2))  # el de las reproducciones y el del último motor con leyes propias
	if _nat != null and int(_nat.get_meta("motor", 0)) != p.get_instance_id():
		_nat.call("reiniciar")
		_nat.set_meta("motor", p.get_instance_id())
	return _nat


func amanecer(p: ProfundidadPersonajes, _m: MotorTurno) -> bool:
	## Lo que sigue de ProfundidadPersonajes.amanecer después de fijar las señales, por la ruta nativa; false si no hay ruta nativa
	## (sin binario, SIM_SIN_NATIVO=1 o datos que el núcleo no sabe tratar): entonces sigue la ruta GDScript.
	var nat := _nucleo(p, _m)
	if nat == null or not _m.estado.extra.has("personajes"):
		return false
	var cf := p.cfg()
	var n := int(cf["pase_semanas"])
	var pase := _m.estado.turno_actual % n == 0
	if pase:
		_pase(p, _m, n, nat)
	else:
		_si_cambian_senales(p, _m, nat)
	if pase or _m.estado.turno_actual % int(cf["lectura_semanas"]) == 0:
		p._en_lote = true
		p._sem = _m.eventos.semana_abs()
		p._tocados.clear()
		nat.call("leer", p.meta(), _m.estado.registro_acciones, p._todos(), p._tocados, p._sem, _m.estado.gabinete, _m.catalogo_ministros,
			_m._cartas_por_id, p, _m.gabinete, p.arcos)
		if pase:
			HechosPersonajes._promesas(p, _m)
		p._en_lote = false
		nat.call("animos", p._todos(), p._tocados, p._crisis, p._sin_caja, p)
	p.arcos.amanecer(pase)
	return true


func _pase(p: ProfundidadPersonajes, _m: MotorTurno, n: int, nat: Object) -> void:
	## = DerivaPersonajes.pase hasta el recorrido del elenco, que hace el núcleo.
	var d := p.deriva
	var senal := p.fijar_senales()
	var crisis := bool(senal[0])
	var sin_caja := bool(senal[1])
	if _par.is_empty():
		var dv: Dictionary = p.cfg()["deriva"]
		_par = PackedFloat64Array([DerivaPersonajes.paso(float(dv["lealtad_hacia_objetivo"]), n), DerivaPersonajes.paso(float(dv["relacion_hacia_lealtad"]), n),
			DerivaPersonajes.paso(float(dv["ambicion_hacia_base"]), n), DerivaPersonajes.paso(float(dv["competencia_hacia_base"]), n),
			pow(float(dv["humor_decae"]), n), float(dv["humor_crisis"]) * n, float(dv["humor_sin_caja"]) * n, float(dv["humor_max"])])
	var par := _par.duplicate()
	if not crisis:
		par[5] = 0.0
	if not sin_caja:
		par[6] = 0.0
	d._revisar_ideologia(_m)
	var el := p.elenco()
	if not is_same(el, _k_de) or d._obj_firma != _k_firma:
		_k_de = el
		_k_firma = d._obj_firma
		_k = PackedFloat64Array()
		for id in el:
			if FichasPersonajes.base(_m, id).is_empty():
				_k.append_array([0.0, 0.0, 0.0, 0.0])  # sin ficha base no hay estado vivo: el núcleo no lo lee
				continue
			var k := d._constantes(_m, id)
			_k.append_array([float(k[0]), float(k[1]), 1.0 if bool(k[2]) else 0.0, float(k[3])])
	var todos: Dictionary = _m.estado.extra["personajes"]
	var mt := p.meta()
	var acum: Dictionary = mt["acum"]
	mt["acum"] = {}
	nat.call("pase", todos, el, _k, par, crisis, sin_caja, acum, _m.eventos.semana_abs(), _m._cartas_por_id, p)


func _si_cambian_senales(p: ProfundidadPersonajes, _m: MotorTurno, nat: Object) -> void:
	## = ProfundidadPersonajes._si_cambian_senales, con el recálculo del ánimo de todo el elenco en el núcleo.
	var sv: Array = p._senal_vista
	if sv[0] and sv[1] == p._crisis and sv[2] == p._sin_caja:
		return
	p._senal_vista = [true, p._crisis, p._sin_caja]
	var mt := p.meta()
	var senal := [p._crisis, p._sin_caja]
	if mt.get("senal", []) == senal:
		return
	mt["senal"] = senal
	nat.call("animos", p._todos(), p.elenco(), p._crisis, p._sin_caja, p)


func buscar(a: ArcosPersonajes, _m: MotorTurno, sem: int, mt: Dictionary) -> bool:
	## = ArcosPersonajes._buscar por la ruta nativa (elige el arco en C++ y lo abre ArcosPersonajes._abrir); false si no hay ruta nativa.
	var p := a._prof()
	var nat := _nucleo(p, _m)
	if nat == null:
		return false
	var el := p.elenco()
	if not is_same(el, _grupos_de) or _grupos_n != _m.catalogo_ministros.size():
		_grupos_de = el
		_grupos_n = _m.catalogo_ministros.size()
		_grupos = {}
		for id in el:
			_grupos[id] = FichasPersonajes.base(_m, id).get("grupo", "")
	var viv_c: Dictionary = mt["vividos"].get(str(_m.estado.ciclo), ArcosPersonajes._NADA)
	var r: Array = nat.call("buscar", _m.estado.extra.get("personajes", ArcosPersonajes._NADA), el, _m.estado.gabinete, viv_c, _grupos,
		_m.catalogo_ministros, _m.estado.semilla, sem)
	if not r.is_empty():
		a._abrir(_m, String(r[0]), String(r[1]), sem)
	return true
