class_name Epoca
extends RefCounted
## Motor de épocas, primer bloque (docs/EPOCAS.md, docs/DECISIONES.md §FD Fase 6, 22-dic-2026): lee los paquetes de época de data/epocas/
## (generados por tools/importar_epocas.py desde el dataset de 13 épocas y 79 gobiernos) y arma, para un gobierno, un escenario del
## formato ya existente (docs/ESCENARIOS.md): quita los 15 partidos del juego y agrega los bandos de la época, cada uno basado en el partido
## del juego de ideología más cercana, con sus escaños escalados al Congreso del juego. Bloque 2: empieza en el gobierno y trae los hechos
## del gobierno como eventos programados dentro del escenario (sim/epoca_eventos.gd, sim/escenario_eventos.gd), sin los eventos con fecha
## de 2025-2026. El escenario viaja en partido.escenario como cualquier otro: si data/epocas cambia, el guardado se reproduce igual.
## Bloque 3 (para que no se sienta como 2026): el calendario de la época (`calendario.inicio_mandato` = el inicio del gobierno, con la misma
## regla de fechas parciales que sus hechos; EscenarioCalendario) y los eventos genéricos de hoy fuera (`quitar_eventos`: los de
## indice.json › escenario.eventos_genericos cuyo «desde» es posterior al año en que empieza el gobierno; tools/epocas_eventos_genericos.json),
## y los anclados a una fecha civil (Fiestas Patrias, Cuenta Pública…) en esa fecha de la época (`mover_eventos`; EpocaEventos.fechas_fijas).
## Congreso de la época (EscenarioCamaras.de_epoca): las cámaras del régimen (los bandos reparten la misma fracción que hoy) o, en la
## Colonia, las juntas y el régimen militar, «sin_congreso» (se gobierna por decreto). Mazo por época: las cartas posteriores al inicio del gobierno fuera (`quitar_cartas`, o la lista blanca `conservar_cartas` si es más
## corta: indice.json › escenario.cartas, copia de tools/epocas_cartas.json; cartas_fuera), con el piso del mazo de EscenarioCartas para
## que la mano nunca quede corta, y las cartas y eventos genéricos escritos para la época (`cartas` y `eventos`; EpocaPropias).
## data/epocas/ está fuera de Datos.cargar_todo y de la huella.
## Personas reales: los paquetes solo traen nombres de personas fallecidas hace 5 años o más (corte 2026-12-22); el resto ya viene como
## descripción neutra. Nombres de partido: `nombres_reales` (por omisión true) usa los nombres históricos de los bandos; con false, nombres
## genéricos («Bancada 3 (Oposición)»). Decisión pendiente del dueño (docs/EPOCAS.md). Todo es determinista: sin azar ni reloj.

const CARPETA := "res://data/epocas/"
const PREFIJO := "ep_"

static var _cache: Dictionary = {}


static func indice() -> Dictionary:
	## Índice de épocas y gobiernos (data/epocas/indice.json) con la configuración del escenario; {} si no está.
	return _leer("indice")


static func cargar(id: String) -> Dictionary:
	## Paquete de una época por su id («transicion_1990_hoy»); {} si no existe en el índice.
	for e in indice().get("epocas", []):
		if String(e.get("id", "")) == id:
			return _leer(id)
	return {}


static func gobierno(epoca: Dictionary, gob_id: String) -> Dictionary:
	## Gobierno de la época por su id; {} si no está.
	for g in epoca.get("gobiernos", []):
		if String(g.get("id", "")) == gob_id:
			return g
	return {}


static func epoca_de(gob_id: String) -> Dictionary:
	## Paquete de la época que contiene el gobierno `gob_id` (recorre el índice); {} si ninguna lo tiene.
	for e in indice().get("epocas", []):
		for g in e.get("gobiernos", []):
			if String(g.get("id", "")) == gob_id:
				return cargar(String(e["id"]))
	return {}


