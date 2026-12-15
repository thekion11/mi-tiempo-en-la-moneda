class_name CharlaDialogo
extends RefCounted
## Charla con ida y vuelta (dueño, 15-dic-2026: «¿dónde quedan las personalidades y las voces de cada uno?»). El personaje habla con su
## voz (VozEscrita: saludo según su ánimo y lo que recuerda de ti) y, si hoy acepta respuesta, el jugador elige entre 2 y 3 respuestas como
## cartas (reconocer, exigir, escuchar), cada una con su efecto en la relación a la vista. Al elegir, la respuesta se registra en la
## simulación (CharlaPersonajes) y sigue un segundo diálogo: lo que dijiste y lo que te contesta, ya con su ánimo nuevo. Solo presentación;
## la consecuencia vive en CharlaPersonajes.


static func abrir(capa: Control, m: MotorTurno, id: String, al_responder: Callable = Callable(), extra: Array = []) -> DialogoPersonaje:
	## Abre la charla con `id`. `al_responder` se llama tras registrar la respuesta (p. ej. para guardar); `extra`: cartas que se suman
	## después de las respuestas (ir a un menú, ver la ficha).
	var ops: Array = []
	for r in VozEscrita.respuestas(m, id):
		var tono := String(r["tono"])
		ops.append({"texto": String(r["texto"]), "detalle": String(r["detalle"]), "accion": func() -> void: responder(capa, m, id, tono, al_responder)})
	ops.append_array(extra)
	var lineas := VozEscrita.charla(m, id)
	if lineas.is_empty():
		return null
	return DialogoPersonaje.abrir(capa, lineas, ops)


static func responder(capa: Control, m: MotorTurno, id: String, tono: String, al_responder: Callable = Callable()) -> DialogoPersonaje:
	## Registra la respuesta y muestra el ida y vuelta: tu frase y la de él o ella. null si hoy no se puede responder.
	var animo := m.mod.profundidad.animo(id)
	var r := CharlaPersonajes.responder(m, id, tono)
	if not bool(r.get("ok", false)):
		return null
	if al_responder.is_valid():
		al_responder.call()
	var dicho: Array = VozPerfiles.datos().get("respuestas", {}).get(tono, {}).get(animo, [""])
	var lineas: Array = []
	if String(dicho[0]) != "":
		lineas.append(yo(m, String(dicho[0])))
	var l := VozEscrita.reaccion(m, id, tono)
	if not l.is_empty():
		lineas.append(l)
	return DialogoPersonaje.abrir(capa, lineas) if not lineas.is_empty() else null


static func yo(m: MotorTurno, texto: String) -> Dictionary:
	## Línea dicha por el jugador (su cara sale de su nombre, como en la cadena nacional).
	var n := Animo.nombre_jugador()
	return {"quien": n if n != "" else Idioma.t("Tú"), "id": "jugador", "rol": "presidente" if m.estado.etapa == "gobierno" else "",
		"cargo": Idioma.t("Presidencia de la República"), "texto": texto}
