class_name DesglosePuntaje
extends RefCounted
## Desglose del puntaje final a la vista en la pantalla de fin (R1-pantallas, 22-dic-2026; evaluación de interfaz, pantalla final):
## de dónde sale cada parte con los pesos de data/leyes.json › puntaje, la misma cuenta de MotorMandato.calcular_puntaje.
## Solo presentación: lee el estado al cerrar el periodo; el total que se muestra es el del motor (resultado_final).


## [[rótulo, puntos]] de cada parte; vacío si el periodo no tiene puntaje (derrota electoral).
static func partes(motor: MotorTurno) -> Array:
	var est := motor.estado
	if est.etapa == "derrota_electoral" or not motor.catalogo_leyes.has("puntaje"):
		return []
	var p: Dictionary = motor.catalogo_leyes["puntaje"]
	var obras := motor.mandato.obras_periodo()
	var tramo := int(p["obras_tramo"])
	var total_prom := est.promesas_campana.size()
	return [
		[Idioma.t("Aprobación final (%s %%)") % Tema.dec(est.ind("aprobacion")), est.ind("aprobacion") * float(p["peso_aprobacion"])],
		[(Idioma.t("Promesas cumplidas (%d de %d)") % [total_prom - est.promesas_pendientes().size(), total_prom]) if total_prom > 0 else Idioma.t("Sin promesas de campaña (legado base)"), motor.mandato.fraccion_legado() * float(p["peso_legado"])],
		[Idioma.t("Obras terminadas (%d)") % obras, float(mini(obras, tramo)) * float(p["peso_obras"]) + float(maxi(0, obras - tramo)) * float(p.get("peso_obras_extra", p["peso_obras"]))],
		[Idioma.t("Caja fiscal"), est.ind("fiscal") * float(p["peso_fiscal"])],
		[Idioma.t("Capital político"), est.ind("capital") * float(p["peso_capital"])],
	]


## Tarjeta con una fila por parte y el total del motor; null si no hay desglose.
static func crear(motor: MotorTurno) -> Control:
	var ps := partes(motor)
	if ps.is_empty():
		return null
	var v := FilasUI.col(4)
	v.name = "DesglosePuntaje"
	v.add_child(Tema.etiqueta("De dónde sale tu puntaje", 13, Tema.ORO, true))
	for par in ps:
		var fila := HBoxContainer.new()
		var rot := Tema.etiqueta(String(par[0]), 12, Tema.TEXTO)
		rot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(rot)
		var n := roundi(float(par[1]))
		var cifra := Tema.etiqueta(("+" if n > 0 else ("−" if n < 0 else "")) + Tema.miles(absi(n)), 12, Tema.TEXTO if n >= 0 else Tema.mal(), true)
		cifra.autowrap_mode = TextServer.AUTOWRAP_OFF  # la cifra no se parte (crece con la letra grande)
		fila.add_child(cifra)
		v.add_child(fila)
	var tot := HBoxContainer.new()
	var rt := Tema.etiqueta("Puntaje final", 13, Tema.TEXTO, true)
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tot.add_child(rt)
	var total := Tema.etiqueta(Tema.miles(int(motor.estado.resultado_final.get("puntaje", 0))), 13, Tema.ORO, true)
	total.autowrap_mode = TextServer.AUTOWRAP_OFF
	tot.add_child(total)
	v.add_child(tot)
	return FilasUI.tarjeta(v)
