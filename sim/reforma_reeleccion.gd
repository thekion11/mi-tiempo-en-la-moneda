class_name ReformaReeleccion
extends RefCounted
## La reforma de reelección como carta interactiva (§R19, 24-dic-2026, pedido del dueño: «si cambio la constitución para eliminar o modificar
## las reelecciones, ¿qué pasa?»). Antes de presentar la carta reforma_reeleccion eliges qué reforma va al Congreso (leyes.json ›
## reforma_reeleccion › versiones): «una» (una sola reelección inmediata, la de siempre) o «indefinida» (sin tope, más cara, con castigo
## en cada campaña de reelección y la oposición que puede derogarla si llegas débil al final del mandato). La reforma queda vigente en los
## gobiernos siguientes (decisión del dueño, 22-dic-2026, «2»), y el tope de mandatos seguidos ya no se salta postulando: la racha se
## guarda mientras ganes tu propia reelección (antes continuar_carrera la borraba). Sin la carta en juego no cambia nada: si nunca eliges,
## vale la versión «una» y las partidas de siempre dan el mismo resultado. Mecánica ilustrativa: la reelección inmediata no existe en la
## Constitución vigente (art. 25).

const CARTA := "reforma_reeleccion"

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Bloque leyes.json › reforma_reeleccion ({} si los datos no lo traen: entonces todo funciona como antes, con la versión «una»).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get(CARTA, {})


func version() -> String:
	## Versión elegida para la reforma («una» si nunca se eligió).
	return String((_ref.get_ref() as MotorTurno).estado.extra.get("reeleccion_version", "una"))


func ficha(v: String = "") -> Dictionary:
	## Datos de una versión (la elegida si v es ""): nombre, texto, mandatos_max, costo y castigos.
	var vs: Dictionary = cfg().get("versiones", {})
	return vs.get(version() if v == "" else v, vs.get("una", {}))


func versiones() -> Array:
	## Las versiones que se pueden elegir, en orden, con su id, para la hoja que se abre al presentar la carta.
	var res: Array = []
	for id in cfg().get("orden", []):
		var f: Dictionary = (cfg()["versiones"][id] as Dictionary).duplicate()
		f["id"] = String(id)
		res.append(f)
	return res


func pide_eleccion(carta_id: String) -> bool:
	## ¿Hay que elegir la versión antes de presentar esta carta? Solo la reforma, con versiones en los datos y sin haberla elegido ya.
	var _m: MotorTurno = _ref.get_ref()
	return carta_id == CARTA and not cfg().is_empty() and not _m.estado.extra.has("reeleccion_version") and not _m.estado.cartas_ejecutadas.has(CARTA)


func elegir(v: String) -> Dictionary:
	## Fija la versión que va al Congreso y cobra su costo extra (aprobación, cohesión y capital: leyes.json › …versiones › costo). Se
	## registra para el replay. Se puede cambiar mientras la carta no se haya presentado; el costo se cobra solo la primera vez.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	if not (cfg().get("versiones", {}) as Dictionary).has(v):
		return {"ok": false, "razon": "version_invalida"}
	if e.cartas_ejecutadas.has(CARTA):
		return {"ok": false, "razon": "ya_ejecutada"}
	var primera := not e.extra.has("reeleccion_version")
	e.extra["reeleccion_version"] = v
	e.registrar_entrada("ext", {"modulo": "reeleccion", "accion": "elegir", "a": v, "b": ""})  # forma de toda entrada «ext» (ValidarGuardado)
	if primera:
		for k in (ficha(v).get("costo", {}) as Dictionary):
			_m.fx.sumar_ind(String(k), float(ficha(v)["costo"][k]))
	return {"ok": true, "version": v}


func reproducir(ent: Dictionary) -> void:
	## Replay de la elección de versión.
	if String(ent.get("accion", "")) == "elegir":
		elegir(String(ent["a"]))


func vigente() -> bool:
	## ¿Rige la reelección? La carta aprobada (queda para los gobiernos siguientes) y no derogada por la oposición.
	var e := (_ref.get_ref() as MotorTurno).estado
	return e.cartas_ejecutadas.has(CARTA) and not bool(e.extra.get("reeleccion_derogada", false))


