class_name SeccionSubsidios
extends RefCounted
## «Gasto permanente» en la hoja «Hacienda» de Gestión (antes pestaña «Fondos») (docs/DISENO_SISTEMAS_V3.md §E, paso V3-12; dueño, 4-dic-2026: «solo lo que
## la ley permite, según la ley hay algunos gastos no modificables»). Costo semanal total y cada subsidio con su base legal; solo los
## flexibles tienen botones para bajar, subir o derogar. Solo lee y llama a motor.mod.subsidios (panel(), ajustar(), derogar()).


static func crear(motor: MotorTurno, avisar: Callable, al_cambio: Callable) -> Control:
	var sb := motor.mod.subsidios
	var leyes := motor.catalogo_leyes
	var p := sb.panel()
	var col := FilasUI.col(6)
	col.name = "GastoPermanente"
	col.add_child(Tema.etiqueta("Gasto permanente", 15, Tema.TEXTO, true))
	col.add_child(Tema.etiqueta("Subsidios vigentes: cuestan cada semana. Los fijados por ley solo cambian con una ley que modifique su ley base; los de glosa presupuestaria se ajustan una vez al año o se derogan.", 11, Tema.TEXTO_SUAVE))
	col.add_child(Tema.etiqueta(Idioma.t("Costo semanal: %s") % SeccionLeyPresupuestos.texto_fiscal(leyes, -float(p["costo_total"])).replace("; " + Idioma.t(UnidadFiscal.rotulo(leyes)), ""), 11, Tema.ORO, false, 600))
	for f: Dictionary in p["filas"]:
		var v := FilasUI.col(2)
		var estado := Idioma.t("derogado") if bool(f["derogado"]) else (Idioma.t("fijado por ley") if not bool(f["flexible"]) else Idioma.t("ajustable · %s del monto") % Tema.pct(float(f["factor"]) * 100.0))
		v.add_child(Tema.etiqueta("%s · %s" % [Idioma.t(String(f["nombre"])), estado], 12, Tema.TEXTO if not bool(f["derogado"]) else Tema.TEXTO_SUAVE, false, 700))
		v.add_child(Tema.etiqueta(Idioma.t(String(f["base_legal"])), 11, Tema.TEXTO_SUAVE))
		if bool(f["flexible"]) and not bool(f["derogado"]):
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 6)
			var id := String(f["id"])
			for par in [[Idioma.t("Bajar"), "bajar", f["puede_bajar"]], [Idioma.t("Subir"), "subir", f["puede_subir"]], [Idioma.t("Derogar"), "derogar", f["puede_derogar"]]]:
				var b := Tema.boton(String(par[0]), Tema.PANEL.lightened(0.08), Tema.TEXTO, 12, Tema.TACTIL)
				b.name = "Subsidio_%s_%s" % [id, String(par[1])]
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.disabled = not bool(par[2])
				var accion := String(par[1])
				b.pressed.connect(func() -> void:
					var r := sb.derogar(id) if accion == "derogar" else sb.ajustar(id, 1 if accion == "subir" else -1)
					if not bool(r.get("ok", false)):
						avisar.call(Razones.texto(r))
						return
					avisar.call(Idioma.t("Gasto permanente actualizado."))
					al_cambio.call())
				h.add_child(b)
			v.add_child(h)
		col.add_child(v)
	col.add_child(FilasUI.nota(Idioma.t(UnidadFiscal.rotulo(leyes)).capitalize()))
	return FilasUI.tarjeta(col, Tema.PANEL, Color(0, 0, 0, 0))
