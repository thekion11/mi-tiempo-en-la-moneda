class_name IntermediasUI
extends RefCounted
## Puente de la interfaz con el motor de las elecciones regionales y municipales de mitad de mandato (PR-19, pedido del
## usuario del 30-nov-2026: «las eleciones a miedo tiempo en base al servel»; diseño y API en
## docs/ELECCIONES_INTERMEDIAS.md §3). Lee `motor.intermedias` cuando el motor exista (sesión Leyes+ahorro); mientras
## no exista, proxima() y resultado() devuelven {} y el juego no muestra nada. `simular()` arma un resultado con la
## misma forma solo para las pruebas y las capturas: nunca entra a una partida real.

const _ALCALDIAS_STUB := {"arica": 4, "tarapaca": 7, "antofagasta": 9, "atacama": 9, "coquimbo": 15, "valparaiso": 38, "metropolitana": 52,
	"ohiggins": 33, "maule": 30, "nuble": 21, "biobio": 33, "araucania": 32, "losrios": 12, "loslagos": 30, "aysen": 10, "magallanes": 10}  # solo para simular(): el motor real las lee de data/ (Servel, RO 0156)


static func hay_motor(motor: MotorTurno) -> bool:
	return motor != null and "intermedias" in motor and motor.get("intermedias") != null


static func proxima(motor: MotorTurno) -> Dictionary:
	## {fecha_iso, turno, semanas_restantes, segunda_iso, turno_segunda} o {}.
	return motor.get("intermedias").proxima() if hay_motor(motor) else {}


static func resultado(motor: MotorTurno) -> Dictionary:
	return motor.get("intermedias").resultado() if hay_motor(motor) else {}


static func recien_resuelta(motor: MotorTurno, turno_cerrado: int) -> Dictionary:
	## El resultado si se resolvió al cerrar esa semana (primera o segunda vuelta): la noche electoral se abre una vez.
	var r := resultado(motor)
	if r.is_empty():
		return {}
	var t := int(r["turno"]) if r.has("turno") else int(motor.get("intermedias").turno_de(String(r["fecha_iso"])))  # sin `turno`, la semana de su fecha
	return r if t == turno_cerrado else {}


static func aviso(motor: MotorTurno) -> String:
	## Texto de la píldora del día desde `intermedias.avisar_semanas` semanas antes (8): «Elecciones regionales en 5 sem».
	var p := proxima(motor)
	if p.is_empty():
		return ""
	var n := int(p["semanas_restantes"])
	if n < 0 or n > int(motor.catalogo_leyes["intermedias"].get("avisar_semanas", 8)):  # revisión 22-dic (C8): el dato existía pero no se leía
		return ""
	return Idioma.t("Elecciones regionales esta semana") if n == 0 else Idioma.t("Elecciones regionales en %d sem") % n


static func simular(motor: MotorTurno, vuelta: int = 1) -> Dictionary:
	## Resultado de ejemplo con la forma de la API del motor (docs/ELECCIONES_INTERMEDIAS.md §3), sacado de la aprobación
	## regional y el piso de la partida, sin azar. Solo para pruebas y capturas.
	var pisos := motor.piso.pisos()
	var filas: Array = []
	var gob := 0
	var en_segunda := 0
	var alc := 0
	var total := 0
	for r in motor.regiones.catalogo:
		var id := String(r["id"])
		var aprob := float(motor.estado.aprobacion_regional.get(id, 40.0))
		var duro := float(pisos.get(id, 0.0))
		var ofi := clampf(aprob * 0.8 + duro * 0.2 + float(absi(hash(id)) % 7 - 3), 5.0, 80.0)
		var opo := (100.0 - ofi) * 0.62
		var otros := 100.0 - ofi - opo
		var g := "segunda_vuelta"
		var ganador := "oficialismo" if ofi >= opo else "oposicion"
		if maxf(ofi, opo) >= 40.0:
			g = ganador
		var segunda := {}
		if g == "segunda_vuelta" and vuelta == 2:  # en la primera vuelta aún no hay segunda votación
			var s_ofi := clampf(aprob + float(absi(hash(id + "2")) % 5 - 2), 20.0, 80.0)
			segunda = {"oficialismo": s_ofi, "oposicion": 100.0 - s_ofi, "ganador": "oficialismo" if s_ofi >= 50.0 else "oposicion"}
		var n := int(_ALCALDIAS_STUB.get(id, 10))
		var s := ofi / maxf(1.0, ofi + opo)
		var curva := pow(s, 1.5) / (pow(s, 1.5) + pow(1.0 - s, 1.5))
		var a := clampi(roundi(float(n) * curva * (ofi + opo) / 100.0), 0, n)
		if vuelta == 2 and g == "segunda_vuelta":
			g = String(segunda["ganador"])  # en la segunda votación la región ya tiene gobernador; `segunda` queda para mostrarla
		gob += 1 if g == "oficialismo" else 0
		en_segunda += 1 if g == "segunda_vuelta" else 0
		alc += a
		total += n
		filas.append({"id": id, "voto_oficialismo": ofi, "voto_oposicion": opo, "voto_otros": otros, "voto_duro": duro, "gobernador": g,
			"segunda": segunda, "alcaldias_oficialismo": a, "alcaldias_total": n})
	var frac := float(alc) / maxf(1.0, float(total))
	var ver := "ganada" if frac >= 0.5 else ("castigo" if frac < 0.35 else "empate")
	var signo := 1.0 if ver == "ganada" else (-1.0 if ver == "castigo" else 0.0)
	var efectos: Array = [] if signo == 0.0 or vuelta == 2 else [{"ind": "capital", "delta": 2.0 * signo, "por": ver},
		{"ind": "cohesion", "delta": 2.0 * signo, "por": ver}]
	return {"fecha_iso": "2028-10-29" if vuelta == 1 else "2028-11-26", "vuelta": vuelta, "turno": motor.estado.turno_actual, "regiones": filas, "aprobacion_nacional": motor.estado.ind("aprobacion"),
		"gobernadores_oficialismo": gob, "gobernadores_en_segunda": en_segunda, "gobernadores_total": filas.size(),
		"alcaldias_oficialismo": alc, "alcaldias_total": total, "veredicto": ver, "efectos": efectos}
