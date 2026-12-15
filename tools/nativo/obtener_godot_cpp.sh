#!/usr/bin/env bash
# Descarga godot-cpp (enlaces C++ de GDExtension) en nativo/godot-cpp, fijado por etiqueta Y por commit.
# godot-cpp 10.x se versiona aparte de Godot y compila contra la API que se elija (api_version=4.7 en nativo/SConstruct);
# una extensión hecha para 4.7 funciona en 4.7.x y posteriores, no en anteriores. Ver docs/NATIVO.md.
# Uso: bash tools/nativo/obtener_godot_cpp.sh   (idempotente: si ya está en el commit fijado, no hace nada)
set -euo pipefail
ETIQUETA="10.0.1-stable"
COMMIT="7d69bf214ce5f4bd2a75ce9047f606bdd536e679"
URL="https://github.com/godotengine/godot-cpp"
RAIZ="$(cd "$(dirname "$0")/../.." && pwd)"
DEST="$RAIZ/nativo/godot-cpp"
if [ -d "$DEST/.git" ] && [ "$(git -C "$DEST" rev-parse HEAD)" = "$COMMIT" ]; then
	echo "godot-cpp ya está en $ETIQUETA ($COMMIT)"
else
	rm -rf "$DEST"
	git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$ETIQUETA" "$URL" "$DEST"
	REAL="$(git -C "$DEST" rev-parse HEAD)"
	if [ "$REAL" != "$COMMIT" ]; then
		echo "ERROR: la etiqueta $ETIQUETA apunta a $REAL y no al commit fijado $COMMIT" >&2
		rm -rf "$DEST"
		exit 1
	fi
	echo "godot-cpp $ETIQUETA ($COMMIT) en nativo/godot-cpp"
fi
touch "$DEST/.gdignore"  # Godot no debe escanear ni importar los JSON de la API
