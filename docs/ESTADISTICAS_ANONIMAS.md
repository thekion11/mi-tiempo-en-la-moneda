# Estadísticas anónimas: qué se guarda y qué no

Punto 10 de `/mnt/project-files/fondo-audiovisual/06-cambios-al-juego-para-postular.md` (datos de uso anónimos y opcionales para mostrar tracción en la postulación al Fondo de Fomento Audiovisual). Pedido del dueño, 15-dic-2026: «cuando las revises, comparas y pues haces las mejoras necesarias». Registro en `docs/DECISIONES.md` §R9-STEAM.

## Qué es

Un **contador local**: el juego anota en el equipo del jugador cuántas veces pasa cada cosa. No hay cuentas, ni registros por sesión, ni red (salvo el envío opcional de abajo, que viene apagado y sin servidor).

| Archivo | Dónde | Qué contiene |
| --- | --- | --- |
| `estadisticas.json` | carpeta de datos del juego (`user://`, la misma de los guardados; en Windows `%APPDATA%\Presidente de Chile\`) | solo los conteos de la tabla siguiente |
| `estadisticas_exportadas.json` | misma carpeta | se crea solo al pulsar «Exportar (JSON)» |

Está **aparte** de las partidas guardadas (`partida.json`, ranuras), de la colección de finales y logros (`coleccion.json`) y de las métricas de prueba (`metricas_prueba.json`, §DY). Borrar cualquiera de esos no toca los otros.

## Qué se guarda

| Campo | Significado |
| --- | --- |
| `partidas_empezadas` | partidas nuevas (cualquier camino: afiliación, partida rápida, desafío). Continuar un guardado no cuenta. |
| `partidas_terminadas` | veces que se llegó a una pantalla de fin (derrota electoral, caída del gobierno o fin del mandato). Cada fin de periodo cuenta una sola vez aunque la pantalla se vuelva a abrir. |
| `mandatos_cerrados` | de esas, las que terminaron el mandato completo. |
| `desenlaces` | `{id: veces}` para los 26 desenlaces de `data/leyes.json › desenlaces`. |
| `logros` | `{id: veces}` para los 28 logros para rejugar de `data/leyes.json › logros_carrera` (las veces que un fin de periodo cumplió el logro, no solo la primera). |
| `logros_gobierno` | `{id: veces}` para los 10 logros del gobierno (`data/leyes.json › logros`) desbloqueados en esa partida. |

Las partidas «con trucos» (consola de pruebas) no suman, igual que en la colección.

## Qué NO se guarda (ni se envía)

- Nombre del jugador, nombre o sigla del partido, personaje, respuestas del test ideológico.
- La semilla, el historial de decisiones o cualquier parte de la partida guardada.
- Fechas, horas o duración de las sesiones.
- Identificadores del equipo o del sistema (ID del dispositivo, modelo, sistema operativo, IP, idioma).
- Nada del contenido de la pantalla ni de los archivos del jugador.

El archivo se lee de forma defensiva: si alguien agrega otros campos a mano, se descartan; si está dañado, el contador parte de cero.

## Dónde se ve y cómo se exporta

- **Colección › Estadísticas** (galería «Finales y logros» del menú) y **Ajustes › Ver estadísticas** abren la pantalla de estadísticas: tres cifras grandes (partidas empezadas, terminadas y mandatos completos), los finales y logros alcanzados con cuántas veces (los no alcanzados no se nombran, para no adelantar sorpresas) y el estado del permiso para compartir.
- **Exportar (JSON)** copia el resumen al portapapeles y lo deja en `estadisticas_exportadas.json`. El resumen agrega el nombre y la versión del juego y los totales de cada catálogo («5 de 26 finales»), listo para adjuntar a la postulación o pegar en una planilla.

Ejemplo de exportación:

```json
{
	"juego": "Mis Años en La Moneda",
	"version": "0.9.5",
	"formato": 1,
	"nota": "Conteos anónimos y locales, sin datos personales ni identificadores del equipo.",
	"partidas_empezadas": 12,
	"partidas_terminadas": 8,
	"mandatos_cerrados": 3,
	"desenlaces_distintos": 5, "desenlaces_total": 26,
	"logros_distintos": 4, "logros_total": 28,
	"logros_gobierno_distintos": 6, "logros_gobierno_total": 10,
	"desenlaces": {"popular": 2, "derrota": 4},
	"logros": {"idolo": 2},
	"logros_gobierno": {"primer_anio": 7}
}
```

## Envío a un servidor: listo, pero apagado

- **Ajustes › «Compartir estadísticas anónimas»** viene **desactivado**. Al encenderlo aparece una tarjeta de consentimiento que dice exactamente qué se enviaría y qué no; solo «Acepto compartir» lo activa. «No, gracias» lo deja apagado. Apagarlo no pide nada.
- La dirección de destino está en `project.godot › [estadisticas] envio/url` y **viene vacía**. Sin URL (o si no empieza con `https://`) `Estadisticas.enviar()` no hace nada, aunque el jugador haya aceptado. Hoy no se envía nada a ningún lado.
- Si algún día hay servidor: con permiso y URL, al terminar cada partida se hace un `POST` con JSON que lleva **solo** `formato`, `version` y los seis campos de conteo de la tabla de arriba (`Estadisticas.carga_envio()`). Sin reintentos ni respuesta guardada. Antes de configurar la URL hay que actualizar `docs/POLITICA_PRIVACIDAD.md` (responsable, finalidad, plazo de conservación) y revisarla con asesoría legal.

## Código y pruebas

- `game/componentes/estadisticas.gd`: conteo, lectura defensiva, exportación, permiso y envío.
- `game/componentes/panel_estadisticas.gd`: la pantalla, el bloque de Ajustes y la tarjeta de consentimiento.
- Ganchos: `Main._iniciar_campana` (partida empezada), `PantallaFin` (fin de periodo, a través de `Coleccion.registrar_partida › periodo_nuevo`), `GaleriaFinales` y `PantallaAjustes` (botones).
- `tests/test_estadisticas_steam.gd`: conteos, sin doble conteo, archivo dañado, exportación sin datos personales, nada se envía sin permiso y URL, consentimiento (rechazar, aceptar, apagar) y botones de 44 px.
- No toca `sim/`, `data/` ni la huella: es solo presentación.
