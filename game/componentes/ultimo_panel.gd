class_name UltimoPanel
extends RefCounted
## Mejora #20 de docs/MEJORAS_PRUEBA_03DIC.md: recordar el último panel abierto entre sesiones. La pantalla del día anota
## qué pestaña está abierta (Mapa, Comité, Congreso, Gabinete o Nación), con la pestaña interna de Gabinete y la vista de
## Nación, en user://preferencias.json (Tutorial.ruta), una entrada por ranura de guardado. Al continuar la partida desde el
## menú, el día vuelve a abrirse ahí. Solo presentación: no toca la partida, el guardado ni la huella. Se escribe solo
## cuando cambia (no por cuadro ni por semana).

const PREF := "ultimo_panel"
const PANELES := ["mapa", "comite", "congreso", "gabinete", "nacion"]
const VISTAS_NACION := 5  # Chile, Continente, Redes, Campaña, Mundo (PanelNacionCompleto.VISTAS)

static var _escrito: Dictionary = {}  # lo último escrito por archivo y ranura: no se vuelve a escribir lo mismo


static func olvidar() -> void:
	## Pruebas: olvida lo escrito en memoria (tras borrar el archivo de preferencias).
	_escrito.clear()


static func _actual() -> Dictionary:
	var p: Variant = Tutorial.prefs().get(PREF, {})
	var por_ranura: Dictionary = p if p is Dictionary else {}
	var r: Variant = por_ranura.get(str(Ajustes.ranura), {})
	return r if r is Dictionary else {}


static func _escribir(reg: Dictionary) -> void:
	var clave := str(Ajustes.ranura)
	var memo := Tutorial.ruta + "#" + clave
	if _escrito.get(memo, {}) == reg:
		return
	var d := Tutorial.prefs()
	var p: Variant = d.get(PREF, {})
	var por_ranura: Dictionary = p if p is Dictionary else {}
	if por_ranura.get(clave, {}) != reg:
		por_ranura[clave] = reg
		d[PREF] = por_ranura
		Tutorial.escribir(d)
	_escrito[memo] = reg.duplicate()


static func recordar(panel: String, vista: int = 0) -> void:
	## La pestaña que acaba de abrir la pantalla del día; en Gabinete, también su pestaña interna (PanelGestion.pestana).
	if not PANELES.has(panel):
		return
	var reg := {"panel": panel}
	if panel == "gabinete":
		reg["pestana"] = PanelGestion.pestana
	elif panel == "nacion":
		reg["vista"] = clampi(vista, 0, VISTAS_NACION - 1)
	_escribir(reg)


static func anotar_vista(vista: int) -> void:
	## Nación cambió de vista (Chile, Continente…): se anota si Nación es el panel recordado.
	var reg := _actual().duplicate()
	if String(reg.get("panel", "")) == "nacion":
		reg["vista"] = clampi(vista, 0, VISTAS_NACION - 1)
		_escribir(reg)


static func anotar_pestana(pestana: String) -> void:
	## Gabinete cambió de pestaña interna (Equipo, Coalición…): se anota si Gabinete es el panel recordado.
	var reg := _actual().duplicate()
	if String(reg.get("panel", "")) == "gabinete":
		reg["pestana"] = pestana
		_escribir(reg)


static func leer() -> Dictionary:
	## {panel, pestana?, vista?} de la ranura activa, validado; {} si no hay nada que reabrir.
	var reg := _actual()
	var panel := String(reg.get("panel", ""))
	if not PANELES.has(panel) or panel == "mapa":
		return {}
	var r := {"panel": panel}
	if panel == "gabinete" and PanelGestion.TABS.any(func(t: Array) -> bool: return String(t[0]) == String(reg.get("pestana", ""))):
		r["pestana"] = String(reg["pestana"])
	if panel == "nacion" and (reg.get("vista", 0) is float or reg.get("vista", 0) is int):
		r["vista"] = clampi(int(reg.get("vista", 0)), 0, VISTAS_NACION - 1)
	return r


static func reabrir(dia: PantallaDia) -> bool:
	## Al continuar la partida: abre el último panel recordado. PanelGestion y PanelNacionCompleto vuelven a su pestaña o
	## vista si sigue disponible (si no, eligen la primera, como siempre). Devuelve si abrió alguno.
	var r := leer()
	if r.is_empty() or dia == null or dia.motor == null:
		return false
	if r.has("pestana"):
		PanelGestion.pestana = String(r["pestana"])
	if r.has("vista"):
		dia.set_meta("vista_nacion", int(r["vista"]))
	dia._abrir_panel(String(r["panel"]))
	if dia.has_meta("vista_nacion"):
		dia.remove_meta("vista_nacion")
	return true
