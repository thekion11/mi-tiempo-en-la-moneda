class_name FechaHistorica
extends RefCounted
## Fechas de los hechos de las épocas (data/epocas), con su precisión a la vista (semana del 29-dic, punto 65): 129 hechos traen la fecha
## marcada como aproximada (`precision_fecha`: solo se sabe el año o el mes; `fecha_aproximada`: el día es aproximado) y antes el juego
## los mostraba como si fueran exactos. Ahora van con «hacia» («around» en inglés) y solo con lo que se sabe: «hacia 1541» si la fecha es
## un año, «hacia mar 1541» si es un mes y, con un día aproximado, «hacia sep 1973» (el día no se muestra). Las fechas sin marca se
## muestran como siempre. Lo usan la Enciclopedia (FichaEnciclopedia), la cabecera de los eventos (RotuloOrigen), el aviso de memoria
## (HojaMemoria) y la línea de tiempo de la pantalla final. Solo presentación.


static func aproximada(ev: Dictionary) -> bool:
	## ¿El hecho (de data/epocas) o la marca `meta` de su evento traen la fecha como aproximada?
	var p: Variant = ev.get("precision_fecha")
	return bool(ev.get("fecha_aproximada", false)) or (p is String and String(p) != "")


static func de_meta(evt: Dictionary) -> bool:
	## ¿El evento del catálogo (EpocaEventos) trae `meta.fecha_aproximada`?
	return evt.get("meta") is Dictionary and bool((evt["meta"] as Dictionary).get("fecha_aproximada", false))


static func mes_anio(iso: String) -> String:
	## «mar 1541» desde AAAA-MM(-DD); el año solo si el mes no calza.
	var p := iso.split("-")
	if p.size() < 2 or not p[1].is_valid_int() or int(p[1]) < 1 or int(p[1]) > Barras.MESES.size():
		return p[0]
	return "%s %s" % [Idioma.t(String(Barras.MESES[int(p[1]) - 1])), p[0]]


static func texto(iso: String, aprox: bool) -> String:
	## «1 jun 1990», «abr 1990» o «1990»; aproximada, con «hacia» y sin el día. Un rango («1896/1901») u otro texto va tal cual.
	if iso.contains("/") or not iso.left(4).is_valid_int():
		return iso
	var n := iso.split("-").size()
	if aprox:
		return Idioma.t("hacia %s") % (iso.left(4) if n == 1 else mes_anio(iso))
	if n == 3:
		return Hitos.fecha_corta(iso)
	return mes_anio(iso) if n == 2 else iso


static func de_evento(ev: Dictionary) -> String:
	## La fecha de un hecho de data/epocas tal como se muestra.
	var f: Variant = ev.get("fecha")
	return texto(String(f), aproximada(ev)) if f is String else ""
