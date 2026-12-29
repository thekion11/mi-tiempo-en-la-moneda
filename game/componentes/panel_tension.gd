class_name PanelTension
extends PanelRespuesta
## Un acuerdo comercial en tensión, suspendido o que quieres dejar (registro de pendientes n.º 38; dueño, 29-dic-2026: «esas 68 tambien
## agregalas»): cómo está, qué regiones lo sienten y tus respuestas en cartas. Solo presentación: todo lo decide SuspensionAcuerdos.

const DEJAR := {"id": "dejar", "texto": "Dejar el acuerdo"}
const REGIONES_A_LA_VISTA := 4
const CON_THE := ["United ", "Netherlands", "Philippines", "Bahamas", "Maldives", "Gambia", "Islands", "Republic", "Congo", "Comoros"]  # nombres que en inglés llevan artículo

var _id := ""
var _dejar := false


static func _en_frase(p: Dictionary) -> String:
	## El país dentro de una frase: en español, su nombre oficial (§EF punto 9); en inglés, el corto, con «the» si lo lleva.
	var corto := Idioma.t(String(p.get("nombre", "")))
	if not Idioma.ingles():
		return String(p.get("nombre_oficial", corto))
	return "the " + corto if CON_THE.any(func(c: String) -> bool: return corto.contains(c)) else corto


static func crear(p_motor: MotorTurno, id: String, dejar: bool, p_al_cambio: Callable) -> PanelTension:
	var p := PanelTension.new()
	p._id = id
	p._dejar = dejar
	p._preparar("PanelTension", p_motor, p_al_cambio)
	return p


static func boton(motor: MotorTurno, id: String, avisar: Callable) -> Button:
	## «Responder» en oro si hay una tensión o una suspensión; si no, «Dejar el acuerdo». null si hoy no se puede.
	var ac := motor.mod.acuerdos
	var dejar := SuspensionAcuerdos.situacion(ac, id).is_empty()
	if motor.estado.etapa != "gobierno" or SuspensionAcuerdos.cfg(ac).is_empty() or (dejar and not bool(SuspensionAcuerdos.verificar(ac, "dejar", id)["ok"])):
		return null
	var b := Tema.boton_secundario("Dejar el acuerdo", Tema.CREMA, 44) if dejar else Tema.boton("Responder", Tema.ORO, Tema.TINTA, 13, 44)
	b.name = ("Dejar_" if dejar else "Responder_") + id
	b.pressed.connect(func() -> void: PanelRetiro._sobre(b).add_child(crear(motor, id, dejar, avisar)))
	return b


static func estado_corto(motor: MotorTurno, id: String) -> String:
	## Cómo está el acuerdo en una línea; vacío si está normal.
	var ac := motor.mod.acuerdos
	var s := SuspensionAcuerdos.situacion(ac, id)
	if s.is_empty():
		return ""
	if String(s["f"]) == "suspendido":
		return Idioma.t("Lo dejaste tú: hoy no rige.") if bool(s["propia"]) else Idioma.t("Suspendido desde la semana %d.") % int(s["t"])
	var baja := SuspensionAcuerdos.caida(ac, id)
	var falta := ceili(baja - float(SuspensionAcuerdos.cfg(ac)["caida_vuelve"]))
	if falta <= 0:
		return Idioma.t("La relación ya mejoró lo suficiente: el acuerdo se salva en unas semanas.")
	return Idioma.t("La relación está %d puntos bajo lo normal: lo suspenden en %s si no sube %d o más.") % [roundi(baja), Tema.cuantos(quedan(motor, id), "semana", "semanas"), falta]


static func quedan(motor: MotorTurno, id: String) -> int:
	var ac := motor.mod.acuerdos
	return maxi(1, int(SuspensionAcuerdos.situacion(ac, id)["t"]) + int(SuspensionAcuerdos.cfg(ac)["aviso_semanas"]) - motor.eventos.semana_abs())


