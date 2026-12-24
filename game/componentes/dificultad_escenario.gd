class_name DificultadEscenario
extends RefCounted
## Dificultad y duración de un escenario para la ficha, la vista previa del editor y las tarjetas de la lista (R2-editor, 23-dic-2026;
## evaluación: «la ficha no dice dificultad ni duración»). Solo presentación: lee el escenario y los datos, no juega.
## - Dificultad MEDIDA: la de data/escenarios/medidas.json, que escribe tests/medir_muestras.gd con bots (los escenarios del juego).
## - Dificultad ESTIMADA (cualquier otro): puntos por lo que trae el escenario. Sin Congreso, −1. Empezando en el gobierno con una bancada
##   fija: +2 si tiene menos del 15 % del Congreso, +1 si menos del 30 %, −1 si la mitad o más. Presión de los eventos propios (la suma de
##   la mejor opción de cada evento que igual resta: aprobación, capital, cohesión y caja suman; el riesgo de ejecución resta): +1 desde
##   −12 y +2 desde −30. Legitimidad (régimen militar): +1. Inflación media de la época sobre 8 %: +1. Con −1 o menos es fácil; 0, normal;
##   1 o 2, difícil; 3 o más, muy difícil. La misma cuenta está en tools/ficha_escenario.py (las fichas deben ser iguales).
## - Duración: semanas del mandato (hemiciclo.duracion_mandato_dias) y las de la etapa previa y la campaña, si se juega desde ahí.

const MEDIDAS := "res://data/escenarios/medidas.json"
const NIVELES := {"facil": "fácil", "normal": "normal", "dificil": "difícil", "muy_dificil": "muy difícil"}
const SUMAN := ["aprobacion", "capital", "cohesion", "fiscal"]
const RESTA := "riesgo_ejecucion"
const PISO_FRAGIL := 15  # % del Congreso bajo el cual la bancada propia es muy chica
const PISO_CHICA := 30
const MAYORIA := 50
const PRESION_ALTA := -30.0
const PRESION := -12.0
const INFLACION_ALTA := 8.0

static var _medidas: Dictionary = {}
static var _gobiernos: Dictionary = {}


static func medidas() -> Dictionary:
	if _medidas.is_empty() and FileAccess.file_exists(MEDIDAS):
		var v: Variant = Datos.leer_json(MEDIDAS)
		_medidas = (v as Dictionary).get("escenarios", {}) if v is Dictionary else {}
		_gobiernos = (v as Dictionary).get("gobiernos", {}) if v is Dictionary else {}
	return _medidas


static func de_gobierno(gid: String) -> String:
	## «dificultad medida: difícil» de un gobierno de las épocas, si medidas.json la trae ("" si no).
	medidas()
	var m: Variant = _gobiernos.get(gid)
	if m is Dictionary and NIVELES.has(str(m.get("nivel", ""))):
		return Idioma.t("dificultad medida: %s") % Idioma.t(String(NIVELES[str(m["nivel"])]))
	return ""


static func puntos(esc: Dictionary, datos: Dictionary) -> int:
	var p := 0
	if esc.get("sin_congreso") == true:
		p -= 1
	elif esc.get("inicio") == "gobierno" and esc.get("bancada_propia") is Dictionary:
		var hc: Dictionary = datos["leyes"]["hemiciclo"]
		var cam: Dictionary = esc["congreso"] if esc.get("congreso") is Dictionary else {"senadores": hc["total_senadores"], "diputados": hc["total_diputados"]}
		var ts := int(cam.get("senadores", 0))
		var td := int(cam.get("diputados", 0))
		var b: Dictionary = esc["bancada_propia"]
		var s := int(b.get("senadores", 0)) * td + int(b.get("diputados", 0)) * ts  # fracción media de las dos cámaras × 2·ts·td, sin decimales
		var den := 2 * ts * td
		if s * 100 < den * PISO_FRAGIL:
			p += 2
		elif s * 100 < den * PISO_CHICA:
			p += 1
		elif s * 100 >= den * MAYORIA:
			p -= 1
	var presion := presion_eventos(esc)
	if presion <= PRESION_ALTA:
		p += 2
	elif presion <= PRESION:
		p += 1
	if esc.get("legitimidad") is Dictionary:
		p += 1
	var eco: Variant = esc.get("economia")
	if eco is Dictionary and eco.get("indicadores") is Dictionary and (eco["indicadores"] as Dictionary).get("inflacion") is Dictionary \
			and float(eco["indicadores"]["inflacion"].get("media", 0.0)) > INFLACION_ALTA:
		p += 1
	return p


