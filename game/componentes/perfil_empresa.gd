class_name PerfilEmpresa
extends RefCounted
## Identidad de cada empresa del Estado para la pantalla (r12, §R12-EMP): nombre corto, emblema, qué hace en palabras simples, dato
## real y año de creación (data/empresas_perfil.json), gerencia con rostro (personajes ficticios, elegidos de forma determinista por
## empresa y perfil), efecto legible de cada perfil de gerente y la historia reciente de la empresa en la partida (registro de acciones
## del motor). Solo presentación: nada de aquí entra en sim/, en el guardado ni en la huella.

const RUTA := "res://data/empresas_perfil.json"

static var _datos: Dictionary = {}


static func datos() -> Dictionary:
	if _datos.is_empty():
		var d: Variant = Datos.leer_json(RUTA)
		_datos = d if d is Dictionary else {"empresas": {}, "sectores": {}, "gerentes": [], "perfiles": {}}
	return _datos


static func de(e: Dictionary) -> Dictionary:
	## {corto, icono, color, que_hace, dato, creada} de la empresa; las creadas en la partida toman lo de su sector.
	var d := datos()
	var p: Dictionary = d["empresas"].get(String(e.get("id", "")), {})
	if not p.is_empty():
		return p
	var s: Dictionary = d["sectores"].get(String(e.get("sector", "")), d["sectores"].get("_otro", {}))
	return {"corto": String(e.get("nombre", "")), "icono": String(s.get("icono", "engranaje")), "color": String(s.get("color", "crema")),
		"que_hace": String(s.get("que_hace", "")), "dato": "", "creada": ""}


static func corto(e: Dictionary) -> String:
	return Idioma.t(String(de(e)["corto"]))


static func emblema(e: Dictionary, lado: float = 56.0) -> EmblemaEmpresa:
	var p := de(e)
	return EmblemaEmpresa.crear(String(p["icono"]), String(p["color"]), lado)


static func gerente(id: String, perfil: String) -> Dictionary:
	## Persona (ficticia) que ocupa o postula a la gerencia de `id` con `perfil` ("" = la de partida): {nombre, fem}.
	var lista: Array = datos()["gerentes"]
	if lista.is_empty():
		return {"nombre": "", "fem": false}
	return lista[absi(("%s|%s" % [id, perfil]).hash()) % lista.size()]


static func perfil(clave: String) -> Dictionary:
	## {titulo, cv} del perfil de gerente.
	return datos()["perfiles"].get(clave, {"titulo": clave, "cv": ""})


static func retrato(id: String, clave: String, escala: int = 3, encuadre: String = "medio") -> PersonajePixel:
	## Rostro de la persona de la gerencia (o del candidato) con su expresión de ánimo según el perfil.
	var g := gerente(id, clave)
	var p := PersonajePixel.new()
	p.name = "Rostro_" + (clave if clave != "" else "partida")
	p.nombre = String(g["nombre"])
	p.rol = "empresas" if clave == "carrera" else ""
	p.pistas = {"retrato": {"fem": bool(g["fem"]), "edad": "adulto" if clave != "tecnico" else "mayor"}}
	p.encuadre = encuadre
	p.escala = escala
	p.animado = false
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func efecto_gerente(motor: MotorTurno, clave: String) -> Array:
	## Consecuencias de nombrar el perfil, legibles: [[texto, bueno]] (rendimiento, capital, escándalo, huelgas).
	var c: Dictionary = motor.catalogo_leyes.get("empresas_estado", {}).get("acciones", {}).get("nombrar", {}).get(clave, {})
	var res: Array = []
	var ef := float(c.get("eficiencia", 0.0))
	if not is_zero_approx(ef):
		res.append([Idioma.t("Rinde %s%d %%") % ["+" if ef > 0.0 else "−", roundi(absf(ef) * 100.0)], ef > 0.0])
	var cap := float(c.get("capital", 0.0))
	if not is_zero_approx(cap):
		res.append([Idioma.t("Capital político %s%s") % ["+" if cap > 0.0 else "−", Tema.dec(absf(cap), 1)], cap > 0.0])
	if float(c.get("escandalo_prob", 0.0)) > 0.0:
		res.append([Idioma.t("Riesgo de escándalo"), false])
	var hf := float(c.get("huelga_factor", 1.0))
	if hf < 1.0:
		res.append([Idioma.t("Huelgas %d %% menos probables") % roundi((1.0 - hf) * 100.0), true])
	return res