static func nombres(motor: MotorTurno, ids: Array) -> String:
	## «Arica, Tarapacá, Antofagasta, Atacama y 11 más».
	var n: Array[String] = []
	for r in motor.regiones.catalogo:
		if ids.has(String(r["id"])):
			n.append(NombreRegion.corto(String(r["nombre"])))
	if n.size() <= REGIONES_A_LA_VISTA:
		return ", ".join(n)
	return Idioma.t("%s y %d más") % [", ".join(n.slice(0, REGIONES_A_LA_VISTA)), n.size() - REGIONES_A_LA_VISTA]


static func linea_regiones(motor: MotorTurno, id: String) -> String:
	## Quiénes venden más con el acuerdo y quiénes compiten con esos países.
	var n: Array[String] = []
	if not SuspensionAcuerdos.activa(motor.mod.acuerdos):
		return ""
	var rs := SuspensionAcuerdos.regiones_de(motor.mod.acuerdos, id)
	if not (rs["gana"] as Array).is_empty():
		n.append(Idioma.t("Ganan con él: %s.") % nombres(motor, rs["gana"]))
	if not (rs["cede"] as Array).is_empty():
		n.append(Idioma.t("Compiten con sus productos: %s.") % nombres(motor, rs["cede"]))
	return " ".join(n)


static func linea(motor: MotorTurno) -> Dictionary:
	## Para la asistente de la semana: el acuerdo que está por suspenderse; {} si no hay.
	var ac := motor.mod.acuerdos
	if motor.estado.etapa != "gobierno":
		return {}
	for id in ac._st().get("sus", {}):
		if String(SuspensionAcuerdos.situacion(ac, String(id))["f"]) == "aviso":
			return Elenco.linea("jefe_gabinete", Idioma.t("El acuerdo «%s» está en tensión: lo suspenden en %s. Responde en Mundo › Acuerdos.") % [Idioma.t(String(ac.acuerdo(String(id))["nombre"])),
					Tema.cuantos(quedan(motor, String(id)), "semana", "semanas")])
	return {}


# ---------------------------------------------------------------- la hoja
func _abierto() -> Dictionary:
	var ac := motor.mod.acuerdos
	var s := SuspensionAcuerdos.situacion(ac, _id)
	if _dejar != s.is_empty() or ac.acuerdo(_id).is_empty():
		return {}
	var texto := "{quien}: «Así no podemos seguir». Amenaza con suspender el acuerdo."
	if _dejar and (SuspensionAcuerdos.regiones_de(ac, _id)["cede"] as Array).is_empty():
		texto = "Puedes retirar a Chile de este acuerdo. Lo sienten las regiones que ganan con él."
	elif _dejar:
		texto = "Puedes retirar a Chile de este acuerdo. Lo aplauden donde compiten con esos productos y lo sienten las regiones que ganan con él."
	elif String(s["f"]) == "suspendido":
		texto = "Lo dejaste tú: solo vuelve si les envías una delegación o cedes en algo." if bool(s["propia"]) else "El acuerdo no rige. Si la relación mejora, vuelve."
	return {"id": _id, "datos": {"titulo": String(ac.acuerdo(_id)["nombre"]), "texto": texto, "opciones": [DEJAR] if _dejar else SuspensionAcuerdos.opciones(ac, _id)}}


func _antetitulo() -> String:
	if _dejar:
		return Idioma.t("DEJAR UN ACUERDO COMERCIAL")
	return Idioma.t("ACUERDO SUSPENDIDO") if SuspensionAcuerdos.suspendido(motor.mod.acuerdos, _id) else Idioma.t("ACUERDO EN TENSIÓN")


func _ayuda_antetitulo() -> String:
	return ""


func _marcas() -> Dictionary:
	var socios: Array = motor.mod.acuerdos.acuerdo(_id)["socios"]
	var q := _en_frase(motor.mod.mundo.pais(String(socios[0]))) if socios.size() == 1 else Idioma.t("El grupo de países socios")
	return {"quien": q.left(1).to_upper() + q.substr(1)}  # abre la frase: «The United States: …»