func mandatos_max() -> int:
	## Mandatos seguidos como máximo con la versión vigente (la «una» usa segundo_mandato › mandatos_max, como antes).
	var _m: MotorTurno = _ref.get_ref()
	return int(ficha().get("mandatos_max", _m.catalogo_leyes["segundo_mandato"]["mandatos_max"]))


func mandatos_seguidos() -> int:
	## Mandatos seguidos de la racha actual (el que termina incluido).
	return int((_ref.get_ref() as MotorTurno).estado.extra.get("mandatos_seguidos", 1))


func permite_postular() -> bool:
	## ¿Puedes ir a la reelección al terminar este mandato? Reforma vigente y sin llegar al tope de mandatos seguidos.
	return vigente() and mandatos_seguidos() < mandatos_max()


func se_deroga() -> bool:
	## ¿El Congreso derogaría ahora la reelección sin límite? Desde derogacion › desde_mandato, si la aprobación queda bajo aprobacion_max.
	var _m: MotorTurno = _ref.get_ref()
	var der: Dictionary = ficha().get("derogacion", {})
	return vigente() and not der.is_empty() and mandatos_seguidos() >= int(der["desde_mandato"]) and _m.estado.ind("aprobacion") < float(der["aprobacion_max"])


func podra_postular() -> bool:
	## Lo que verá la pantalla de fin: ¿al cerrar este mandato vas a tu reelección? (permite_postular y sin derogación).
	return permite_postular() and not se_deroga()


func al_continuar(previa: String) -> void:
	## Lo llama MotorMandato.continuar_carrera antes de abrir el periodo siguiente. Al final de un mandato con la versión «indefinida», si
	## llegas débil (aprobación bajo derogacion › aprobacion_max) desde tu segundo mandato seguido, el Congreso la deroga. Si vas a tu
	## reelección, la racha se guarda (al ganar suma uno en al_asumir) y la versión «indefinida» castiga la campaña por cada mandato
	## seguido; si no, la racha se corta.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	if previa == "fin_mandato" and se_deroga():
		e.extra["reeleccion_derogada"] = true
		e.registrar_accion("reeleccion_derogada", {"mandatos": mandatos_seguidos()}, true)
	if previa == "fin_mandato" and permite_postular():
		e.extra["postula_reeleccion"] = true
		var cast := float(ficha().get("castigo_campana_por_mandato", 0.0)) * float(mandatos_seguidos() - 1)
		e.extra["castigo_reeleccion"] = cast  # lo que pesó (para la pantalla y las pruebas: castigo_derrota se gasta al abrir la campaña)
		if cast > 0.0:
			e.extra["castigo_derrota"] = minf(float(e.extra.get("castigo_derrota", 0.0)) + cast, float(ficha().get("castigo_campana_max", cast)))
	else:
		e.extra.erase("postula_reeleccion")
		e.extra.erase("mandatos_seguidos")
		e.extra.erase("castigo_reeleccion")


func al_asumir() -> void:
	## Lo llama MotorMandato.asumir_gobierno: si ganaste tu propia reelección, la racha suma un mandato; si llegaste desde la oposición, empieza de nuevo.
	var e := (_ref.get_ref() as MotorTurno).estado
	if bool(e.extra.get("postula_reeleccion", false)):
		e.extra["mandatos_seguidos"] = mandatos_seguidos() + 1
	else:
		e.extra.erase("mandatos_seguidos")
	e.extra.erase("postula_reeleccion")
	e.extra.erase("castigo_reeleccion")


func resumen() -> Dictionary:
	## Para la pantalla de fin y la ficha de la carta: versión, si rige, la racha y el tope.
	return {"version": version(), "nombre": String(ficha().get("nombre", "")), "vigente": vigente(),
			"derogada": bool((_ref.get_ref() as MotorTurno).estado.extra.get("reeleccion_derogada", false)),
			"mandatos": mandatos_seguidos(), "mandatos_max": mandatos_max(), "puede_postular": podra_postular(), "se_deroga": se_deroga()}
