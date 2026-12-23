#!/usr/bin/env bash
# Ejecuta TODO lo que ejecuta el CI (.github/workflows/ci.yml): validadores de datos, todas las tests/test_*.gd y todos los fuzz de tools/fuzz_lista.txt (la regresión visual del CI es aparte y no bloqueante).
# Uso: tools/run_all_tests.sh [ruta_godot]    (por defecto `godot`; con GODOT=/ruta/godot también sirve)
# Termina con código distinto de 0 si algo falla y lista al final lo que falló.
cd "$(dirname "$0")/.." || exit 1
GODOT="${1:-${GODOT:-godot}}"
fallos=()
# Aislamiento: cada prueba corre con su propio XDG_DATA_HOME, así user:// (guardado.json, caché, última configuración) nunca es el del usuario
# ni el de otra prueba que corra en paralelo. Al final se comprueba que el guardado real del usuario no cambió.
REAL_DATOS="${XDG_DATA_HOME:-$HOME/.local/share}/godot/app_userdata"
firma_real() { find "$REAL_DATOS" -type f \( -name 'guardado*' -o -name 'ultima_config*' \) 2>/dev/null | sort | xargs -r sha256sum 2>/dev/null; }
FIRMA_ANTES="$(firma_real)"
AISLADO="$(mktemp -d)"
trap 'rm -rf "$AISLADO"' EXIT
aislado() { local d="$AISLADO/$1"; mkdir -p "$d"; shift; XDG_DATA_HOME="$d" "$@"; }
paso() { echo "== $1"; shift; "$@" || fallos+=("$1 $2 $3"); }
paso "validate_data" python3 tools/validate_data.py
paso "check_limits" python3 tools/check_limits.py
if command -v gdlint >/dev/null; then paso "gdlint" gdlint sim game; else echo "gdlint no instalado (pip install gdtoolkit==4.5.0): se omite"; fi
paso "check_constantes" python3 tools/check_constantes.py
paso "validate_tipos" python3 tools/validate_tipos.py
paso "check_presupuesto" python3 tools/check_presupuesto.py
paso "validar_textos" python3 tools/validar_textos.py
paso "check_entradas" python3 tools/check_entradas.py
paso "check_version" python3 tools/check_version.py
paso "api_documentada" python3 tools/generar_api.py --verificar
paso "test_validate" python3 tools/test_validate.py
paso "validar_metro" python3 tools/validar_metro.py --verificar
paso "validar_trenes" python3 tools/validar_trenes.py
paso "validar_escenarios" python3 tools/validar_escenarios.py
paso "ficha_escenario" python3 tools/ficha_escenario.py --verificar
paso "epocas" python3 tools/importar_epocas.py --verificar
paso "epocas_genericos" python3 tools/epocas_eventos_genericos.py
paso "epocas_cartas" python3 tools/epocas_cartas.py
paso "epocas_propias" python3 tools/epocas_propias.py
paso "informe_alcanzabilidad" python3 tools/informe_alcanzabilidad.py
"$GODOT" --headless --import --path . > /tmp/import.log 2>&1
grep -q "SCRIPT ERROR" /tmp/import.log && fallos+=("import con errores de script")
for f in tests/test_*.gd; do
  t=$(basename "$f" .gd)
  echo "== $t"
  aislado "$t" tools/correr_prueba.sh 480 "/tmp/$t.log" "$GODOT" --headless --path . -s "$f" || fallos+=("$t")
done
# Los fuzz salen de tools/fuzz_lista.txt, la misma lista que lee el CI
while IFS= read -r linea; do
  case "$linea" in ''|'#'*) continue;; esac
  echo "== $linea"
  nombre=$(basename "${linea%% *}" .gd)
  aislado "$nombre" tools/correr_prueba.sh 900 "/tmp/$nombre.log" "$GODOT" --headless --path . -s $linea || fallos+=("$nombre")
done < tools/fuzz_lista.txt
[ "$(firma_real)" = "$FIRMA_ANTES" ] || fallos+=("la suite modificó el guardado real del usuario en $REAL_DATOS")
if [ ${#fallos[@]} -gt 0 ]; then
  echo "FALLARON: ${fallos[*]}"
  exit 1
fi
echo "TODO EN VERDE"
