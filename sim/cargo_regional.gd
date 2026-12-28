class_name CargoRegional
extends RefCounted
## Cargo de quien encabeza una región según la fecha de la partida (regiones_voz.json › textos › cargo_antes): en la Colonia, hasta
## 1785, un corregidor; hasta el 13-jul-2021, un intendente nombrado por el Presidente; desde el 14-jul-2021, el gobernador regional electo (Ley 21.073).


static func gobernador(textos: Dictionary, fem: bool, fecha: String) -> String:
	## «Gobernador regional de {region}» o el cargo de antes que rija en `fecha` (ISO).
	for a in textos.get("cargo_antes", []):
		if fecha <= String(a["hasta"]):
			return String(a["gobernadora" if fem else "gobernador"])
	return String(textos.get("cargo_gobernadora" if fem else "cargo_gobernador", ""))
