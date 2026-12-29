# Plan y estado: «Pendientes NO cubiertos por la lista de los bots»

Fuente: `docs/Pendientes_no_cubiertos.pdf` (corte del 05-12-2026, PR #144). Rama de trabajo: `claude/pendientes-no-cubiertos`, con un commit por tarea.
Leyenda: ✅ hecho · 🟡 hecho en parte o con una condición · 👤 depende del dueño o de alguien externo.

## Bloque 1: decisiones del dueño (2)
| Ítem | Estado | Dónde |
|---|---|---|
| D30 Armar pantallas actualizándolas en el lugar | 👤 Análisis con opciones y recomendación (B ahora, C después de medir). No se tocó código | `docs/DECISIONES_D30_D31.md` |
| D31 Montaje visual 3D | 👤 Evaluación vista por vista; se recomienda no hacerlo antes de la Beta. Ninguna prueba sin el visto bueno del dueño | `docs/DECISIONES_D30_D31.md` |

## Bloque 2: tareas humanas o externas (8)
👤 Las 8 quedan con un kit de apoyo y un criterio de cierre en `docs/KIT_TAREAS_HUMANAS.md`.

## Bloque 3: issues abiertos de GitHub (18)
| Issue | Estado | Commit o prueba |
|---|---|---|
| #98 Partido nuevo con 0 parlamentarios | ✅ Ya estaba (#135, #137); ahora con prueba de regresión | `tests/test_regresion_03dic.gd` |
| #99 Acceso directo a «Transporte público» | ✅ Botón en el mapa | `tests/test_accesos_mapa.gd` |
| #100 Acceso directo a Mundo, también en campaña | ✅ Botón «Mundo» en el mapa; en campaña conviven Campaña y Mundo | `tests/test_accesos_mapa.gd` |
| #101 Firma presidencial animada | ✅ La rúbrica se traza al promulgar. El veto (Art. 73) queda fuera: necesita una decisión de diseño | `tests/test_firma_ley.gd` |
| #102 Ley de Presupuestos anual | ✅ Ya estaba (V3-02, #142, y eventos de decisión anual) | `tests/test_ley_presupuestos.gd` |
| #103 Zoom a 8x | ✅ Ya estaba (#129) | `tests/test_mapa_zoom.gd` |
| #104 Umbral >50 % o rotulado | ✅ Rotulado: la regla real es >50 % (Art. 26); lo que pasa de ahí es margen de dificultad | `tests/test_umbral_rotulado.gd` |
| #105 Quórum de interpretativas y control obligatorio del TC | ✅ 4/7 verificado en BCN; el control preventivo es obligatorio para LOC e interpretativas | `tests/test_puntaje_tc.gd` |
| #106 Atrás de Android cierra overlays | ✅ Ya estaba; faltaba la ficha del gabinete | `tests/test_atras.gd` |
| #107 Reducir movimiento en `mapa_decor.gd` | ✅ Ya estaba (#127) | `tests/test_feriados_mapa.gd` |
| #108 Autoguardado al ir a segundo plano | ✅ Ya estaba (`main.gd` guarda en APPLICATION_PAUSED) | `tests/test_segundo_plano.gd` |
| #109 Respaldo y renombrado en Windows | ✅ Revisado el código de Godot (borra el destino y luego mueve); se recupera el .tmp huérfano | `tests/test_guardado_seguro.gd` |
| #110 Carta «Gira presidencial» | ✅ `pol_gira_presidencial` | `tests/test_alcaldias_gira.gd` |
| #111 Alcaldías en la ficha regional y 2 cartas de alcaldes | ✅ | `tests/test_alcaldias_gira.gd` |
| #112 Feriados y Fiestas Patrias en el mapa vivo | ✅ Banderas, luces y fuegos; evento con opción de gasto | `tests/test_feriados_mapa.gd` |
| #113 Trenes de EFE en Transporte | ✅ 8 servicios en 3 ciudades y los ascensores de Valparaíso (29-dic-2026: Santiago–Chillán y Teleférico Bicentenario con fuente oficial) | `tests/test_trenes.gd`, `tools/validar_trenes.py` |
| #114 Pruebas de regresión de los 3 primeros fallos | ✅ Comprobadas con mutación (fallan si se revierte el arreglo) | `tests/test_regresion_03dic.gd` |
| #115 Video de 60 s y capturas | 🟡 Capturas y video borrador generados; la música definitiva depende de la tarea humana 2 | `tests/captura_pendientes.gd`, `tests/grabar_video_fondo.gd` |

Los issues no se cierran desde aquí: cerrarlos es visible para otros y queda a confirmación del dueño.

## Bloque 4: catálogo de 240 ideas (opcionales)
🟡 Estado ítem por ítem en `docs/TRIAJE_IDEAS_PDF.md`: 34 resueltas o verificadas en esta tanda; el resto queda como pendiente opcional, priorizable por el dueño.

## Fondo Audiovisual (postulación hacia julio de 2027)
✅ `docs/fondo/POSTULACION_FONDO_AUDIOVISUAL.md` (bases 2027 leídas, modalidad recomendada, presupuesto, cronograma, pitch y lista de control), `docs/fondo/MATERIALES.md`, `docs/fondo/FUENTES_OFICIALES.md` y `docs/fondo/GUION_VIDEO_60S.md`.
