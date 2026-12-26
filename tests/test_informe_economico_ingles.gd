extends SceneTree
## Informe económico en inglés (24-dic-2026): con el juego en inglés, el informe trimestral y su aviso no dejan texto en español.
## El comunicado del aviso se arma con frases de data/leyes.json (tasa, inflación y la advertencia) y se traduce frase por frase; el
## estado de la inflación, la ayuda del pie y la fuente del gráfico por sector pasan por Idioma.t. Los nombres de instituciones de las
## fuentes quedan en su idioma (son nombres propios); el nexo «con datos de» se traduce.

const MARCAS := ["de", "del", "que", "por", "para", "con", "una", "las", "los", "es", "y", "se", "su", "sus", "al", "la", "el", "en",
	"tasa", "inflación", "meta", "sube", "baja", "mantiene", "consejo", "toca", "cifras", "fuente", "dato", "datos", "rango"]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO INFORME INGLÉS: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _espanol(t: String) -> Array[String]:
	var r: Array[String] = []
	var limpio := ""
	for i in t.length():
		var c := t[i]
		limpio += c if (c.to_lower() != c.to_upper()) else " "
	for w in limpio.split(" ", false):
		if MARCAS.has(w.to_lower()) and not r.has(w):
			r.append(w)
	return r


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var m := AyudaV2.gobierno(datos, 7, [])
	for i in 30:
		m.terminar_turno()
	var antes := m.estado.calcular_huella()
	Idioma.aplicar("en")
	var inf := m.economia.informe()
	var nodo := InformeEconomico.crear(inf)
	for l: Label in nodo.find_children("*", "Label", true, false):
		var t := l.text
		if t.begins_with("Source: "):  # nombres de instituciones: solo el nexo debe ir en inglés
			_check(not t.contains("con datos") and not t.contains("dato al"), "fuente sin traducir: %s" % t)
			continue
		var es := _espanol(t)
		_check(es.is_empty(), "texto en español %s: %s" % [es, t])
	nodo.free()
	# Todas las combinaciones del comunicado (tasa × inflación) más la advertencia.
	var cfg: Dictionary = datos["leyes"]["economia"]
	for d: String in cfg["comunicados"]["tasa"]:
		for k: String in cfg["comunicados"]["inflacion"]:
			var desc := "%s %s %s" % [String(cfg["comunicados"]["tasa"][d]), String(cfg["comunicados"]["inflacion"][k]), String(cfg["texto_ilustrativo"])]
			var t := TextosEvento.descripcion({"id": "eco_informe", "titulo": "", "descripcion": desc})
			var es := _espanol(t)
			_check(es.is_empty(), "comunicado %s/%s en español %s: %s" % [d, k, es, t])
	for k: String in cfg["textos_estado"]:
		_check(Idioma.t(String(cfg["textos_estado"][k])) != String(cfg["textos_estado"][k]), "estado %s sin traducir" % k)
	# Sin la traducción entera, una frase sola o el español no cambian.
	_check(TextosEvento.descripcion({"descripcion": "Texto sin traducción alguna"}) == "Texto sin traducción alguna", "texto sin frases queda igual")
	Idioma.aplicar("es")
	var desc_es := "%s %s" % [String(cfg["comunicados"]["tasa"]["sube"]), String(cfg["texto_ilustrativo"])]
	_check(TextosEvento.descripcion({"descripcion": desc_es}) == desc_es, "en español el comunicado no cambia")
	_check(m.estado.calcular_huella() == antes, "mirar el informe no cambia la partida")
	print("test_informe_economico_ingles: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
