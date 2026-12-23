class_name DuracionEfecto
extends RefCounted
## Mejora #155 de docs/MEJORAS_PRUEBA_03DIC.md: la hoja de un evento dice cuántas semanas dura o tarda su efecto cuando el
## evento programa algo hacia adelante. Sale de los mismos datos que usa el motor (solo lectura, sin reglas nuevas):
## - `ventana` del evento (MotorEventos.mult_ventana): las cartas de un área rinden más durante N semanas desde que ocurre
##   (si pide una opción, solo con ella);
## - `plazo` del evento (crisis con cuenta regresiva): escala si no la resuelves en N semanas;
## - `diferido` de una opción (pendiente de tipo «efecto»): su efecto llega N semanas después de elegirla, una sola vez;
## - `cadena` de una opción (pendiente de tipo «evento»): el caso sigue con otro evento en N semanas.


static func linea_evento(evt: Dictionary) -> String:
	## Una línea para la cabecera de la hoja, desde la definición del evento (data/eventos.json); vacía si no programa nada.
	var partes: Array[String] = []
	var v: Variant = evt.get("ventana", null)
	if v is Dictionary:
		var vd: Dictionary = v
		var t := Idioma.t("Dura %s: las cartas de %s rinden más") % [Tema.cuantos(int(vd["semanas"]), "semana", "semanas"), BloqueoCarta.nombre_cat(String(vd.get("categoria", ""))).to_lower()]
		if vd.has("opcion"):
			var n_ops: int = (evt.get("opciones", []) as Array).size() if evt.get("opciones", null) is Array else 0
			var en_pantalla := OverlaysDia.orden_opciones(String(evt.get("id", "")), n_ops).find(int(vd["opcion"]))  # E20: el número que se ve
			t += Idioma.t(" si eliges la opción %d") % ((en_pantalla if en_pantalla >= 0 else int(vd["opcion"])) + 1)
		partes.append(t)
	var pz: Variant = evt.get("plazo", null)
	if pz is Dictionary:
		partes.append(Idioma.t("Escala en %s si no la resuelves") % Tema.cuantos(int((pz as Dictionary)["semanas"]), "semana", "semanas"))
	return ". ".join(partes) + ("." if not partes.is_empty() else "")


static func marca_opcion(op: Dictionary) -> String:
	## Marca corta para una opción con efecto a futuro: «EFECTO EN 12 SEMANAS», «SIGUE EN 6 SEMANAS»; vacía si no tiene.
	var d: Variant = op.get("diferido", null)
	if d is Dictionary:
		return Idioma.t("efecto en %s") % Tema.cuantos(int((d as Dictionary)["semanas"]), "semana", "semanas")
	var c: Variant = op.get("cadena", null)
	if c is Dictionary:
		return Idioma.t("sigue en %s") % Tema.cuantos(int((c as Dictionary)["semanas"]), "semana", "semanas")
	return ""


static func enriquecer(ev: Dictionary, motor: MotorTurno) -> Dictionary:
	## La hoja recibe lo que devuelve MotorEventos.aplicar_evento (sin la opción que abre la ventana): se busca la definición
	## del evento y se agrega `duracion` con la línea de arriba, precedida del rótulo de origen (RotuloOrigen, §R10). El
	## diccionario original no se toca.
	if motor == null or not ev.has("id") or ev.has("duracion"):
		return ev
	var id := String(ev["id"])
	for evt in motor.catalogo_eventos:
		if String(evt["id"]) == id:
			var t := linea_evento(evt)
			var origen := RotuloOrigen.de_evento(evt)  # §R10: hecho real, histórico, basado en datos o ilustrativo
			if origen != "":
				t = origen if t == "" else "%s\n%s" % [origen, t]
			if t == "":
				return ev
			var r := ev.duplicate()
			r["duracion"] = t
			return r
	return ev
