class_name MesaGremio
extends RefCounted
## Mesa de negociación con un gremio movilizado (Movilizaciones; dueño, 16-dic-2026, «Súmalas todas»: «gremios que se movilizan si una
## ley los golpea, y negocias o resistes»). Abrir la mesa cuesta capital y congela la escalada `semanas` semanas, con la protesta a medio
## costo (`costo_mesa`). Al cerrar, el acuerdo sale con probabilidad según la relación con el dirigente y la fase (más difícil con el país
## parado): si hay acuerdo, se paga una concesión menor que ceder (caja según la fase y, si la ley ya rige, una fracción `revertir` de sus
## efectos) y la movilización termina; si fracasa, la protesta sube una fase (o el paro nacional se alarga) y hay que decidir de nuevo.
## Cifras en leyes.json › movilizaciones › opciones › negociar. Sorteo sin el RNG del motor (Movilizaciones.azar).

const _NADA := {}


static func prob_acuerdo(mv: Movilizaciones, act: Dictionary) -> float:
	## Probabilidad de que la mesa termine en acuerdo: base, más por punto de relación del dirigente sobre lo neutro, menos por fase.
	var c: Dictionary = mv.cfg()
	var a: Dictionary = c["opciones"]["negociar"]["acuerdo"]
	var p := float(a["base"]) + float(a["por_punto_relacion"]) * (mv.relacion_lider(String(act["g"])) - float(c["prob"]["relacion_neutra"]))
	p += float(a["por_fase"]) * float(int(act["fase"]))
	return clampf(p, float(a["min"]), float(a["max"]))


static func efectos_acuerdo(mv: Movilizaciones, act: Dictionary) -> Array:
	## Lo que cuesta y deja el acuerdo: sus efectos, la caja de la concesión (por la fuerza del gremio) y, si la ley rige, parte de la reversión.
	var o: Dictionary = mv.cfg()["opciones"]["negociar"]
	var efs: Array = (o["acuerdo_efectos"] as Array).duplicate(true)
	var f := float(mv.gremio(String(act["g"])).get("fuerza", 1.0))
	efs.append({"ind": "fiscal", "delta": snappedf(float(o["fiscal_por_fase"][int(act["fase"])]) * f, 0.01)})
	if String(act["ley"]) == "aprobada":
		var k := float(o["revertir"]) / float(mv.cfg()["opciones"]["cambiar"]["revertir"])
		for ef in mv.reversion(String(act["carta"])):
			efs.append({"ind": ef["ind"], "delta": snappedf(float(ef["delta"]) * k, 0.01)})
	return juntar(efs)


static func juntar(efs: Array) -> Array:
	## Un efecto por indicador (suma los repetidos, en el orden en que aparecen): la carta no muestra «Capital ↓» y «Capital ↑» a la vez.
	var res: Array = []
	var pos := {}
	for ef in efs:
		var k := String(ef["ind"])
		if pos.has(k) and ef.size() == 2:
			res[pos[k]]["delta"] = snappedf(float(res[pos[k]]["delta"]) + float(ef["delta"]), 0.01)
		else:
			if ef.size() == 2:
				pos[k] = res.size()
			res.append(ef.duplicate())
	return res


static func abrir(mv: Movilizaciones, act: Dictionary, sem: int) -> void:
	## Se sienta a la mesa: la escalada se congela hasta que la mesa cierre.
	act["mesa"] = sem + int(mv.cfg()["opciones"]["negociar"]["semanas"])
	act["postura"] = "negociar"


static func semana(mv: Movilizaciones, m: MotorTurno, c: Dictionary, st: Dictionary, sem: int) -> void:
	## Una semana con la mesa abierta: si aún no cierra, la protesta sigue a medio costo; si cierra, acuerdo o fracaso.
	var act: Dictionary = st["act"]
	var o: Dictionary = c["opciones"]["negociar"]
	if sem < int(act["mesa"]):
		mv._aplicar(m, mv.costo_semana(act), float(o["costo_mesa"]), mv._causa(act))
		mv._regional(m, String(act["g"]), mv.costo_regional(act) * float(o["costo_mesa"]), mv._causa(act))
		return
	act["mesa"] = 0
	if mv.azar(sem, 41 + int(act["fase"])) < prob_acuerdo(mv, act):
		mv._aplicar(m, efectos_acuerdo(mv, act), 1.0, "acuerdo con %s" % MovilizacionesTextos.nombre_gremio(String(act["g"]), true))
		mv._relacion(m, act, float(o["relacion"]))
		mv._regional(m, String(act["g"]), float(o["regional"]), mv._causa(act))
		mv._terminar(m, st, sem, "acuerdo")
		return
	mv._relacion(m, act, float(o["fracaso_relacion"]))
	m.estado.registrar_accion("movilizacion", {"fase": "mesa_fracasa", "g": act["g"], "nivel": act["fase"]}, true)
	mv.avisar(MovilizacionesTextos.fin(m, act, "mesa_fracasa"))
	mv._escalar(m, c, act, sem)
	mv._costo(m, act)
