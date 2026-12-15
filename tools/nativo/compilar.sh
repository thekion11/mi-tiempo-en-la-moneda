#!/usr/bin/env bash
# Compila la extensión nativa opcional de la simulación (nativo/, docs/NATIVO.md) y la deja donde Godot la carga.
# Uso: bash tools/nativo/compilar.sh [plataforma] [objetivo ...] [-- opciones extra de scons]
#   bash tools/nativo/compilar.sh                                       # linux, template_debug y template_release
#   bash tools/nativo/compilar.sh windows template_release              # en Windows con MSVC; en Linux agrega -- use_mingw=yes
#   bash tools/nativo/compilar.sh android template_debug template_release -- arch=arm64   # necesita ANDROID_HOME con el NDK
# Necesita python3 con scons (pip install scons) y un compilador de C++17. Tras compilar copia nativo/nucleo.gdextension.plantilla
# a nativo/nucleo.gdextension (sin ese archivo Godot no carga nada y todo corre por GDScript). Corre luego `godot --headless --import`.
set -euo pipefail
RAIZ="$(cd "$(dirname "$0")/../.." && pwd)"
PLAT="${1:-linux}"
[ $# -gt 0 ] && shift
OBJ=()
while [ $# -gt 0 ] && [ "$1" != "--" ]; do OBJ+=("$1"); shift; done
[ "${1:-}" = "--" ] && shift
[ ${#OBJ[@]} -eq 0 ] && OBJ=(template_debug template_release)
bash "$RAIZ/tools/nativo/obtener_godot_cpp.sh"
command -v scons >/dev/null || python3 -m pip install --quiet scons
NUCLEOS="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)"
for o in "${OBJ[@]}"; do
	echo "== nativo: $PLAT $o"
	(cd "$RAIZ/nativo" && scons -j"$NUCLEOS" platform="$PLAT" target="$o" "$@")
done
cp "$RAIZ/nativo/nucleo.gdextension.plantilla" "$RAIZ/nativo/nucleo.gdextension"
ls -l "$RAIZ/nativo/bin"
