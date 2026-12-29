class_name CarreraGuardado
extends RefCounted
## Guardado por eventos del modo «Carrera desde cero» (§R15; versión 2 con la fase 2, 3 con la fase 3, 4 con la salida de La Moneda, §R23, 5 con «Carrera desde el liceo», §R24): semilla, inicio (nombre, región, origen) y entradas. Validación estructural
## antes de reproducir (igual que ValidarGuardado para la partida de gobierno) y reproducción exacta. tools/check_entradas.py revisa que
## cada tipo que anotan CarreraVida y CarreraPolitica esté en ENTRADAS y en el `match` de reproducir.

const S := TYPE_STRING
const I := TYPE_INT
## tipo de entrada -> {clave: tipo} obligatorias (los números JSON llegan como float: cuentan como entero si no tienen decimales)
const ENTRADAS := {
	"v_semestre": {"foco": S}, "v_estudiar": {"carrera": S, "institucion": S, "pago": S}, "v_trabajo": {"id": S}, "v_afiliar": {"partido": S},
	"v_decision": {"evento": S, "idx": I}, "v_postular": {"cargo": S}, "v_campana": {"accion": S}, "v_presidencial": {"via": S},
	"v_mudarse": {"region": S}, "v_renunciar": {}, "v_primaria": {"cargo": S}, "v_votar": {"ley": S, "voto": S}, "v_comision": {"id": S},
	"v_proyecto": {"id": S}, "v_nombramiento": {"respuesta": S}, "v_interpelacion": {"respuesta": S}, "v_adp": {"servicio": S},
	"v_empresa": {"accion": S}, "v_interna": {"cargo": S}, "v_fundar": {"nombre": S, "sigla": S, "orientacion": S}, "v_retirarse": {},
	"v_liceo_inicio": {"tipo_liceo": S}, "v_liceo_decision": {"evento": S, "idx": I}, "v_liceo_respuesta": {"pregunta": S, "idx": I},
	"v_liceo_semestre": {"foco": S}, "v_liceo_ceal": {"rol": S, "propuesta": S, "gesto": S}, "v_paes": {"electiva": S}, "v_graduar": {"idx": I},
}


static func entrada_valida(e: Variant) -> bool:
	## ¿La entrada tiene un tipo conocido y sus claves con el tipo esperado?
	if not (e is Dictionary) or not (e.get("tipo") is String) or not ENTRADAS.has(String(e["tipo"])):
		return false
	var req: Dictionary = ENTRADAS[String(e["tipo"])]
	for k in req:
		var x: Variant = e.get(k)
		if int(req[k]) == I:
			if not ((x is int) or ((x is float) and x == floorf(x))):
				return false
		elif typeof(x) != int(req[k]):
			return false
	return true


static func valido(g: Variant) -> bool:
	## ¿El guardado tiene versión conocida, semilla entera, inicio con textos y entradas válidas?
	if not (g is Dictionary) or not (g.get("entradas") is Array) or not (g.get("inicio") is Dictionary):
		return false
	var ver: Variant = g.get("version")
	var sem: Variant = g.get("semilla")
	if not ((ver is int) or (ver is float)) or int(ver) < 1 or int(ver) > CarreraVida.VERSION or not ((sem is int) or ((sem is float) and sem == floorf(sem))):
		return false
	for k in ["nombre", "region", "origen"]:
		if not (g["inicio"].get(k) is String):
			return false
	var mon: Variant = g["inicio"].get(CarreraMoneda.CLAVE, {})  # §R23 (versión 4): la salida de La Moneda
	if not (mon is Dictionary) or (not (mon as Dictionary).is_empty() and not CarreraMoneda.salida_valida(mon)):
		return false
	if g["inicio"].has("desde") and not ["liceo", "adulto"].has(g["inicio"]["desde"]):  # §R24 (versión 5)
		return false
	var rg: Variant = g["inicio"].get("reglas", 1)  # CarreraFamilia.REGLAS: con qué eventos se sorteó la vida
	if not (rg is int or (rg is float and rg == floorf(rg))) or int(rg) < 1 or int(rg) > CarreraFamilia.REGLAS:
		return false
	return (g["entradas"] as Array).all(func(e: Variant) -> bool: return entrada_valida(e))


