class_name SeccionLogros
extends RefCounted
## Ficha «Logros» (P07-02): lista de logros con su estado y el bono semanal de aprobación que suman. Vive en la pestaña Internos,
## junto a «Empujar una promesa», porque el logro principal es cumplir todas las promesas.


static func crear(motor: MotorTurno) -> Control:
	var lg := motor.mod.logros
	var v := FilasUI.col(4)
	var lista := lg.catalogo()
	var hechos := lista.filter(func(l: Dictionary) -> bool: return bool(l["logrado"])).size()
	if motor.mod.trucos.con_trucos():
		v.add_child(Tema.etiqueta("Partida con trucos: no gana logros.", 12, Tema.ORO))
	else:
		v.add_child(Tema.etiqueta(Idioma.t("%d de %d · +%s de aprobación por semana") % [hechos, lista.size(), Tema.dec(lg.bono_semanal())], 12, Tema.ORO, true))
	for l in lista:
		var col := Tema.TEXTO if bool(l["logrado"]) else Tema.TEXTO_SUAVE
		v.add_child(Tema.etiqueta((Idioma.t("Logrado · ") if bool(l["logrado"]) else "") + Idioma.t(String(l["nombre"])), 13, col, bool(l["logrado"])))
		var t := Tema.etiqueta(Idioma.t(String(l["texto"])), 11, Tema.TEXTO_SUAVE)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(t)
	return FilasUI.tarjeta(v)
