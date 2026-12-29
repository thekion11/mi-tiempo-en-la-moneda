class_name CarreraTarjetasVida
extends RefCounted
## Tarjetas de la fase 3 del modo «Carrera desde cero» (§R15c): oferta del gobierno, interpelación, tu trabajo en un ministerio,
## una subsecretaría o un servicio (ADP) y el epílogo de tu vida con sus logros (también en la pantalla de fin de la partida
## presidencial). Solo presentación; los toques llaman a p.hacer(acción).

const GOBIERNO := ["ministro", "subsecretario", "jefe_servicio"]


static func oferta(p: PantallaCarrera) -> Array:
	var v := p.vida
	var of: Dictionary = v.st["oferta"]
	var pres := CarreraGobierno.presidente_de(v, int(of["k"]))
	var cargo := CarreraHistoria3.cargo_gobierno(v, String(of["cargo"]), String(of["cartera"]))
	var hijos: Array = [CarreraTarjetas.titular("telefono", Idioma.t("Llamada de La Moneda"), CarreraTextos.tr_f("Te llama %s desde La Moneda", [String(pres["nombre"])]), Tema.ORO, CarreraCabecera.marco(CarreraCabecera.rostro(String(pres["nombre"]), 58, 2, "cara"), true))]
	hijos.append(Tema.etiqueta(CarreraTextos.tr_f("Te ofrece ser %s. Lo nombra y lo remueve a su voluntad (art. 32 n.º 7 de la Constitución).", [cargo]), 13, Tema.TEXTO))
	var deja: PackedStringArray = []
	if String(v.st["cargo"]) != "" and String(v.st["cargo"]) != "subsecretario":
		deja.append(CarreraTextos.tr_f("tu cargo de %s", [CarreraTextos.nombre_cargo(v, String(v.st["cargo"])).to_lower()]))
	if String(v.st["trabajo"]) != "":
		deja.append(Idioma.t("tu trabajo"))
	if not deja.is_empty():
		hijos.append(Tema.etiqueta(CarreraTextos.tr_f("Es de dedicación exclusiva: dejas %s.", [Idioma.t(" y ").join(deja)]), 12, Tema.CREMA))
	var a := CarreraHojas.fila([[Idioma.t("Aceptar"), 15, Tema.ORO, true]], true, p.hacer.bind(func() -> Dictionary: return CarreraGobierno.responder(v, "aceptar")), 56.0, "si", v.cat["gobierno"]["aceptar"])
	a.name = "Oferta_aceptar"
	var milita := String(v.st["partido"]) != ""
	var r := CarreraHojas.fila([[Idioma.t("Rechazar"), 15, Tema.TEXTO, true], ["" if milita else Idioma.t("Sigues tu camino."), 11, Tema.TEXTO_SUAVE]], true, p.hacer.bind(func() -> Dictionary: return CarreraGobierno.responder(v, "rechazar")), 56.0, "no", v.cat["gobierno"]["rechazar"] if milita else {})
	r.name = "Oferta_rechazar"
	hijos.append_array([a, r, FilasUI.nota(Idioma.t("Presidente y gobierno ficticios. Cargos e instituciones, reales."))])
	return hijos


static func moneda(p: PantallaCarrera) -> Array:
	## §R23: después de La Moneda, quién gobierna, la dieta de expresidente y cuánto falta para cada inscripción.
	var v := p.vida
	var mo: Dictionary = v.st[CarreraMoneda.CLAVE]
	var hijos: Array = [Tema.etiqueta(Idioma.t("Después de La Moneda"), 17, Tema.ORO, true)]
	hijos.append(Tema.etiqueta(Idioma.t("Expresidente de la República") if bool(mo["completo"]) else Idioma.t("Presidente por un tiempo"), 13, Tema.CREMA))
	var pres := CarreraGobierno.presidente(v)
	var mio := String(pres["bloque"]) == String(mo.get("sector", ""))
	var gob := _linea(CarreraTextos.tr_f("Gobierna tu sector: %s." if mio else "Gobierna el otro sector: %s.", [String(pres["nombre"])]), Tema.TEXTO)
	gob.name = "Gobierna"
	hijos.append(gob)
	var dieta := Label.new()
	if String(mo.get("dieta", "")) == "":
		dieta = _linea(Idioma.t("Tu gobierno no llegó al final: no hay dieta de expresidente."), Tema.TEXTO_SUAVE)
	elif CarreraMoneda.suspendida(v):
		dieta = _linea(Idioma.t("Tu dieta de expresidente está suspendida mientras ejerzas un cargo pagado con fondos públicos. La docencia no la suspende."), Tema.CREMA)
	else:
		dieta = _linea(CarreraTextos.tr_f("Recibes la dieta de expresidente: %s por semestre. Se suspende si asumes un cargo pagado con fondos públicos, salvo la docencia.", [CarreraTextos.plata(CarreraMoneda.dieta(v))]), Tema.TEXTO)
	dieta.name = "Dieta"
	hijos.append(dieta)
	var px := CarreraMoneda.proximas(v)
	for par in [["municipal", "Municipales y regionales: inscripción %s."], ["presidencial", "Congreso o La Moneda: inscripción %s."]]:
		var n := int(px[par[0]])
		var cuando := Idioma.t("este semestre") if n == 0 else (Idioma.t("el próximo semestre") if n == 1 else CarreraTextos.tr_f("en %d semestres", [n]))
		var l := _linea(CarreraTextos.tr_f(String(par[1]), [cuando]), Tema.TEXTO_SUAVE)
		l.name = "Espera_" + String(par[0])
		hijos.append(l)
	hijos.append(_linea(Idioma.t("Ministerios y Alta Dirección Pública: desde ya, si te llaman o concursas."), Tema.TEXTO_SUAVE))
	return hijos