static func _leer(nombre: String) -> Dictionary:
	if not _cache.has(nombre):
		var ruta := CARPETA + nombre + ".json"
		var v: Variant = Datos.leer_json(ruta) if FileAccess.file_exists(ruta) else null
		_cache[nombre] = v if v is Dictionary else {}
	return _cache[nombre]


static func a_escenario(datos: Dictionary, epoca: Dictionary, gob_id: String, nombres_reales := true) -> Dictionary:
	## Escenario (formato de docs/ESCENARIOS.md) para el gobierno `gob_id` de `epoca`; {} si el gobierno no existe.
	## Pasa Escenario.errores(esc, datos) para los 79 gobiernos (tests/test_epocas.gd).
	var g := gobierno(epoca, gob_id)
	if g.is_empty():
		return {}
	var cfg: Dictionary = indice().get("escenario", {})
	var r := Escenario.reglas(datos)
	var bandos: Array = []
	for b in g.get("bandos", []):
		bandos.append((b as Dictionary).duplicate(true))
	var genericos := 0
	while bandos.size() < int(r.get("min_partidos", 0)):
		bandos.append(_generico(cfg, genericos))
		genericos += 1  # un gobierno con un solo bando suma «Independientes» sin escaños (docs/EPOCAS.md)
	var cam := _pesos(bandos, "escanos_camara", [])
	var sen := _pesos(bandos, "escanos_senado", cam)
	var unidos := _recortar(bandos, cam, sen, int(r.get("max_partidos", 0)), cfg)
	bandos = unidos[0]
	cam = unidos[1]
	sen = unidos[2]
	var quitar: Array = []
	for p in datos.get("coalicion", []):
		quitar.append(String(p["id"]))
	var camaras := EscenarioCamaras.de_epoca(datos, cfg, epoca, g)  # Congreso de la época: cámaras del régimen o sin Congreso (decreto)
	var tp := EscenarioCamaras.totales_partidos(datos, camaras)  # lo que reparten los bandos: la fracción de hoy de cada cámara
	var esc_sen := _repartir(sen, int(tp["senado"]))
	var esc_cam := _repartir(cam, int(tp["camara"]))
	var agregar: Array = []
	var usados := {"id": {}, "sigla": {}, "nombre": {}}
	for i in range(bandos.size()):
		agregar.append(_partido(datos, bandos[i], i, esc_sen[i], esc_cam[i], usados, cfg, r, nombres_reales))
	var apoyo := EscenarioApoyo.de_bandos(cfg, gob_id, bandos, agregar)  # bandos del gobierno histórico más contentos al entrar a tu coalición, los de oposición menos
	var desde := String(g["desde"]).left(4)
	var hasta := String(g["hasta"]).left(4)
	var vals := {"gobernante": String(g["gobernante"]["nombre"]), "periodo": desde if desde == hasta else desde + "-" + hasta,
		"epoca": String(epoca.get("titulo", ""))}
	var con_congreso := not camaras.has(EscenarioCamaras.SIN)
	var esc := {
		"formato": String(r.get("formato", "")), "version": int(r.get("version", 0)),
		"id": _id(PREFIJO + String(g["id"]).trim_prefix("gob_"), {}, cfg),
		"titulo": _texto(String(cfg.get("titulo", "")).format(vals), int(r.get("max_titulo", 0)), r),
		"autor": _texto(String(cfg.get("autor", "")), int(r.get("max_autor", 0)), r),
		"descripcion": _texto(String(cfg.get("descripcion" if con_congreso else "descripcion_sin_congreso", "")).format(vals), int(r.get("max_descripcion", 0)), r),
		"ficcion": false,
		"partidos": {"quitar": quitar, "agregar": agregar},
		"quitar_eventos_reales": true,  # las leyes y hechos con fecha de 2025-2026 no caben en otra época (EscenarioEventos)
	}
	if not apoyo.is_empty():
		esc[EscenarioApoyo.CAMPO] = apoyo
	esc.merge(camaras)  # «congreso» o «sin_congreso» (EscenarioCamaras); nada si las cámaras son las de hoy
	if cfg.get("inicio") is String:
		esc["inicio"] = String(cfg["inicio"])  # se vive el gobierno desde La Moneda (InicioEscenario, Fase 4)
	var inicio := EscenarioCalendario.iso(EpocaEventos._dias(String(g["desde"]), cfg.get("eventos", {})))  # mismo día 1 que sus hechos
	if inicio != String(datos["leyes"]["calendario"]["fecha_inicio_mandato"]):
		esc["calendario"] = EpocaCascara.calendario(datos, cfg, g, inicio)  # fechas de la época y duración real del gobierno (R2)
	var dl := EscenarioCalendario.datos_con(datos, esc)  # datos con el mandato de la época: los días y semanas de lo que sigue se miden en él
	var fcas := EpocaCascara.eventos_fuera(datos, cfg, int(inicio.left(4)))
	var fuera := genericos_fuera(datos, cfg, int(inicio.left(4)), anios_mandato(g)) + fcas
	if esc.has("calendario"):  # eventos anclados a una fecha civil: a esa fecha de la época, o fuera si cae después del mandato
		var ff := EpocaEventos.fechas_fijas(dl, cfg, inicio, fuera)
		fuera = ff[1]
		EpocaEventos.desde_el_fin(datos, dl, cfg, ff[0], fuera)  # la elección presidencial, contada desde el fin real (R1 · E6)
		EpocaEventos.en_curso(dl, cfg, inicio, ff[0], fuera, fcas)  # al azar desde el año de su «desde» (el terremoto de 1965 con Frei)
		if not (ff[0] as Dictionary).is_empty():
			esc["mover_eventos"] = ff[0]
	if not con_congreso:  # sin Congreso: fuera las acusaciones, las votaciones de la oposición y los que la clasificación marca «con_congreso»
		var mv: Dictionary = esc.get("mover_eventos", {})  # (presupuesto y elección presidencial, R1-dictadura): sin repetir y sin moverlos
		for id in EscenarioCamaras.eventos_con_congreso(datos) + Array((cfg.get("eventos_genericos", {}) as Dictionary).get("con_congreso", [])):
			mv.erase(String(id))
			if not fuera.has(String(id)):
				fuera.append(String(id))
		if esc.has("mover_eventos") and mv.is_empty():
			esc.erase("mover_eventos")
	CrisisLargas.enteras(datos, fuera)  # una crisis larga entra o sale completa (§C5-3)
	if not fuera.is_empty():
		esc["quitar_eventos"] = fuera  # bloque 3: eventos genéricos que nombran cosas posteriores al inicio del gobierno
	var propias := EpocaPropias.cartas(dl, cfg, g, r)  # cartas escritas para la época, con su vigencia: van en el escenario (EscenarioCartasPropias)
	var pozos := EscenarioCartasPropias.pozos({EscenarioCartasPropias.CAMPO: propias, EscenarioCalendario.CAMPO: esc.get(EscenarioCalendario.CAMPO, {})},
		datos["leyes"])  # llenan el piso antes que el juego (con vigencia, solo los años que cubren)
	var cartas := cartas_fuera(datos, cfg, int(inicio.left(4)), fuera, pozos, not con_congreso)  # sin Congreso, fuera las cartas que lo suponen
	if not cartas.is_empty():  # mazo por época: cartas posteriores al inicio del gobierno, con el piso del mazo, en la lista más corta
		var lc := EscenarioCartas.lista_corta(datos, cartas)  # quitar_cartas o, si quedan menos, conservar_cartas (las épocas antiguas)
		esc[String(lc[0])] = lc[1]
	var evs := EpocaEventos.eventos(dl, epoca, g, cfg, r)  # bloque 2: los hechos del gobierno como eventos programados
	evs.append_array(EpocaPropias.eventos(dl, cfg, g, inicio, evs, r))  # eventos genéricos escritos para la época (sim/epoca_propias.gd)
	if not propias.is_empty():
		esc[EscenarioCartasPropias.CAMPO] = propias
	evs = EpocaRamas.aplicar(cfg, evs, r)  # ramas de los hechos: más caminos y consecuencias en cadena (sim/epoca_ramas.gd, ronda 2)
	if not evs.is_empty():
		esc["eventos"] = evs
	var hs := EpocaModos.historia_siguiente(datos, epoca, g)  # lo que vino después, para la pantalla final (sim/epoca_modos.gd)
	if hs != "":
		esc[EscenarioModos.HISTORIA] = hs
	var eco := EpocaEconomia.campo(datos, epoca, g, cfg, r, int(inicio.left(4)))  # economía de la época (sim/epoca_economia.gd)
	if not eco.is_empty():
		esc[EscenarioEconomia.CAMPO] = eco
	var leg := EpocaLegitimidad.campo(dl, epoca, g, cfg, r)  # régimen sin elecciones: legitimidad en vez de aprobación (sim/epoca_legitimidad.gd)
	if not leg.is_empty():
		esc[EscenarioLegitimidad.CAMPO] = leg
	var cas := EpocaCascara.campo(datos, cfg, g, int(inicio.left(4)), not con_congreso)  # cáscara de la época: gabinete, territorio, sistemas, elenco
	if not cas.is_empty():
		esc[EscenarioCascara.CAMPO] = cas
	var fin := EpocaCascara.finales(dl, cfg, g, inicio, r) if esc.has("calendario") else []  # finales históricos evitables (golpe, plebiscito…)
	if not fin.is_empty():
		esc[EscenarioFinales.CAMPO] = fin
	EpocaMecanica.aplicar(dl, g, cfg, r, esc)  # mecánica propia de la época: el medidor (sim/epoca_mecanica.gd, ronda 2), contra el mandato real
	return esc


