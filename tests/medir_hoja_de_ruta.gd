extends SceneTree
## Medición de la hoja de ruta (§HR) con bots: un mandato completo por semilla y por camino (y su variante del nivel 3), contra no elegir
## ninguno. El bot juega como siempre («codicioso»); además, cada semana sin paso en curso empieza el siguiente de su camino y, si el
## camino está trabado (condición del último paso), sigue por las ramas abiertas. Imprime medias por camino: aprobación media del gobierno
## y final, caja, cohesión, capital, desempleo, crecimiento, leyes, pasos hechos y caminos completos. No es una prueba (no falla).
## Uso: godot --headless --path . -s tests/medir_hoja_de_ruta.gd -- [semillas] [politica]

const CONFIGS := ["ninguno", "estado:a", "estado:b", "emprende:a", "emprende:b", "regiones:a", "regiones:b", "acuerdo:a", "acuerdo:b"]
const RAMAS := ["vida", "tranquilos", "mundo"]


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 10
	var pol := String(a[1]) if a.size() > 1 else "codicioso"
	var datos := Datos.cargar_todo()
	print("config,semillas,gobiernos,aprob_media,aprob_final,fiscal,cohesion,capital,desempleo,crecimiento,leyes,pasos,completos")
	for cfg in CONFIGS:
		var tot := {}
		var gob := 0
		for s in range(n):
			var r := _partida(datos, 9100 + s, pol, String(cfg))
			if r.is_empty():
				continue
			gob += 1
			for k in r:
				tot[k] = float(tot.get(k, 0.0)) + float(r[k])
		var f := func(k: String) -> float: return float(tot.get(k, 0.0)) / float(maxi(1, gob))
		print("%s,%d,%d,%.2f,%.2f,%.1f,%.1f,%.1f,%.2f,%.2f,%.1f,%.1f,%.2f" % [cfg, n, gob, f.call("ap_media"), f.call("ap_final"), f.call("fiscal"), f.call("cohesion"),
			f.call("capital"), f.call("desempleo"), f.call("crecimiento"), f.call("leyes"), f.call("pasos"), f.call("completo")])
	quit(0)


func _elegir(m: MotorTurno, camino: String, variante: String) -> void:
	var hr := m.mod.ruta
	if not hr.abierta() or hr.activo() != "":
		return
	var orden: Array = []
	if camino != "":
		orden.append_array(hr.pasos_de(camino).filter(func(id: String) -> bool: return not (int(hr.paso(id)["nivel"]) == 3 and not id.ends_with(variante))))
	for r in RAMAS:
		orden.append_array(hr.pasos_de(r))
	for id in orden:
		if hr.estado_de(String(id)) in ["disponible", "detenido"] and bool(hr.iniciar(String(id))["ok"]):
			return


func _partida(datos: Dictionary, semilla: int, pol: String, cfg: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][rng.randi_range(0, 2)])
	var m := Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Medición", "MED", "metropolitana", resp, datos["ideologia"]))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, pol, rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, pol, rng):
		return {}
	var partes := cfg.split(":")
	var camino := "" if cfg == "ninguno" else partes[0]
	var variante := "" if cfg == "ninguno" else partes[1]
	var suma := 0.0
	var semanas := 0
	var ciclo := m.estado.ciclo
	var ultimo := {}
	while m.estado.etapa == "gobierno" and m.estado.ciclo == ciclo:
		if cfg != "ninguno":
			_elegir(m, camino, variante)
		Bots.jugar_turno(m, pol, rng)
		suma += m.estado.ind("aprobacion")
		semanas += 1
		ultimo = {"ap_final": m.estado.ind("aprobacion"), "fiscal": m.estado.ind("fiscal"), "cohesion": m.estado.ind("cohesion"), "capital": m.estado.ind("capital"),
			"desempleo": m.economia.valor("desempleo"), "crecimiento": m.economia.valor("crecimiento"), "leyes": float(Desenlaces.leyes_del_periodo(m).size()),
			"pasos": float(m.mod.ruta.hechos().size()), "completo": 1.0 if camino != "" and m.mod.ruta.hechos().has(String(m.mod.ruta.pasos_de(camino)[-1])) else 0.0}
		m.terminar_turno()
	ultimo["ap_media"] = suma / float(maxi(1, semanas))
	return ultimo
