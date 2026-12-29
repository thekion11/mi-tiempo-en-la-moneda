class_name BorradorLinea
extends RefCounted
## Los trazados que quedaron a medias al salir de la construcción libre: se retoman al volver a abrirla en la misma partida, sin cerrar el juego.

static var _todos: Dictionary = {}  # "l:" + línea que se amplía ("" = nueva) -> trazado; `de`: su motor


static func guardar(p: PantallaLinea) -> void:
	if _todos.get("de") != p.motor.get_instance_id():
		_todos = {"de": p.motor.get_instance_id()}
	if p.mapa.est.is_empty():
		_todos.erase("l:" + p.linea)
	else:
		_todos["l:" + p.linea] = {"est": p.mapa.est.duplicate(), "punta": p.mapa.punta, "modo": p.modo, "nombre": p.nombre, "nombres": p.nombres.duplicate(), "ids": p.mapa.ids.duplicate()}


static func retomar(p: PantallaLinea) -> void:
	## Repone el de la línea que está en pantalla, si lo hay y sigue calzando.
	var b: Dictionary = _todos.get("l:" + p.linea, {}) if _todos.get("de") == p.motor.get_instance_id() else {}
	if b.is_empty() or (p.linea != "" and b["punta"] != Vector2.INF and not p.mapa.puntas.has(b["punta"])):
		return
	p.modo = b["modo"]
	p.nombre = b["nombre"]
	p.nombres = (b["nombres"] as Dictionary).duplicate()
	p.mapa.restaurar(b["est"], b["punta"], b["ids"])
	p.mapa.avisar(Idioma.t("Aquí sigue el trazado que dejaste a medias."))


static func olvidar(linea: String) -> void:
	## Ya se aprobó.
	_todos.erase("l:" + linea)