static func _linea(t: String, color: Color) -> Label:
	var l := Tema.etiqueta(t, 12, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func interpelacion(p: PantallaCarrera) -> Array:
	var v := p.vida
	var hijos: Array = [CarreraTarjetas.titular("voz", Idioma.t("Te citan a la sala"), Idioma.t("Interpelación en la Cámara"), Tema.BAJA_TEXTO)]
	hijos.append(Tema.etiqueta(CarreraTextos.tr_f("Un tercio de los diputados te cita a la sala a responder por el Ministerio de %s (art. 52 n.º 1 letra b de la Constitución).", [CarreraHistoria3.cartera(v, String(v.st["interpelacion"]))]), 13, Tema.TEXTO))
	var ops: Dictionary = v.cat["gobierno"]["interpelacion"]["opciones"]
	for k in ops:
		var b := CarreraHojas.fila([[Idioma.t(String(ops[k]["nombre"])), 14, Tema.TEXTO, true], [Idioma.t(String(ops[k]["texto"])), 11, Tema.TEXTO_SUAVE]], true, p.hacer.bind(func() -> Dictionary: return CarreraGobierno.interpelar(v, String(k))), 56.0, "microfono")
		b.name = "Interpelacion_%s" % k
		hijos.append(b)
	return hijos


static func mandato(p: PantallaCarrera) -> Array:
	## Tu trabajo en el gobierno: respaldo del Presidente y agenda del ministerio, o el convenio de desempeño del servicio.
	var v := p.vida
	var m: Dictionary = v.st["mandato"]
	var hijos: Array = []
	if String(v.st["cargo"]) == "jefe_servicio":
		hijos.append(FilasUI.titulo(CarreraTextos.tr_f("Diriges %s", [CarreraHistoria3.servicio(v, String(m["servicio"]))])))
		hijos.append_array(CarreraTarjetas.progreso(v, "convenio", CarreraTextos.tr_f("Convenio de desempeño: %d de 100. Para que te renueven necesitas %d al terminar tu periodo.", [roundi(float(m["cumplimiento"])), roundi(float(v.cat["adp"]["convenio"]["minimo_renovar"]))]), float(m["cumplimiento"]), 100.0, Tema.color_aprobacion(float(m["cumplimiento"]))))
		return hijos
	var pres := CarreraGobierno.presidente_de(v, int(m["k"]))
	hijos.append(FilasUI.titulo(CarreraTextos.tr_f("Eres %s", [CarreraHistoria3.cargo_gobierno(v, String(v.st["cargo"]), String(m["cartera"]))])))
	hijos.append_array(CarreraTarjetas.progreso(v, "respaldo", CarreraTextos.tr_f("Confianza de La Moneda (%s): %d. Si baja de %d te pueden pedir la renuncia.", [String(pres["nombre"]), roundi(float(m["respaldo"])), roundi(float(v.cat["gobierno"]["salida"]["umbral_respaldo"]))]), float(m["respaldo"]), 100.0, Tema.color_aprobacion(float(m["respaldo"]))))
	var meta := float(v.cat["gobierno"]["agenda"]["meta"])
	hijos.append_array(CarreraTarjetas.progreso(v, "agenda", CarreraTextos.tr_f("Proyecto de ley del ministerio: %d de %d.", [roundi(float(m["agenda"])), roundi(meta)]), float(m["agenda"]), meta, Tema.ORO))
	hijos.append(Tema.etiqueta(CarreraTextos.tr_f("Aprobación del gobierno: %d %%.", [roundi(CarreraGobierno.aprobacion(v))]), 12, Tema.TEXTO_SUAVE))
	return hijos


static func registrar_logros(vida: Dictionary, cat: Dictionary) -> Array:
	## Guarda en la colección los logros de la vida que cumple el resumen; devuelve los que son nuevos.
	return Coleccion.registrar("", CarreraEpilogo.logros(vida, cat))["logros"]


static func epilogo(vida: Dictionary, cat: Dictionary, nuevos: Array) -> Array:
	## Epílogo de la vida: destino, resumen breve y logros (marca los `nuevos` en la colección).
	var d := CarreraEpilogo.destino(vida, cat)
	var ids := CarreraEpilogo.logros(vida, cat)
	var hijos: Array = [Tema.etiqueta(Idioma.t("EPÍLOGO DE TU VIDA"), 10, Tema.ORO, true)]
	hijos.append(Tema.etiqueta(Idioma.t(String(d.get("titulo", ""))), 18, Tema.TEXTO, true))
	var texto := Idioma.t(String(d.get("texto", "")))
	if String(d.get("id", "")) == "expresidente" and bool(vida.get("desde_liceo", false)):  # §R24: no empezaste a los 18 sin nada
		texto = CarreraLiceoUI.tx("epilogo.expresidente")
	hijos.append(Tema.etiqueta(texto, 13, Tema.CREMA))
	hijos.append(Tema.etiqueta(CarreraTextos.tr_f("Logros de tu vida: %d de %d.", [ids.size(), (cat["logros"] as Array).size()]), 13, Tema.ORO, true))
	var fichas := HFlowContainer.new()
	fichas.name = "Logros"
	fichas.add_theme_constant_override("h_separation", 6)
	fichas.add_theme_constant_override("v_separation", 6)
	for l in cat["logros"]:
		if ids.has(String(l["id"])):
			var es_nuevo := nuevos.has(String(l["id"]))
			fichas.add_child(CarreraFila.ficha(Idioma.t(String(l["nombre"])) + (" (" + Idioma.t("nuevo") + ")" if es_nuevo else ""), Tema.ORO if es_nuevo else Tema.CREMA, "reputacion"))
	if fichas.get_child_count() > 0:
		hijos.append(fichas)
	else:
		fichas.free()
	hijos.append(FilasUI.nota(Idioma.t("Los logros de tu vida quedan en tu colección (menú › Finales y logros).")))
	return hijos


static func seccion_fin(partido: Dictionary, cat: Dictionary, etapa: String, registrar: bool) -> Control:
	## Para la pantalla de fin de la partida presidencial que empezó en el modo carrera: el epílogo con el final del gobierno (null si
	## no); `registrar` es falso en las partidas con trucos (no suman a la colección).
	var vida: Dictionary = partido.get("vida", {})
	if vida.is_empty() or not vida.has("cargos") or cat.is_empty():
		return null
	var col := FilasUI.col(6)
	col.name = "EpilogoVida"
	var r := CarreraEpilogo.con_gobierno(vida, etapa)
	for h in epilogo(r, cat, registrar_logros(r, cat) if registrar else []):
		col.add_child(h)
	return FilasUI.tarjeta(CarreraHojas._margen(col), Tema.PANEL, Tema.ORO)


static func herencia(v: CarreraVida, leyes: Dictionary) -> Array:
	## Lo que te llevas a La Moneda además de los bonos, al inscribir la candidatura presidencial: los puntos de habilidad por tus estudios y
	## tu trayectoria (si hay) y quién te esperará de noche (CarreraFamilia.herencia).
	var out: Array = []
	var n := CarreraHerencia.puntos_habilidad(v, leyes)
	if n > 0:
		var p := CarreraTarjetas.linea("estudios", CarreraTextos.tr_f("Por tus estudios y tu trayectoria: %s.", [Tema.cuantos(n, "punto de habilidad", "puntos de habilidad")]), 13, Tema.ORO)
		p.name = "PuntosCarrera"
		out.append(p)
	var roles: Dictionary = CarreraFamilia.herencia(v)["roles"]
	var nombres: Array = NocheFamilia.ORDEN.filter(func(r: String) -> bool: return roles.has(r)).map(func(r: String) -> String: return String(roles[r]["nombre"]))
	if not nombres.is_empty():
		var g := CarreraTarjetas.linea("personas", CarreraTextos.tr_f("Tu gente en La Moneda, de noche: %s.", [", ".join(nombres)]))
		g.name = "GenteMoneda"
		out.append(g)
	return out
