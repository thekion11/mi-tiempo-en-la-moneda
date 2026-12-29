# Deporte, ciencia y cultura que se notan

Pedido del dueño (23-dic-2026): «la inversion de deporte, ciencias y cultura debe notarse, eventos de eso, campeonatos de deportes, poder ser
sede con todo lo que conlleva». Diseño: canal del juego, `disenos/deporte-ciencia-cultura.md` (24-dic-2026). Decisión: `docs/DECISIONES.md`.

Código: `sim/motor_vitrina.gd` (`motor.mod.vitrina`), `game/componentes/panel_vitrina.gd` (Gestión › «Vitrina»). Datos:
`data/leyes.json › vitrina`, cartas con `area` en `data/cartas_curadas.json` (`vit_*`), eventos con `area` en `data/eventos.json`
(`evt_vit_*`), índices en `data/leyes.json › indices_sociales` y `data/indicadores_reales.json`. Prueba: `tests/test_vitrina.gd`.
Medición: `godot --headless --path . -s tools/medir_vitrina.gd -- 4`. Capturas: `tests/captura_vitrina.gd`.

## Lo que vive el jugador

- **Cartas:** cuatro por área (deporte, ciencia, cultura). Cuestan caja y dejan una consecuencia meses después (20 a 60 semanas): las medallas
  del plan de alto rendimiento llegan al año; los polideportivos, el estadio, los museos, el centro antártico, las salas y el patrimonio son
  obras con su inauguración.
- **La sede:** el ministro de Deporte pide respaldar una candidatura (evento de siempre). Respaldarla abre la carpeta y, por capítulos, el
  voto, las obras, la apertura, la medalla, las cuentas y lo que queda a las 26 semanas (parque vivo, a medias o elefante blanco).
  Declinarla puede traer «la cancha con candado».
- **La carpeta del jugador** (`sim/sede_juegos.gd`, repaso del 29-dic-2026): «Construir todo nuevo» (`elefante: true`) lleva al elefante
  blanco si después los recintos pasan a los municipios (`evt_vit_sede_medias › ramas`, con `cadena: jugador`); la carpeta del ministro
  sigue mirando su propia decisión (`cadena: ministro`). Con «Recintos desmontables» no hay recintos que pasar a los municipios:
  `evt_vit_sede_medias` no llega (rama con evento vacío, `recintos: desmontables`). Con «Residencias universitarias que ya existen»
  el cobro de la primera parte no dice que la villa empieza (`textos › primera_parte_sin_villa`). En los Juegos Universales la hoja
  muestra el costo total, lo que paga tu mandato (`cobro_mandato`) y el resto como lo que falta para terminarlos, fuera de este
  mandato; el juego no lo cobra a nadie (decisión abierta del dueño, docs/DECISIONES.md).
- **Fechas reales** (solo en el primer gobierno de 2026): eclipse anular del 6-feb-2027, Juegos Mundiales de Olimpiadas Especiales
  Santiago 2027, Chile invitado de honor en Frankfurt 2027 y las primeras observaciones de prueba del ELT en 2029. Cada una con su fuente.
- **Sueltos:** la clasificación, la campeona que vende completos, la investigadora que se va, la puerta de la Antártica, el humorista,
  el teatro que se llueve y el carnaval.
- **Temporadas:** cada área rinde cada 26 semanas (más un azar propio de hasta 12 y un desfase): un campeonato, el año de los laboratorios
  o la temporada cultural. Lo notorio sale como aviso breve; todo queda en «Vitrina».

- Los cuatro hechos con fecha real salen como pantalla con decisión solo si su área está en «Se nota» o más el día que ocurren; si no, llegan como aviso breve sin efecto (`sin_inversion`; docs/DECISIONES.md, ajuste del 25-dic-2026).

## Reglas (`data/leyes.json › vitrina`)

- `nivel`: parte en 50, de 0 a 100. +4 por carta del área, +6 por obra del área inaugurada, +2 por decisión de un evento del área que pone
  plata, +0,6 por semana con presupuesto extra al ministerio del área. Baja 0,1 por semana hasta 30. Tramos: Olvidado, Se las arregla (35),
  Se nota (55), Orgullo nacional (75). Al cruzar «Se nota» por primera vez en el mandato sale un aviso breve.
- `indices_por_area`: cada carta del área deja ese impulso en su índice (actividad física 0,35 puntos; gasto en I+D 0,008 % del PIB;
  participación cultural 0,3 puntos), con el rezago y el desgaste del índice (20 y 26 semanas). No se suma dos veces con la categoría.
- `temporadas`: resultado = nivel + 10 (deporte, si se ganó la sede hace menos de 78 semanas) ± 15. Cada tramo da aprobación (de −0,5 a
  +2,5) y logros (0 a 3). Los tramos con `aviso` salen como aviso breve.
- `fichas_por_pantalla`: cada pantalla de un evento de estas áreas gasta 1 ficha del cupo compartido (sim/ritmo_eventos.gd), para no
  sumar eventos de pantalla al mandato.
- Sin azar propio: el ruido sale de la semilla (`Huella.fnv32`); la misma partida y el replay dan lo mismo. Unas pocas sumas por semana.
- Épocas: el nivel y lo invertido siguen; no hay temporadas ni índices (no se inventan hechos) y los eventos con fecha de hoy no entran.

## Contrato con el informe del legado

Los ocho ids y las firmas de `docs/INDICES_SOCIALES.md` no cambian. Hay dos índices más con el mismo formato (`actividad_fisica`,
`gasto_id`). `motor.mod.indices.efectos_carta(categoria, es_ley, area = "")`: con el `area` de la carta (campo `area` de la carta) incluye lo
de su área. `motor.mod.indices.en_camino(id)`: impulso que todavía no llega. `motor.mod.vitrina.vista()`: por área, nivel, tramo, inicio,
cartas, decisiones, obras, caja usada, logros, índice, impulso en camino e hitos del gobierno en curso.

## Pendiente (etapa 2 del diseño)

La carpeta de candidatura como carta interactiva (recintos, villa, sedes, quién paga), los cinco tipos de sede con voto, sobrecosto, retorno
en impuestos (11 %) y legado a las 26 y 78 semanas, y los puntos de la Ley de Presupuestos por área. Esperan la carta interactiva de la
reforma de reelección, que el diseño pide reutilizar.
