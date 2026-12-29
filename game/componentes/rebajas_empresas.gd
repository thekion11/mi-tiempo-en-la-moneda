class_name RebajasEmpresas
extends RefCounted
## Tarjeta «Lo que ganan, para tu bolsillo» de la pantalla de empresas del Estado (registro de contenido perdido, entrada 31): qué parte
## del gasto público pagan las empresas, cuánto aporta tu gestión y las rebajas de impuestos que ese aporte permite. Cada rebaja muestra
## lo que cuesta, lo que da y cuánto falta. Las reglas están en sim/rebaja_empresas.gd; los botones llaman a MotorEmpresas.actuar.


static func crear(motor: MotorTurno, al_cambiar: Callable, aviso: String = "") -> Control:
	var me: MotorEmpresas = motor.mod.empresas
	var rb := me.rebaja
	var v := FilasUI.col(8)
	v.add_child(FilasUI.titulo("Lo que ganan, para tu bolsillo"))
	var parte := Tema.etiqueta(Idioma.t("Las empresas pagan %s %% del gasto público de un año.") % Tema.dec(rb.pagan() * 100.0), 13, Tema.TEXTO, false, 600)
	parte.name = "ParteDelGasto"
	v.add_child(parte)
	var aporte := maxf(0.0, float(me.aporte_anual()["gestion"]))
	var cuesta := rb.costo_anual()
	var suma := Idioma.t("Tu gestión les suma %s al año.") % PantallaEmpresas.usd(motor, aporte).trim_prefix("+")
	if rb.descubierto() <= 0.0 and rb.disponibles().any(func(id: String) -> bool: return not rb.activas().has(id) and rb.falta(id) <= 0.0):
		suma += " " + Idioma.t("Con eso puedes bajar impuestos sin descuidar la caja.")
	v.add_child(Tema.etiqueta(suma if aporte > 0.0 else Idioma.t("Invierte en las que rinden más (míralo en su ficha) y con eso podrás bajar impuestos."), 12, Tema.TEXTO_SUAVE))
	if rb.descubierto() > 0.0:
		var ojo := Tema.etiqueta(Idioma.t("Ojo: tus rebajas cuestan %s al año más de lo que aportan. La diferencia sale de la caja.") % PantallaEmpresas.usd(motor, rb.descubierto()).trim_prefix("+"), 12, Tema.mal(), false, 700)
		ojo.name = "RebajaDescubierta"
		v.add_child(ojo)
	elif cuesta > 0.0:
		v.add_child(Tema.etiqueta(Idioma.t("Las rebajas que rigen cuestan %s al año y están cubiertas.") % PantallaEmpresas.usd(motor, cuesta).trim_prefix("+"), 12, Tema.bien(), false, 600))
	if rb.espera() > 0:
		v.add_child(Tema.etiqueta(Idioma.t("Próximo cambio de impuestos: en %s.") % Tema.cuantos(rb.espera(), "semana", "semanas"), 12, Tema.TEXTO_SUAVE, false, 600))
	if aviso != "":
		var av := Tema.etiqueta(aviso, 12, Tema.TEXTO, false, 700)
		av.name = "AvisoRebaja"
		v.add_child(av)
	for id in rb.disponibles():
		v.add_child(_rebaja(motor, String(id), aporte, al_cambiar))
	v.add_child(FilasUI.nota("Cifras ilustrativas"))
	var t := FilasUI.tarjeta(v)
	t.name = "RebajasEmpresas"
	return t


static func _rebaja(motor: MotorTurno, id: String, aporte: float, al_cambiar: Callable) -> Control:
	## La que todavía no alcanza va en tres líneas (nombre, lo que da y lo que falta); con botón y detalle, la que ya se puede o la que rige.
	var rb: RebajaEmpresas = motor.mod.empresas.rebaja
	var t: Dictionary = rb.cfg()["tipos"][id]
	var rige := rb.activas().has(id)
	var falta := 0.0 if rige else rb.falta(id)
	var v := FilasUI.col(4)
	v.name = "Rebaja_" + id
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var nombre := Tema.etiqueta(Idioma.t(String(t["nombre"])), 14, Tema.TEXTO, true)
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nombre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(nombre)
	if falta <= 0.0:
		h.add_child(_boton(motor, id, rige, al_cambiar))
	v.add_child(h)
	if falta <= 0.0:
		v.add_child(Tema.etiqueta(Idioma.t(String(t["texto"])), 12, Tema.TEXTO_SUAVE))
	v.add_child(FichaEmpresa.chips(_efectos(motor, t, rige)))
	if falta > 0.0:
		v.add_child(FilasUI.chip_barra(100.0 * aporte / maxf(0.001, aporte + falta), Tema.ORO))
		var f := Tema.etiqueta(Idioma.t("Falta que tus empresas aporten %s más al año.") % PantallaEmpresas.usd(motor, falta).get_slice(" · ", 1).trim_prefix("+"), 11, Tema.TEXTO_SUAVE, false, 600)
		f.name = "Falta"
		v.add_child(f)
	elif rige:
		var n := motor.eventos.semana_abs() - int(rb.activas()[id])
		v.add_child(Tema.etiqueta(Idioma.t("Rige desde hace %s.") % Tema.cuantos(n, "semana", "semanas") if n > 0 else Idioma.t("Rige desde esta semana."), 11, Tema.bien(), false, 600))
	return v


static func _boton(motor: MotorTurno, id: String, rige: bool, al_cambiar: Callable) -> Button:
	var accion := "quitar_rebaja" if rige else "rebaja"
	var destaca := not rige and bool(motor.mod.empresas.rebaja.verificar(accion, id)["ok"])
	var b := Tema.boton("Quitar" if rige else "Aprobar", Tema.ORO if destaca else Tema.OCEANO, Tema.TINTA if destaca else Tema.TEXTO, 12, 44)
	b.name = "BotonRebaja_" + id
	b.pressed.connect(func() -> void:
		var r: Dictionary = motor.mod.empresas.actuar(accion, id)
		al_cambiar.call(Idioma.t(String(r["texto"]) if bool(r["ok"]) else String(Razones.TEXTOS.get(String(r["razon"]), String(r["razon"]))))))
	return b


static func _efectos(motor: MotorTurno, t: Dictionary, rige: bool) -> Array:
	var eco: Dictionary = t.get("economia", {})
	var c := motor.mod.empresas.rebaja.cfg()
	var pares: Array = [[Idioma.t("Caja %s al año") % PantallaEmpresas.usd(motor, -float(t["costo_anual"])).get_slice(" · ", 1), false],
		[Idioma.t("Aprobación +%s al mes") % Tema.dec(float(t["aprobacion_periodo"]), 2), true]]
	if rige:
		return pares + [[Idioma.t("Quitarla: aprobación %s") % Tema.dec_signo(float(c["quitar_aprobacion"])), false]]
	if float(eco.get("inversion", 0.0)) > 0.0:
		pares.append([Idioma.t("Más inversión"), true])
	if float(eco.get("inflacion", 0.0)) < 0.0:
		pares.append([Idioma.t("Precios más bajos"), true])
	return pares + [[Idioma.t("Capital −%s") % Tema.dec(float(c["costo_capital"]), 0), false]]
