class_name AvisoTextos
extends RefCounted
## R1-pantallas (22-dic-2026): textos armados en código que antes mezclaban idiomas en inglés porque se juntaban piezas en
## español después de traducir («Promise nacional», «costs 1 moves», «1 senadores»). Cada variante es una frase entera con su
## propia clave en game/i18n/en.po. Solo presentación.


## Texto que va dentro de un paréntesis: sus propios paréntesis pasan a comas, así no quedan anidados
## («su partido (Ejército, Comandancia en Jefe)» y no «(Ejército (Comandancia en Jefe))»).
static func sin_parentesis(t: String) -> String:
	return t.replace(" (", ", ").replace("(", "").replace(")", "")


## Movimientos con su número: «1 mov.» / «3 mov.» (en inglés «1 move» / «3 moves»).
static func movs(n: int) -> String:
	return Idioma.t("1 mov.") if n == 1 else Idioma.t("%d mov.") % n


## Aviso al jugar una promesa: `region` es el nombre de la región elegida ("" = reparte en todo el país).
## R2-interfaz: con `con_cifra` falso (la jugada ya muestra el cambio real en las barras y el número flotante) va sin cifra: un solo
## número por jugada.
static func promesa(region: String, delta: float, con_cifra: bool = true) -> String:
	if not con_cifra:
		return Idioma.t("Promesa nacional. Toca el mapa para dirigir la próxima") if region == "" else Idioma.t("Promesa en %s.") % Idioma.t(region)
	if region == "":
		return Idioma.t("Promesa nacional: +%s de aprobación. Toca el mapa para dirigir la próxima") % Tema.dec(delta)
	return Idioma.t("Promesa en %s: +%s de aprobación") % [Idioma.t(region), Tema.dec(delta)]
