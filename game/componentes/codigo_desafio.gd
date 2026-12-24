class_name CodigoDesafio
extends RefCounted
## Desafío de la semana v2 (24-dic-2026, docs/DECISIONES.md › «Desafío de la semana v2»): el código del resultado y el texto para Reddit.
## El código usa el formato del código corto de escenarios («MAM1:» + JSON compacto con DEFLATE en base64, AlmacenEscenarios) con la carga
## de DesafioVerificar: semana, versión de los datos, entradas del guardado y huella final, sin nada del jugador. Validarlo reproduce la
## partida en este equipo (DesafioVerificar.validar). Nada se envía a ninguna parte: el jugador copia y pega.

const RAZONES := {
	"formato": "No hay un código de desafío en el texto pegado (empieza con MAM1:).",
	"otra_semana": "Ese resultado es de otra semana (%s): la tabla compara solo la semana que estás viendo.",
	"otra_version": "Ese resultado se jugó con otra versión del juego: no se puede comprobar aquí.",
	"danado": "El código está dañado o incompleto: cópialo entero, desde MAM1: hasta el punto final.",
	"sin_terminar": "Esa partida no llegó al final del desafío.",
	"trucos": "Esa partida usó trucos: no entra a la tabla.",
	"alterado": "El código no calza con su partida: fue alterado.",
}
const FINALES := {"fin_mandato": "mandato completo", "crisis": "gobierno caído", "derrota_electoral": "derrota electoral"}
const CALIDAD := {"bueno": "bien manejada", "medio": "a medias", "malo": "mal manejada"}

static var _huella := ""


static func huella_datos(datos: Dictionary) -> String:
	## Huella de los datos del juego (la de los guardados): una vez por arranque, con la caché en disco de Datos.huella_rapida.
	if _huella == "":
		_huella = Datos.huella_rapida(datos)
	return _huella


static func codigo(carga: Dictionary) -> String:
	return AlmacenEscenarios.codigo(carga)


static func leer(texto: String) -> Variant:
	## La carga de un código pegado (también dentro de un comentario o del texto completo para Reddit) o null si no hay uno legible.
	## Busca el último «MAM1:» del texto: el del texto para Reddit va al final.
	var i := texto.rfind(AlmacenEscenarios.PREFIJO_CODIGO)
	if i < 0:
		return null
	var v: Variant = AlmacenEscenarios.desde_codigo(texto.substr(i))
	return v if v is Dictionary else null  # otro código MAM1: (un escenario) se lee y DesafioVerificar lo rechaza por su formato


static func validar_texto(texto: String, datos: Dictionary, semana: String = "") -> Dictionary:
	## {ok, motivo, resumen, texto}: lee el código pegado y lo comprueba reproduciendo la partida; `texto` explica el rechazo.
	var c: Variant = leer(texto)
	var r := DesafioVerificar.validar(datos, c, huella_datos(datos), semana) if c != null else {"ok": false, "motivo": "formato" if not texto.contains(AlmacenEscenarios.PREFIJO_CODIGO) else "danado", "resumen": {}}
	r["texto"] = razon_texto(String(r["motivo"]), r["resumen"])
	return r


static func razon_texto(razon: String, resumen: Dictionary = {}) -> String:
	if not RAZONES.has(razon):
		return ""
	var t := Idioma.t(String(RAZONES[razon]))
	return t % String(resumen.get("semana", "")) if razon == "otra_semana" else t


static func titulo_escenario(semana: String, datos: Dictionary) -> String:
	## Título del escenario de la semana (el de data/escenarios o el del gobierno de la época), traducido.
	var cond := DesafioSemanal.condiciones(semana, datos["leyes"], datos["regiones"], datos["ideologia"])
	var esc := DesafioSemanal.escenario(cond, datos)
	if esc.is_empty():
		return Idioma.t("Chile 2025 tal cual")
	var t := Idioma.t(String(esc.get("titulo", "")))
	var i := t.rfind(" (")
	if i > 0 and t.left(i).ends_with(t.substr(i)):  # «Presidente de la República (2000-2006) (2000-2006)»: el periodo una vez
		t = t.left(i)
	return t


static func nombre_crisis(tipo: String, leyes: Dictionary) -> String:
	var t: Dictionary = leyes.get("sala_crisis", {}).get("tipos", {}).get(tipo, {})
	return Idioma.t(String(t.get("titulo", tipo)))


static func texto_reddit(r: Dictionary, leyes: Dictionary, titulo: String, cod: String) -> String:
	## Texto corto para un post o comentario (Reddit, itch.io, un chat): una línea por dato y el código al final, sin nombres.
	var mod := DesafioSemanal.modificador(leyes, String(r.get("modificador", "")))
	var lineas: Array[String] = [Idioma.t("Mis Años en La Moneda · Desafío de la semana %s") % String(r.get("semana", "")), ""]
	lineas.append(Idioma.t("- Escenario: %s · %s") % [titulo, Idioma.t(String(mod.get("nombre", r.get("modificador", ""))))])
	lineas.append(Idioma.t("- Puntaje: %s · %s en %d semanas") % [Tema.miles(int(r.get("puntaje", 0))), Idioma.t(String(FINALES.get(String(r.get("final", "")), r.get("final", "")))), int(r.get("semanas", 0))])
	lineas.append(Idioma.t("- Aprobación %s %% · caja %s · capital %s · cohesión %s") % [Tema.dec(float(r.get("aprobacion", 0.0))), Tema.dec(float(r.get("fiscal", 0.0))), Tema.dec(float(r.get("capital", 0.0))), Tema.dec(float(r.get("cohesion", 0.0)))])
	var cr: Dictionary = r.get("crisis", {})
	if not cr.is_empty():
		var decisiones := _decisiones(cr, leyes)
		lineas.append(Idioma.t("- Crisis: %s, %s%s") % [nombre_crisis(String(cr["tipo"]), leyes), Idioma.t(String(CALIDAD.get(String(cr.get("calidad", "")), ""))),
			(Idioma.t(" (la dejé correr sola)") if bool(cr.get("auto", false)) else (" (" + decisiones + ")" if decisiones != "" else ""))])
	lineas.append(Idioma.t("- Leyes aprobadas: %d · cartas jugadas: %d · obras: %d") % [int(r.get("leyes", 0)), int(r.get("cartas", 0)), int(r.get("obras", 0))])
	lineas.append("")
	lineas.append(Idioma.t("Código para comprobarlo en el juego (Desafío de la semana › Tabla): %s") % cod)
	return "\n".join(lineas)


static func _decisiones(cr: Dictionary, leyes: Dictionary) -> String:
	## Las decisiones de la sala de crisis en palabras cortas: «H+1 evacuar la costa, H+6 …» (texto corto de cada opción).
	var t: Dictionary = leyes.get("sala_crisis", {}).get("tipos", {}).get(String(cr.get("tipo", "")), {})
	var horas: Array = leyes.get("sala_crisis", {}).get("horas", [])
	var partes: Array[String] = []
	var ops: Array = cr.get("opciones", [])
	for i in range(mini(ops.size(), (t.get("etapas", []) as Array).size())):
		for o in t["etapas"][i]["opciones"]:
			if String(o["id"]) == String(ops[i]):
				var tx := Idioma.t(String(o.get("texto", o["id"])))
				partes.append("%s %s" % [String(horas[i]) if i < horas.size() else "", tx.left(1).to_lower() + tx.substr(1)])
	return ", ".join(partes)