static func genericos_fuera(datos: Dictionary, cfg: Dictionary, anio: int, anios := 0) -> Array:
	## Ids de los eventos del juego cuyo «desde» (indice.json › escenario.eventos_genericos, copia de la clasificación curada) es posterior a
	## `anio`, o cuyo «mandato_anios» no es el largo del gobierno (`anios`, años cumplidos; 0 = no se mira), en el orden del catálogo. Los que
	## no tienen año son atemporales y se quedan.
	var gen: Dictionary = cfg.get("eventos_genericos", {})
	var desde: Dictionary = gen.get("desde", {})
	var largo: Dictionary = gen.get("mandato_anios", {})
	var out: Array = []
	for ev in datos.get("eventos", []):
		var id := String(ev["id"])
		if (desde.has(id) and int(desde[id]) > anio) or (anios > 0 and largo.has(id) and int(largo[id]) != anios):
			out.append(id)
	return out


static func cartas_fuera(datos: Dictionary, cfg: Dictionary, anio: int, eventos_fuera: Array, pozos_propias: Array = [], sin_congreso := false) -> Array:
	## Ids de las cartas del juego que no entran en un gobierno que empieza en `anio`, en el orden del catálogo: las de «desde» posterior
	## (indice.json › escenario.cartas, copia de tools/epocas_cartas.json) y las que se desbloquean con un evento que la partida no tiene
	## (los de `eventos_fuera` y los de fecha real de hoy, que quita `quitar_eventos_reales`), salvo las que vuelven por el piso del mazo
	## (EscenarioCartas.reservar: las de uso libre más antiguas que hagan falta). Las que no tienen año son atemporales y se quedan.
	## `sin_congreso`: también las que suponen un Congreso en funciones (indice.json › escenario.cartas.con_congreso), que el piso no devuelve.
	var desde: Dictionary = (cfg.get("cartas", {}) as Dictionary).get("desde", {})
	var fijas := {}
	if sin_congreso:
		for id in (cfg.get("cartas", {}) as Dictionary).get("con_congreso", []):
			fijas[String(id)] = true
	var sin_evento := {}
	for id in eventos_fuera:
		sin_evento[String(id)] = true
	for ev in datos.get("eventos", []):
		if (ev as Dictionary).get("meta") is Dictionary and (ev["meta"] as Dictionary).has("fecha_real"):
			sin_evento[String(ev["id"])] = true
	var out: Array = []
	for c in datos.get("cartas", []):
		var id := String(c["id"])
		var ev: Variant = (c["disponibilidad"] as Dictionary).get("evento") if c.get("disponibilidad") is Dictionary else null
		if (desde.has(id) and int(desde[id]) > anio) or (ev != null and sin_evento.has(String(ev))) or fijas.has(id):
			out.append(id)
	return EscenarioCartas.reservar(datos, out, desde, pozos_propias, fijas)  # las cartas propias de la época cuentan para el piso (ronda 2)