static func reproducir(cat: Dictionary, partidos: Array, g: Dictionary, liceo: Dictionary = {}, estricto: bool = false) -> CarreraVida:
	## Reconstruye la vida exacta desde semilla + inicio + entradas (null si el guardado no es válido). `partidos`: los mismos ids
	## o fichas de data/coalicion.json con que se creó la vida; `liceo`: data/carrera_liceo.json si la vida empezó en el liceo.
	## `estricto`: null si alguna entrada ya no se puede aplicar (convierte un guardado hecho con los datos de otra versión).
	if not valido(g):
		return null
	var v := CarreraVida.crear(cat, partidos, int(g["semilla"]), g["inicio"], liceo)
	for e in g["entradas"]:
		var r: Dictionary = {}
		match String(e["tipo"]):
			"v_semestre":
				r = v.avanzar_semestre(String(e["foco"]))
			"v_estudiar":
				r = v.estudiar(String(e["carrera"]), String(e["institucion"]), String(e["pago"]))
			"v_trabajo":
				r = v.tomar_trabajo(String(e["id"]))
			"v_afiliar":
				r = v.afiliar(String(e["partido"]))
			"v_decision":
				r = v.decidir(String(e["evento"]), int(e["idx"]))
			"v_postular":
				r = CarreraPolitica.postular(v, String(e["cargo"]))
			"v_campana":
				r = CarreraPolitica.campana(v, String(e["accion"]))
			"v_presidencial":
				r = CarreraPresidencia.ir_a_presidencia(v, String(e["via"]))
			"v_mudarse":
				r = CarreraRed.mudarse(v, String(e["region"]), int(e.get("distrito", 0)))
			"v_renunciar":
				r = CarreraPolitica.renunciar(v)
			"v_primaria":
				r = CarreraPolitica.primaria(v, String(e["cargo"]))
			"v_votar":
				r = CarreraMandato.votar(v, String(e["ley"]), String(e["voto"]))
			"v_comision":
				r = CarreraMandato.elegir_comision(v, String(e["id"]))
			"v_proyecto":
				r = CarreraMandato.elegir_proyecto(v, String(e["id"]))
			"v_nombramiento":
				r = CarreraGobierno.responder(v, String(e["respuesta"]))
			"v_interpelacion":
				r = CarreraGobierno.interpelar(v, String(e["respuesta"]))
			"v_adp":
				r = CarreraAdp.postular(v, String(e["servicio"]))
			"v_empresa":
				r = CarreraPrivado.empresa(v, String(e["accion"]))
			"v_interna":
				r = CarreraPartido.competir(v, String(e["cargo"]))
			"v_fundar":
				r = CarreraPartido.fundar(v, String(e["nombre"]), String(e["sigla"]), String(e["orientacion"]))
			"v_retirarse":
				r = CarreraEpilogo.retirarse(v)
			"v_liceo_inicio":
				r = CarreraLiceo.elegir_tipo(v, String(e["tipo_liceo"]))
			"v_liceo_decision":
				r = CarreraLiceo.decidir(v, String(e["evento"]), int(e["idx"]))
			"v_liceo_respuesta":
				r = CarreraLiceoPaes.responder(v, String(e["pregunta"]), int(e["idx"]))
			"v_liceo_semestre":
				r = CarreraLiceo.cerrar_semestre(v, String(e["foco"]))
			"v_liceo_ceal":
				r = CarreraLiceoPaes.ceal(v, String(e["rol"]), String(e["propuesta"]), String(e["gesto"]))
			"v_paes":
				r = CarreraLiceoPaes.rendir(v, String(e["electiva"]))
			"v_graduar":
				r = CarreraLiceo.graduar(v, int(e["idx"]))
		if estricto and not bool(r.get("ok", false)):
			return null
	return v
