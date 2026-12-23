class_name SeccionLogros
extends RefCounted
## Ficha «Logros» (P07-02): lista de logros con su estado y el bono de aprobación que suman (una vez o por semana, según logros.modo). Vive en la pestaña Internos,
## junto a «Empujar una promesa», porque el logro principal es cumplir todas las promesas.


static func crear(motor: MotorTurno) -> Control:
	var lg := motor.mod.logros
	var v := FilasUI.col(4)
	var lista := lg.catalogo()
	var hechos := lista.filter(func(l: Dictionary) -> bool: return bool(l["logrado"])).size()
	if motor.mod.trucos.con_trucos():
		v.add_child(Tema.etiqueta("Partida con trucos: no gana logros.", 12, Tema.ORO))
	else:
		var bono := Idioma.t("cada logro suma +%s de aprobación una vez") % Tema.dec(float(motor.catalogo_leyes["logros"]["bono_por_logro"])) if lg.unico() \
				else Idioma.t("+%s de aprobación por semana") % Tema.dec(lg.bono_semanal())
		v.add_child(Tema.etiqueta(Idioma.t("%d de %d · %s") % [hechos, lista.size(), bono], 12, Tema.ORO, true))
	for l in lista:
		var col := Tema.TEXTO if bool(l["logrado"]) else Tema.TEXTO_SUAVE
		v.add_child(Tema.etiqueta((Idioma.t("Logrado · ") if bool(l["logrado"]) else "") + Idioma.t(String(l["nombre"])), 13, col, bool(l["logrado"])))
		var t := Tema.etiqueta(Idioma.t(String(l["texto"])), 11, Tema.TEXTO_SUAVE)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(t)
	return FilasUI.tarjeta(v)