static func anios_mandato(g: Dictionary) -> int:
	## Años cumplidos entre el inicio y el fin del gobierno (1990-03-11 a 1994-03-11: 4; 1994 a 2000: 6), con fechas parciales tal cual.
	var desde := String(g.get("desde", ""))
	var hasta := String(g.get("hasta", ""))
	var n := int(hasta.left(4)) - int(desde.left(4))
	return n - 1 if hasta.substr(5) < desde.substr(5) else n


static func _generico(cfg: Dictionary, n: int) -> Dictionary:
	var gen: Dictionary = (cfg.get("generico", {}) as Dictionary).duplicate(true)
	var peso := float(gen.get("peso", 0))
	return {"id": String(gen.get("id", "independientes")) + ("" if n == 0 else str(n)), "nombre": gen.get("nombre", ""), "sigla": gen.get("sigla", ""),
		"ideologia": gen.get("ideologia", {}), "posicion": gen.get("posicion", ""), "region_fuerte": gen.get("region_fuerte", ""),
		"escanos_senado": peso, "escanos_camara": peso, "peso_pct": peso, "lider": null}


static func _num(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))


static func _pesos(bandos: Array, clave: String, respaldo: Array) -> Array:
	## Peso de cada bando en una cámara. Si más de la mitad de los bandos trae escaños y suman más de 0, se usan los escaños (un bando
	## sin escaños, como las Fuerzas Armadas de 1990, queda en 0). Si no, el Senado copia los pesos de la Cámara (`respaldo`) y la Cámara
	## usa peso_pct; si tampoco hay, partes iguales.
	var conocidos := 0
	var suma := 0.0
	for b in bandos:
		if _num(b.get(clave)):
			conocidos += 1
			suma += maxf(float(b[clave]), 0.0)
	var out: Array = []
	if conocidos + conocidos > bandos.size() and suma > 0.0:
		for b in bandos:
			out.append(maxf(float(b[clave]), 0.0) if _num(b.get(clave)) else 0.0)
		return out
	if not respaldo.is_empty():
		return respaldo.duplicate()
	var suma_pct := 0.0
	for b in bandos:
		var p := maxf(float(b["peso_pct"]), 0.0) if _num(b.get("peso_pct")) else 0.0
		out.append(p)
		suma_pct += p
	if suma_pct <= 0.0:
		out.clear()
		for _b in bandos:
			out.append(1.0)
	return out


