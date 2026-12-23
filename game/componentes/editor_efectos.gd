class_name EditorEfectos
extends RefCounted
## Filas de efectos `{ind, delta}` (y `alcance` en las cartas) del editor de escenarios (R2-editor, 23-dic-2026), comunes a las opciones
## de un evento (EditorEventos) y a una carta propia (EditorCartas). Cada efecto: un selector del indicador, el delta con − y + topado en
## ±tope (el que da `tope` para ese indicador) y «Quitar». «Agregar efecto» hasta `maximo`. Las opciones del selector son
## [valor, rótulo], con el valor «ind» o «ind|alcance».


static func valor_de(ef: Dictionary) -> String:
	var alc := str(ef.get("alcance", ""))
	return str(ef.get("ind", "")) + ("|" + alc if alc != "" else "")


static func poner_valor(ef: Dictionary, v: String) -> void:
	var p := v.split("|")
	ef["ind"] = p[0]
	if p.size() > 1:
		ef["alcance"] = p[1]
	else:
		ef.erase("alcance")
	ef.erase("campana")  # la campaña se acota por alcance: un efecto que cambia de alcance la pierde


static func filas(ed: PantallaEditorEscenario, caja: VBoxContainer, d: Dictionary, clave: String, opciones: Array, tope: Callable, paso: float, maximo: int, pestana: String) -> void:
	if not (d.get(clave) is Array):
		d[clave] = []
	var efs: Array = d[clave]
	for i in efs.size():
		var ef: Dictionary = efs[i]
		var val := valor_de(ef)
		var ops := opciones.duplicate()
		if not ops.any(func(o: Array) -> bool: return String(o[0]) == val):
			ops.append([val, val])  # un indicador que el editor no ofrece (copiado de una época) se muestra igual
		EditorCampos.selector(caja, "Efecto_%d" % i, Idioma.t("Efecto %d") % (i + 1), ops, val, func(v: Variant) -> void:
			poner_valor(ef, String(v))
			var t := float(tope.call(String(v)))
			ef["delta"] = clampf(float(ef.get("delta", 0.0)), -t, t)
			ed.cambio()
			ed.ir(pestana))
		var t := float(tope.call(val))
		var fila := EditorCampos.numero(caja, "Delta_%d" % i, "Cambio", float(ef.get("delta", 0.0)), -t, t, paso, func(x: float) -> void:
			ef["delta"] = x
			ed.cambio(), 1 if paso < 1.0 else 0)
		var q := Tema.boton_secundario(Idioma.t("Quitar"), Tema.BAJA, 44)
		q.name = "QuitarEfecto"
		q.pressed.connect(func() -> void:
			efs.remove_at(i)
			ed.cambio()
			ed.ir(pestana))
		fila.add_child(q)
		caja.add_child(Tema.etiqueta(Idioma.t("Entre %s y %s.") % [Tema.dec_signo(-t, 1 if paso < 1.0 else 0), Tema.dec_signo(t, 1 if paso < 1.0 else 0)], 10, Tema.TEXTO_SUAVE))
	if efs.size() < maximo and not opciones.is_empty():
		var ag := Tema.boton_secundario(Idioma.t("Agregar efecto"), Tema.CREMA, 44)
		ag.name = "AgregarEfecto"
		ag.pressed.connect(func() -> void:
			var ef := {"ind": "", "delta": -paso}
			poner_valor(ef, String(opciones[0][0]))
			efs.append(ef)
			ed.cambio()
			ed.ir(pestana))
		caja.add_child(ag)
