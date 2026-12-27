#!/usr/bin/env python3
"""Pone en data/propuestas.json los trazados limpios que calculó tools/trazados_limpios.gd (con «escribir»), sin tocar nada más
y con el mismo formato del archivo. Uso: python3 tools/aplicar_trazados.py RUTA/trazados_limpios.json"""
import json, sys
nuevos = json.load(open(sys.argv[1]))
d = json.load(open('data/propuestas.json'))
for p in d:
    for v in p['variantes']:
        v['trazado'] = nuevos['%s/%s' % (p['id'], v['id'])]
open('data/propuestas.json', 'w').write(json.dumps(d, ensure_ascii=False, indent=1))