static func _repartir(pesos: Array, total: int) -> Array:
	## Resto mayor: reparte `total` escaños según `pesos`; empates por orden. Si todos los pesos son 0, partes iguales.
	var w := 0.0
	for p in pesos:
		w += float(p)
	var ps: Array = pesos.duplicate()
	if w <= 0.0:
		ps.fill(1.0)
		w = float(ps.size())
	var base: Array = []
	var resto: Array = []
	var asignados := 0
	for i in range(ps.size()):
		var cuota := float(ps[i]) * float(total)
		var entero := floori(cuota / w)
		base.append(entero)
		resto.append([cuota - float(entero) * w, i])
		asignados += entero
	resto.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	for k in range(total - asignados):
		base[int(resto[k % resto.size()][1])] += 1
	return base


static func _recortar(bandos: Array, cam: Array, sen: Array, maximo: int, cfg: Dictionary) -> Array:
	## Con más bandos que el máximo de partidos se quedan los de más peso en la Cámara (empates por orden) y el resto se une en «Otros
	## bandos» (pesos sumados, ideología promedio ponderada). Devuelve [bandos, cam, sen] en el orden original.
	if maximo <= 0 or bandos.size() <= maximo:
		return [bandos, cam, sen]
	var orden: Array = range(bandos.size())
	orden.sort_custom(func(a: int, b: int) -> bool: return float(cam[a]) > float(cam[b]) or (float(cam[a]) == float(cam[b]) and a < b))
	var quedan := {}
	for k in range(maximo - 1):
		quedan[int(orden[k])] = true
	var nb: Array = []
	var nc: Array = []
	var ns: Array = []
	var otros: Dictionary = (cfg.get("otros", {}) as Dictionary).duplicate(true)
	var sueltos: Array = []
	var oc := 0.0
	var os := 0.0
	for i in range(bandos.size()):
		if quedan.has(i):
			nb.append(bandos[i])
			nc.append(cam[i])
			ns.append(sen[i])
		else:
			sueltos.append(i)
			oc += float(cam[i])
			os += float(sen[i])
	var eco := 0.0
	var inst := 0.0
	for i in sueltos:
		var peso := float(cam[i]) if oc > 0.0 else 1.0  # ponderada por la Cámara; sin peso, promedio simple
		eco += float(bandos[i]["ideologia"].get("eco", 0.0)) * peso
		inst += float(bandos[i]["ideologia"].get("inst", 0.0)) * peso
	var div := oc if oc > 0.0 else float(sueltos.size())
	otros["ideologia"] = {"eco": eco / div, "inst": inst / div}
	otros["lider"] = null
	nb.append(otros)
	nc.append(oc)
	ns.append(os)
	return [nb, nc, ns]


