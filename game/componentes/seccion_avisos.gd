class_name SeccionAvisos
extends RefCounted
## Avisos de tus asesores (P07-04): hasta dos por semana sobre obras y leyes propias que van atrasadas. Va arriba de los
## movimientos internos en gobierno. Solo presentación: todo lo decide AvisosAsesores.


static func crear(motor: MotorTurno) -> Control:
	var v := FilasUI.col(6)
	v.name = "SeccionAvisos"
	v.add_child(Tema.etiqueta("AVISOS DE TUS ASESORES", 10, Tema.ORO, true))
	if motor.estado.asesores.is_empty():
		v.add_child(Tema.etiqueta("No tienes asesores. Contrata uno en «Equipo» y te avisará de tus proyectos atrasados.", 12, Tema.TEXTO_SUAVE))
		return FilasUI.tarjeta(v)
	var avisos := motor.mod.avisos.de_la_semana()
	if avisos.is_empty():
		v.add_child(Tema.etiqueta("Tus proyectos van al día. Tus asesores no tienen nada que advertir esta semana.", 12, Tema.TEXTO_SUAVE))
	for a in avisos:
		v.add_child(Tema.etiqueta(String(a["asesor"]), 12, Tema.TEXTO, true))
		v.add_child(Tema.etiqueta(Idioma.t(String(a["texto"])), 11, Tema.TEXTO_SUAVE))
	return FilasUI.tarjeta(v)