func _escena() -> Control:
	return ArteAcuerdo.escena(SuspensionAcuerdos.suspendido(motor.mod.acuerdos, _id))


func _golpe_en_palabras() -> String:
	var ac := motor.mod.acuerdos
	var rs := SuspensionAcuerdos.regiones_de(ac, _id)
	return "" if (rs["gana"] as Array).is_empty() else Idioma.t("Si se cae, pierdes %s de aprobación en %s.") % [Tema.dec(SuspensionAcuerdos.golpe(ac, _id)), nombres(motor, rs["gana"])]


func _estado_hoy() -> String:
	var corto := estado_corto(motor, _id)
	return corto if SuspensionAcuerdos.suspendido(motor.mod.acuerdos, _id) else (corto + " " + _golpe_en_palabras()).strip_edges()


func _prever(k: int) -> Dictionary:
	var ac := motor.mod.acuerdos
	if not _dejar:
		return SuspensionAcuerdos.prever(ac, _id, String(_dia["datos"]["opciones"][k]["id"]))
	return SuspensionAcuerdos.prever_dejar(ac, _id)


func _nota(p: Dictionary) -> String:
	var n: Array[String] = []
	if int(p["movimientos"]) > 0:
		n.append(Idioma.t("Usa %s.") % Tema.cuantos(int(p["movimientos"]), "movimiento", "movimientos"))
	if float(p["capital"]) > 0.0:
		n.append(Idioma.t("Cuesta %s de capital.") % Tema.dec(float(p["capital"])))
	n.append_array(_efectos(p))
	if not bool(p["suspende"]):
		n.append((Idioma.t("Con eso basta: el acuerdo vuelve a regir.") if bool(p["estaba"]) else Idioma.t("Con eso basta: el acuerdo sigue.")) if bool(p["vuelve"]) else (Idioma.t("Ayuda, pero todavía no basta.") if roundi(float(p["relacion"])) > 0 else Idioma.t("La relación está tan mal que esto todavía no la mueve.")))
	if String(p["razon"]) != "":
		n.append(Razones.texto({"razon": p["razon"], "semanas": p["semanas"]}))
	return " ".join(n)


func _efectos(p: Dictionary) -> Array[String]:
	var n: Array[String] = [Idioma.t("Relación sin cambio.") if roundi(float(p["relacion"])) == 0 else Idioma.t("Relación %s.") % Tema.dec_signo(float(p["relacion"]), 0)]
	if float(p["aprobacion"]) != 0.0:
		n.append(Idioma.t("Aprobación %s.") % Tema.dec_signo(float(p["aprobacion"]), 1))
	if bool(p["ya_aplaudido"]):
		n.append(Idioma.t("Ya te aplaudieron este año por plantarte: esta vez no suma."))
	var cede: Array = p["regiones"]["cede"]
	if float(p["cede"]) != 0.0 and not cede.is_empty():
		n.append(Idioma.t("%s de aprobación donde compiten con ellos: %s.") % [Tema.dec_signo(float(p["cede"]), 1), nombres(motor, cede)])
	if bool(p["suspende"]):
		if not (p["regiones"]["gana"] as Array).is_empty():
			n.append(Idioma.t("El acuerdo se cae: %s de aprobación en %s.") % [Tema.dec_signo(-float(p["golpe"]), 1), nombres(motor, p["regiones"]["gana"])])
		if not cede.is_empty():
			n.append(Idioma.t("Sube %s en %s.") % [Tema.dec(float(p["sube"])), nombres(motor, cede)])
		if float(p["inversion_anual"]) >= 0.05:
			n.append(Idioma.t("Cada año sin él, la inversión pierde cerca de %s, y algo el crecimiento y las exportaciones.") % Tema.dec(float(p["inversion_anual"])))
		if bool(p["negociaba"]):
			n.append(Idioma.t("El capítulo que negociabas se cae con él."))
	if not (p["arrastra"] as Array).is_empty():
		n.append(Idioma.t("También pone en tensión estos acuerdos: %s.") % _nombres_acuerdos(p["arrastra"]))
	if not (p["levanta"] as Array).is_empty():
		n.append(Idioma.t("También vuelve a la normalidad: %s.") % _nombres_acuerdos(p["levanta"]))
	return n