static func _base_cercana(datos: Dictionary, ide: Dictionary) -> String:
	## Partido del juego con la ideología más cercana (distancia en eco e inst); empates por orden de data/coalicion.json.
	var mejor := ""
	var dist := INF
	for p in datos.get("coalicion", []):
		var pi: Dictionary = p.get("ideologia", {})
		var de := float(pi.get("eco", 0.0)) - float(ide.get("eco", 0.0))
		var di := float(pi.get("inst", 0.0)) - float(ide.get("inst", 0.0))
		var d := de * de + di * di
		if d < dist:
			dist = d
			mejor = String(p["id"])
	return mejor


static func _partido(datos: Dictionary, b: Dictionary, i: int, sen: int, cam: int, usados: Dictionary, cfg: Dictionary, r: Dictionary, reales: bool) -> Dictionary:
	var ide := {}
	for eje in ["eco", "inst"]:
		ide[eje] = clampf(float((b.get("ideologia", {}) as Dictionary).get(eje, 0.0)), -1.0, 1.0)
	var bloque := String((cfg.get("alias_bloque", {}) as Dictionary).get(String(b.get("posicion", "")), b.get("posicion", "")))
	var n := {"n": i + 1, "bloque": bloque}
	var sigla := _sigla(String(b.get("sigla", "")) if reales else String(cfg.get("sigla_generica", "")).format(n), String(b.get("nombre", "")), usados["sigla"], r)
	var nombre := _unico(_texto(String(b.get("nombre", "")) if reales else String(cfg.get("nombre_generico", "")).format(n), int(r.get("max_nombre", 0)), r), usados["nombre"], r)
	var lider: Variant = b.get("lider")
	var lider_txt := _texto(String(lider), int(r.get("max_alias", 0)), r) if lider is String else ""
	if lider_txt == "":
		lider_txt = _texto(String(cfg.get("lider_neutro", "")).format({"sigla": sigla}), int(r.get("max_alias", 0)), r)
	var region := String(b.get("region_fuerte", ""))
	var regiones := {}
	for reg in datos.get("regiones", []):
		regiones[String(reg["id"])] = true
	if not regiones.has(region):
		region = String((cfg.get("generico", {}) as Dictionary).get("region_fuerte", ""))
	var p := {"id": _id(PREFIJO + String(b.get("id", "")), usados["id"], cfg), "basado_en": _base_cercana(datos, ide), "nombre": nombre, "sigla": sigla,
		"alias_bloque": _texto(bloque, int(r.get("max_nombre", 0)), r), "ideologia": ide, "region_fuerte": region, "lider_nombre": lider_txt,
		"escanos_senado": sen, "escanos_camara": cam}
	p.merge(EpocaBandoListas.de(datos, b))  # lo que el bando pide y rechaza, no lo del partido de hoy en que se basa (ids que el juego no tiene, fuera)
	return p


