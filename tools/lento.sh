# uso: lento.sh <arbol> <iteraciones>: frena a propósito cada semana
python3 - "$1" "$2" <<'P'
import sys,re
p=sys.argv[1]+'/sim/motor_turno.gd'; s=open(p).read()
m=re.search(r'^func terminar_turno\([^\n]*\n',s,re.M)
s=s[:m.end()]+f'\tvar _frena := 0.0\n\tfor _k in range({sys.argv[2]}):\n\t\t_frena += sqrt(float(_k))\n'+s[m.end():]
open(p,'w').write(s)
P
