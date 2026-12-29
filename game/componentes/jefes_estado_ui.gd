class_name JefesEstadoUI
extends RefCounted
## Cabecera de la vista «Instituciones» (escala de Chile, 15-dic-2026; el dueño: «¿consideraste cuántos alcaldes, instituciones del
## Estado, gobernadores tiene Chile?»): el Estado en cifras reales (regiones, provincias, comunas, municipios, gobernadores, delegados y
## Congreso, contados desde los datos con su fuente) y quién encabeza cada institución hoy: cara de pixel art, cargo, ánimo, relación
## con el gobierno, ficha y lo último que dijo. Lee MotorTurno.mod.autoridades; solo presentación. Los jefes son personajes ficticios.

const ESCALA := 2
const ANIMOS := {"contento": "Conforme con el gobierno", "molesto": "Molesto con el gobierno", "preocupado": "Preocupado",
	"neutral": "Atento, sin compromisos"}
const RASGOS := {"leal": "leal", "ambicioso": "ambicioso", "tecnico": "técnico", "polemico": "polémico", "conciliador": "conciliador", "filtrador": "filtrador"}


static func crear(motor: MotorTurno) -> Control:
	## Columna con las cifras del Estado y los jefes de institución (vacía si el elenco no trae jefes).
	var col := FilasUI.col(6)
	col.name = "JefesEstado"
	var au := motor.mod.autoridades
	var c := au.cifras()
	col.add_child(Tema.etiqueta(Idioma.t("EL ESTADO DE CHILE EN CIFRAS"), 10, Tema.ORO, true))
	for t in lineas_cifras(c):
		var l := Tema.etiqueta(t, 12, Tema.TEXTO)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
	var jefes := au.vista()
	if not jefes.is_empty():
		col.add_child(Tema.etiqueta(Idioma.t("QUIÉN ENCABEZA CADA INSTITUCIÓN"), 10, Tema.ORO, true))
		for j in jefes:
			col.add_child(_fila(j))
	col.add_child(FilasUI.nota(Idioma.t("Cifras: BCN, Servel, Ley 20.990 y Ley 20.840 (consulta 15-dic-2026). Jefes de institución: personajes ficticios")))
	return col


static func lineas_cifras(c: Dictionary) -> PackedStringArray:
	## Tres líneas con las cifras de AutoridadesEstado.cifras().
	return PackedStringArray([
		Idioma.t("%d regiones · %d provincias · %d comunas · %d municipios") % [int(c["regiones"]), int(c["provincias"]), int(c["comunas"]), int(c["municipios"])],
		cuenta_region(c),
		Idioma.t("Sin Congreso en esta época") if bool(c.get("sin_congreso", false)) else (Idioma.t("Congreso: %d diputados y %d senadores, elegidos por región") % [int(c["diputados"]), int(c["senadores"])] if int(c["distritos"]) == 0 else  # Congreso de la época (§FD)
		Idioma.t("Congreso: %d diputados en %d distritos y %d senadores en %d circunscripciones") % [int(c["diputados"]), int(c["distritos"]), int(c["senadores"]), int(c["circunscripciones"])])])


static func cuenta_region(c: Dictionary) -> String:
	## Quién encabeza las regiones en la fecha de la partida (CargoRegional): gobernadores electos hoy; antes, corregidores o
	## intendentes, con quién los ponía: la Corona (hasta la Junta de 1810), un régimen en transición (hasta 1833) o el Presidente.
	var n := String(c.get("cargo_nombra", ""))
	if n == "" and String(c.get("cargo_region", "Gobernador")).begins_with("Gobernador"):
		return Idioma.t("%d gobernadores regionales electos · %d delegados presidenciales regionales y %d provinciales") % [int(c["gobernadores"]), int(c["delegados"]), int(c["delegados_provinciales"])]
	if String(c.get("cargo_region", "")).begins_with("Corregidor"):
		return Idioma.t("%d corregidores que nombra la Corona") % int(c["gobernadores"])
	if n == "corona":
		return Idioma.t("%d intendentes que nombra la Corona") % int(c["gobernadores"])
	if n == "transicion":
		return Idioma.t("%d intendentes (de la Junta de 1810 a la Constitución de 1833)") % int(c["gobernadores"])
	return Idioma.t("%d intendentes que nombra el Presidente") % int(c["gobernadores"])


static func _fila(j: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var cara := PersonajePixel.new()
	cara.id = String(j["id"])
	cara.nombre = String(j["nombre"])
	cara.rol = "ministro"
	cara.pistas = {"alias": String(j["nombre"]), "retrato": j.get("retrato", {})}
	cara.encuadre = "medio"
	cara.escala = ESCALA
	cara.animado = false
	cara.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cara.emocion(String(j["animo"]))
	h.add_child(cara)
	var t := FilasUI.col(1)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(Tema.etiqueta(String(j["nombre"]), 12, Tema.TEXTO, true))
	var lr := Tema.etiqueta(Idioma.t(String(j["rol"])), 11, Tema.TEXTO_SUAVE)
	lr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_child(lr)
	var animo := String(j["animo"])
	t.add_child(Tema.etiqueta(Idioma.t("%s · relación %d de 100") % [Idioma.t(String(ANIMOS.get(animo, animo))), roundi(float(j["relacion"]))], 11,
		Tema.bien() if animo == "contento" else (Tema.mal() if animo in ["molesto", "preocupado"] else Tema.TEXTO_SUAVE)))
	t.add_child(Tema.etiqueta(Idioma.t("Competencia %d · lealtad %d · %s") % [roundi(float(j["competencia"])), roundi(float(j["lealtad"])), Idioma.t(String(RASGOS.get(j["rasgo"], j["rasgo"])))], 11, Tema.TEXTO_SUAVE))
	if String(j["linea"]) != "":
		var ll := Tema.etiqueta("«%s»" % Idioma.t(String(j["linea"])), 11, Tema.TEXTO)
		ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.add_child(ll)
	h.add_child(t)
	var tj := FilasUI.tarjeta(h, FilasUI.HONDO)  # misma tarjeta hundida que las filas de instituciones de abajo
	tj.name = "Jefe_" + String(j["id"])
	return tj
