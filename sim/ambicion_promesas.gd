class_name AmbicionPromesas
extends RefCounted
## §R13 (revisión del 23-dic-2026; evaluación 2, «Promesas de campaña: 72 → elegir su ambición con costo y premio explícitos»): en la
## campaña eliges cómo prometes: promesas pequeñas (rinden menos aprobación en la campaña y, si quedan pendientes, cuestan menos al
## evaluar el legado), medianas (como siempre) o grandes (rinden más y cuestan más). Cada promesa guarda la ambición con que se hizo
## («ambicion»), así que cambiarla a mitad de campaña solo cambia las que vienen. Sin elegir, medianas (los bots no eligen: mismo
## balance que antes). Cifras en data/leyes.json › promesas_ambicion. La elección es una entrada «ext» del módulo «cmpd».

static func cfg(m: MotorTurno) -> Dictionary:
	return m.catalogo_leyes.get("promesas_ambicion", {})


static func nivel(m: MotorTurno) -> String:
	## Ambición vigente para las promesas nuevas.
	return String(m.estado.extra.get("promesas_ambicion", cfg(m).get("defecto", "")))


static func _de(m: MotorTurno, n: String) -> Dictionary:
	return (cfg(m).get("niveles", {}) as Dictionary).get(n, {})


static func mult_aprobacion(m: MotorTurno) -> float:
	## Cuánto rinde en aprobación una promesa nueva (1 sin la sección).
	return float(_de(m, nivel(m)).get("aprobacion", 1.0))


static func peso_pendientes(m: MotorTurno) -> float:
	## Promesas pendientes contadas con el costo de su ambición (una mediana pesa 1; sin la sección, el número de pendientes).
	var w := 0.0
	for p in m.estado.promesas_pendientes():
		w += float(_de(m, String(p.get("ambicion", ""))).get("costo", 1.0))
	return w


static func fijar(m: MotorTurno, n: String) -> Dictionary:
	## Cambia la ambición de las promesas que vienen. Solo en campaña y con un nivel conocido.
	if not (cfg(m).get("niveles", {}) as Dictionary).has(n):
		return {"ok": false, "razon": "ambicion_desconocida"}
	if m.estado.etapa != "campana":
		return {"ok": false, "razon": "solo_en_campana"}
	m.estado.extra["promesas_ambicion"] = n
	m.estado.registrar_accion("promesas_ambicion", {"nivel": n}, true)
	return {"ok": true, "nivel": n}