static func historia(motor: MotorTurno, id: String, n: int = 6) -> Array[String]:
	## Últimos `n` hechos de la empresa en la partida, del más nuevo al más viejo: «Semana 12 · Aporte de capital».
	var res: Array[String] = []
	var reg: Array = motor.estado.registro_acciones
	var i := reg.size() - 1
	while i >= 0 and res.size() < n:
		var a: Dictionary = reg[i]
		i -= 1
		if String(a.get("tipo", "")) != "empresa" or String(a["detalle"].get("id", "")) != id:
			continue
		var t := texto_hecho(motor, a["detalle"])
		if t != "":
			res.append(Idioma.t("Semana %d · %s") % [int(a["turno"]), t])
	return res


static func texto_hecho(motor: MotorTurno, d: Dictionary) -> String:
	## Frase corta de un hecho de empresa del registro.
	var b := String(d.get("b", ""))
	match String(d.get("accion", "")):
		"potenciar":
			return Idioma.t("Aporte de capital")
		"expandir":
			return Idioma.t("Expansión inaugurada")
		"modernizar":
			return Idioma.t("Modernización en marcha")
		"retiro":
			return Idioma.t("Retiro de utilidades al %s %%") % b
		"tarifa":
			return Idioma.t("Tarifa al alza") if b == "subir" else Idioma.t("Tarifa a la baja")
		"dotacion":
			return Idioma.t("Contrató personal") if b == "mas" else Idioma.t("Recortó personal")
		"nombrar":
			return Idioma.t("Nueva gerencia: %s") % Idioma.t(String(perfil(b)["titulo"])).to_lower()
		"escandalo":
			return Idioma.t("Escándalo en la gerencia")
		"episodio_huelga":
			return Idioma.t("Los sindicatos van a huelga")
		"episodio_escandalo":
			return Idioma.t("La prensa investiga a la gerencia")
		"resuelto":
			return Idioma.t("Respuesta del Gobierno: %s") % Idioma.t(opcion_nombre(motor, b))
		"ignorado":
			return Idioma.t("El conflicto siguió sin respuesta")
		"modelo":
			return Idioma.t("Cambio de modelo de gestión por ley")
		"privatizar":
			return Idioma.t("Venta de acciones por ley")
		"crear":
			return Idioma.t("Creada por ley")
	return ""


static func opcion_nombre(motor: MotorTurno, op: String) -> String:
	## Nombre de una opción de episodio (busca en todos los tipos).
	var tipos: Dictionary = motor.catalogo_leyes.get("empresas_estado", {}).get("episodios", {}).get("tipos", {})
	for t in tipos.values():
		if (t["opciones"] as Dictionary).has(op):
			return String(t["opciones"][op]["nombre"])
	return op


static func regiones(motor: MotorTurno, e: Dictionary) -> String:
	## «Antofagasta, Atacama y O'Higgins», o «Todo el país» si no tiene foco regional.
	var nombres: Array[String] = []
	for r in e.get("regiones", []):
		nombres.append(Idioma.t(Bancadas.nombre_region(motor, String(r))))
	if nombres.is_empty():
		return Idioma.t("Todo el país")
	if nombres.size() == 1:
		return nombres[0]
	return Idioma.t("%s y %s") % [", ".join(nombres.slice(0, nombres.size() - 1)), nombres[-1]]
