# Informe de bots

Generado por `tests/informe_bots.gd` (n = 30 partidas por política, semillas 9000+). Políticas: pasivo (no juega), azar, humano (casual: ~80 % de las semanas, hasta 3 cartas, decide bien el 70 % de las veces), codicioso (valor inmediato), completo (suma asesores, coalición, delegación e internos), experto (completo con decisiones óptimas).

| política | gana 1.ª elección | cae en crisis (de los electos) | completa mandato | aprobación final | puntaje mediano | decisiones por partida | el Congreso aprueba | gana la 2.ª elección (tras oposición) |
|---|---|---|---|---|---|---|---|---|
| pasivo | 0 % | 0 % | 0 % | 0.0 | 0 | 13 | – | 0 % |
| azar | 63 % | 16 % | 53 % | 32.3 | 1589 | 69 | 71 % | 93 % |
| humano | 93 % | 18 % | 77 % | 40.1 | 1483 | 94 | 73 % | 100 % |
| codicioso | 100 % | 17 % | 83 % | 38.8 | 1561 | 98 | 73 % | 100 % |
| completo | 100 % | 3 % | 97 % | 50.9 | 1743 | 102 | 86 % | 100 % |
| experto | 100 % | 3 % | 97 % | 52.5 | 1789 | 102 | 87 % | 100 % |

## R1-equilibrio (22-dic-2026): antes y después

Medido con `tests/medir_equilibrio.gd` (20 partidas por política, semillas 5000 a 5019, las mismas antes y después). «Antes» = main 92b8adf0; «antes, bots nuevos» = main con los bots de esta rama (pesan la probabilidad de aprobar las leyes, guardan capital y el completo publica en redes), para separar el efecto de los bots del efecto del juego. Aprobación = mediana de la aprobación final de los electos. Congreso = proyectos de la mano aprobados en el gobierno.

| política | dificultad | gana (antes → después) | crisis de los electos | aprobación final | Congreso aprueba | antes, bots nuevos (crisis · aprobación · Congreso) |
|---|---|---|---|---|---|---|
| azar | normal | 55 % → 55 % | 9 % → 55 % | 44,6 → 25,8 | 88,8 % → 69,9 % | 9 % · 44,6 · 88,8 % |
| humano | normal | 85 % → 85 % | 0 % → 18 % | 52,0 → 38,1 | 91,5 % → 69,7 % | 6 % · 53,0 · 93,2 % |
| codicioso | normal | 95 % → 95 % | 0 % → 16 % | 59,0 → 43,0 | 93,5 % → 72,5 % | 0 % · 60,8 · 93,6 % |
| completo | normal | 95 % → 95 % | 0 % → 11 % | 77,2 → 47,3 | 92,5 % → 86,0 % | 0 % · 69,0 · 93,1 % |
| legislador | normal | 95 % → 95 % | 0 % → 5 % | 44,4 → 41,0 | 80,9 % → 68,4 % | 0 % · 47,3 · 78,6 % |
| azar | fácil | 100 % → 90 % | 0 % → 6 % | 55,1 → 43,6 | 92,8 % → 77,2 % | 0 % · 55,1 · 92,8 % |
| humano | fácil | 100 % → 100 % | 0 % → 0 % | 63,6 → 50,4 | 94,5 % → 81,2 % | 0 % · 60,5 · 94,6 % |
| codicioso | fácil | 100 % → 100 % | 0 % → 5 % | 61,4 → 49,0 | 94,2 % → 79,6 % | 0 % · 60,5 · 94,9 % |
| humano | difícil | 45 % → 45 % | 22 % → 44 % | 39,9 → 25,7 | 89,2 % → 60,5 % | 44 % · 34,0 · 89,3 % |
| codicioso | difícil | 55 % → 55 % | 9 % → 27 % | 50,8 → 26,3 | 90,1 % → 61,1 % | 0 % · 49,8 · 92,8 % |

Metas de la ronda:
- Congreso en partida normal 60-75 %: 70-73 % (humano, codicioso, legislador); el completo, con coalición, 86 %. Composición (misma partida, capital y cohesión 50, ley simple): mayoría propia 100 %, bancada media 86 %, fragmentada 0 %; aliados satisfechos 39 % → 100 % (`tests/test_congreso_banda.gd`).
- Crisis del jugador casual en normal 10-20 %: 18 % (con semillas 6000-6059, 15 %). Codicioso 16 %, completo 11 %.
- Fácil, el azar gana 70-90 %: 90 % (87 % con 30 partidas).
- Completo sobre codicioso a lo más ~8 puntos: 4,3 (antes 18,2). Sin coalición el completo queda igual que el codicioso: la ventaja que sigue es la coalición, que la ronda pide que pese.
- Agenda: legislador ≥ codicioso − 5: −2,0 (antes −14,6).
- Logros: bono una sola vez (modo «unico»).
- Difícil quedó más exigente que antes en el gobierno (casual 44 % de crisis, codicioso 27 %), aun después de suavizar sus multiplicadores.