static func _id(bruto: String, usados: Dictionary, cfg: Dictionary) -> String:
	## Id con el patrón de escenario (minúsculas, números y «_», largo máximo de la configuración) y sin repetir.
	var largo := int(cfg.get("largo_id", 0))
	var limpio := ""
	for c in bruto.to_lower():
		limpio += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "_"
	var base := limpio.left(largo)
	var id := base
	var k := 2
	while usados.has(id):
		var suf := "_" + str(k)
		id = base.left(largo - suf.length()) + suf
		k += 1
	usados[id] = true
	return id


static func _sigla(bruta: String, nombre: String, usadas: Dictionary, r: Dictionary) -> String:
	## Sigla que calza con el patrón de reglas.json (mayúsculas y números, de 2 al máximo) y no se repite (cambia el final por un número).
	var largo := int(r.get("max_sigla", 0))
	var re := RegEx.new()
	re.compile("[^A-ZÁÉÍÓÚÑ0-9]")
	var s := re.sub(bruta.to_upper(), "", true).left(largo)
	if s.length() < 2:
		var ini := ""
		for w in nombre.split(" ", false):
			ini += w.left(1)
		s = re.sub(ini.to_upper(), "", true).left(largo)
	while s.length() < 2:
		s += "X"
	var base := s
	var k := 2
	while usadas.has(s):
		var suf := str(k)
		s = base.left(largo - suf.length()) + suf
		k += 1
	usadas[s] = true
	return s


static func _texto(t: String, maximo: int, r: Dictionary) -> String:
	## Texto apto para un escenario: sin las marcas prohibidas de reglas.json (corchetes y llaves pasan a paréntesis), sin caracteres de
	## control ni invisibles y cortado en una palabra si pasa del máximo.
	var s := t.replace("[", "(").replace("]", ")").replace("{", "(").replace("}", ")")
	for p in r.get("prohibido_en_textos", []):
		var q := String(p)
		var i := s.to_lower().find(q)
		while i >= 0:
			s = s.substr(0, i) + s.substr(i + q.length())
			i = s.to_lower().find(q)
	var limpio := ""
	for i in range(s.length()):
		var u := s.unicode_at(i)
		var invisible: bool = u < 32 or (r.get("caracteres_invisibles", []) as Array).any(func(par: Array) -> bool: return u >= int(par[0]) and u <= int(par[1]))
		limpio += " " if invisible else s[i]
	limpio = limpio.strip_edges()
	if maximo > 0 and limpio.length() > maximo:
		var corte := limpio.left(maximo - 1)
		var esp := corte.rfind(" ")
		corte = (corte.left(esp) if esp > 0 else corte).strip_edges()
		var par := corte.rfind(" (")
		if corte.count("(") > corte.count(")") and par > 0:
			limpio = corte.left(par).strip_edges()  # sin un paréntesis abierto: «Fuerzas Armadas (Pinochet, …» queda «Fuerzas Armadas»
		else:
			limpio = corte + "…"
	return limpio


static func _unico(nombre: String, usados: Dictionary, r: Dictionary) -> String:
	## Nombre sin repetir (sin distinguir mayúsculas): agrega « (2)», « (3)»… cortando lo necesario para no pasar del máximo.
	var maximo := int(r.get("max_nombre", 0))
	var n := nombre
	var k := 2
	while usados.has(n.to_lower()):
		var suf := " (%d)" % k
		n = nombre.left(maximo - suf.length()).strip_edges() + suf
		k += 1
	usados[n.to_lower()] = true
	return n