func _nombres_acuerdos(ids: Array) -> String:
	## «Acuerdo con Japón, Acuerdo con Canadá y 7 más».
	var n: Array = ids.slice(0, REGIONES_A_LA_VISTA).map(func(x: String) -> String: return Idioma.t(String(motor.mod.acuerdos.acuerdo(x)["nombre"])))
	return ", ".join(n) if ids.size() <= REGIONES_A_LA_VISTA else Idioma.t("%s y %d más") % [", ".join(n), ids.size() - REGIONES_A_LA_VISTA]


func _dibujo(k: int) -> Callable:
	return ArteAcuerdo.dibujar.bind(String(_dia["datos"]["opciones"][k]["id"]))


func _fichas(p: Dictionary) -> Array:
	var f := []
	if int(p["movimientos"]) > 0:
		f.append([Tema.cuantos(int(p["movimientos"]), "movimiento", "movimientos"), 0])
	if float(p["capital"]) > 0.0:
		f.append([Idioma.t("Capital −%s") % Tema.dec(float(p["capital"])), -1])
	f.append([Idioma.t("Relación igual") if roundi(float(p["relacion"])) == 0 else Idioma.t("Relación %s") % Tema.dec_signo(float(p["relacion"]), 0), signi(roundi(float(p["relacion"])))])
	if float(p["aprobacion"]) != 0.0:
		f.append([Idioma.t("Aprob. %s") % Tema.dec_signo(float(p["aprobacion"]), 1), 1 if float(p["aprobacion"]) > 0.0 else -1])
	if bool(p["suspende"]):
		f.append([Idioma.t("Se suspende"), -1])
	return f


func _si_no_respondes() -> String:
	if _dejar:
		return Idioma.t("Si no, todo sigue igual.")
	return Idioma.t("Si no, sigue suspendido.") if SuspensionAcuerdos.suspendido(motor.mod.acuerdos, _id) else Idioma.t("Si no respondes y nada mejora, lo suspenden.")


func _responder(k: int) -> Dictionary:
	var previsto := _prever(k)
	var r := SuspensionAcuerdos.hacer(motor.mod.acuerdos, "dejar" if _dejar else "responder", _id, "" if _dejar else String(_dia["datos"]["opciones"][k]["id"]))
	if _dejar and bool(r["ok"]):
		r = previsto.merged({"ok": true, "texto": "Chile dejó el acuerdo. Si cambias de idea, una delegación puede reabrirlo."}, true)
	return r


func _como_salio() -> Array:
	if bool(_res["suspende"]):
		return [Idioma.t("Acuerdo suspendido"), Tema.mal()]
	return [Idioma.t("Acuerdo a salvo"), Tema.bien()] if bool(_res["vuelve"]) else [Idioma.t("Falta un poco"), Tema.ORO]


func _lo_que_movio() -> Array[String]:
	return _efectos(_res)


func _consejo() -> String:
	if _dejar:
		return ""
	if bool(_res["suspende"]):
		return Idioma.t("Vuelve si mejoras la relación: visitas, cartas de política exterior o una delegación.")
	if bool(_res["vuelve"]):
		return Idioma.t("Las regiones que ganan con el acuerdo respiran tranquilas.")
	return Idioma.t("Puedes responder otra vez en %s.") % Tema.cuantos(int(SuspensionAcuerdos.cfg(motor.mod.acuerdos)["espera_respuesta"]), "semana", "semanas")