static func presion_eventos(esc: Dictionary) -> float:
	var total := 0.0
	for ev in esc.get("eventos", []) if esc.get("eventos") is Array else []:
		if not (ev is Dictionary) or not (ev.get("opciones") is Array) or (ev["opciones"] as Array).is_empty():
			continue
		var mejor := -INF
		for op in ev["opciones"]:
			var v := 0.0
			for ef in (op.get("efectos", []) if op is Dictionary and op.get("efectos") is Array else []):
				if ef is Dictionary and SUMAN.has(str(ef.get("ind", ""))):
					v += float(ef.get("delta", 0.0))
				elif ef is Dictionary and str(ef.get("ind", "")) == RESTA:
					v -= float(ef.get("delta", 0.0))
			mejor = maxf(mejor, v)
		if mejor < 0.0:
			total += mejor
	return total


static func nivel(esc: Dictionary, datos: Dictionary) -> Dictionary:
	## {nivel (clave de NIVELES), medida (bool), aprobacion y leyes (si es medida)}.
	var m: Variant = medidas().get(str(esc.get("id", "")))
	if m is Dictionary and NIVELES.has(str(m.get("nivel", ""))):
		return {"nivel": str(m["nivel"]), "medida": true, "aprobacion": int(m.get("aprobacion", 0)), "leyes": int(m.get("leyes_pct", 0))}
	var p := puntos(esc, datos)
	return {"nivel": "facil" if p <= -1 else ("normal" if p == 0 else ("dificil" if p <= 2 else "muy_dificil")), "medida": false}


static func semanas(_esc: Dictionary, datos: Dictionary) -> Dictionary:
	## {gobierno, campana}: semanas del mandato y de la etapa previa más la campaña (sin segunda vuelta).
	var l: Dictionary = datos["leyes"]
	var h: Dictionary = l["hemiciclo"]
	var dpt := int(h["dias_por_turno"])
	var dias := int(h["duracion_mandato_dias"])
	@warning_ignore("integer_division")
	return {"gobierno": dias / dpt, "campana": int((l.get("etapa_previa", {}) as Dictionary).get("semanas", 0)) + int(h["semanas_campana"])}


static func aprox(sem: int) -> String:
	## «unos 4 años» o «unos 3 meses».
	if sem >= 52:
		var a := int(floor(float(sem) / 52.0 + 0.5))
		return Idioma.t("1 año") if a == 1 else Idioma.t("%d años") % a
	var m := maxi(1, int(floor(float(sem) * 7.0 / 30.0 + 0.5)))
	return Idioma.t("1 mes") if m == 1 else Idioma.t("%d meses") % m


static func linea_dificultad(esc: Dictionary, datos: Dictionary) -> String:
	var n := nivel(esc, datos)
	var nom := Idioma.t(String(NIVELES[n["nivel"]]))
	if bool(n["medida"]):
		return Idioma.t("- Dificultad: %s (medida con bots: aprobación final de %d %% y %d %% de las leyes aprobadas)") % [nom, int(n["aprobacion"]), int(n["leyes"])]
	return Idioma.t("- Dificultad estimada: %s") % nom


static func linea_duracion(esc: Dictionary, datos: Dictionary) -> String:
	var s := semanas(esc, datos)
	return Idioma.t("- Duración: %d semanas de gobierno (%s); desde la campaña, %d semanas antes") % [int(s["gobierno"]), aprox(int(s["gobierno"])), int(s["campana"])]
