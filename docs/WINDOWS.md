# Versión para Windows

Segunda plataforma del juego (ampliación autorizada el 1-dic-2026, `docs/DECISIONES.md` §CE). Android sigue siendo la plataforma principal y la referencia de rendimiento y de la maqueta (U1). En escritorio el juego usa un **formato horizontal** (ventana de 1280×720 por defecto, redimensionable; `docs/DECISIONES.md` §CF): con la ventana ancha ve el mapa grande a la izquierda y las cartas a la derecha; si la ventana queda más alta que ancha, vuelve al formato de teléfono. Las pantallas se rediseñan por etapas.

## Qué se genera
Cada ejecución del flujo **Windows (instalador y portable)** deja el artefacto `presidente-windows` con:
| Archivo | Para qué |
|---|---|
| `Mi-Tiempo-en-La-Moneda-Setup-<versión>.exe` | Instalador en español: instala sin permisos de administrador (o para todos los usuarios si se elige), accesos directos, desinstalador en «Aplicaciones» |
| `Mi-Tiempo-en-La-Moneda-<versión>-portable.zip` | El `.exe` solo, sin instalar |
| `SHA256SUMS.txt` | Sumas de verificación para comprobar la descarga |

El `.exe` lleva icono, versión, descripción y copyright en sus Propiedades, y los datos del juego adentro.

## Cómo obtenerlo
- **Versión publicada (permanente):** al crear una etiqueta `vX.Y.Z` (p. ej. `v0.9.0`), el flujo publica una versión en GitHub → **Releases** con el instalador, el portable y las sumas. Si el nombre trae un guion (`0.9.0-prueba1`) se marca como versión preliminar.
- **Versión de prueba:** GitHub → **Actions** → «Windows (instalador y portable)» → **Run workflow** (o se genera sola con cada cambio relevante en `main`) → abre la ejecución y baja el artefacto (dura 30 días).

## Qué trae para el jugador de escritorio
- **Atajos de teclado:** `Esc` = botón Atrás de Android; `F11` o `Alt+Enter` = pantalla completa (se recuerda para la próxima vez; si ya hay otra ventana abierta con el mismo guardado, el juego lo avisa) (`game/componentes/atajos_escritorio.gd`, prueba `tests/test_atajos_escritorio.gd`). En la pantalla del día: `1` a `5` eligen carta, `←` y `→` la cambian, `Enter` la juega, `D` la delega y `Espacio` termina la semana; no actúan con un evento, votación, tutorial o panel abierto (`game/componentes/atajos_dia.gd`, prueba `tests/test_atajos_dia.gd`).
- **Aviso en el instalador:** primera página con el aviso de ficción satírica, la privacidad (sin conexión, sin datos) y la edad recomendada (`tools/windows/aviso.txt`).
- **Prueba de humo en el CI:** el `.exe` exportado debe arrancar y cerrar sin error o el flujo falla.

## Verificado en el binario (1-dic-2026)
Se descargó el artefacto del CI y se inspeccionó: ejecutable de 64 bits con icono, información de versión (FileVersion, ProductName, CompanyName, copyright), manifiesto y los datos del juego embebidos (128 MB el `.exe`, 41 MB el instalador). Falta probar el instalador en un Windows limpio.

## Build de evaluación para el Fondo Audiovisual (15-dic-2026, `docs/DECISIONES.md` §FC)
- **Versión visible:** en el menú (arriba a la derecha) y al final de Ajustes, leída de `project.godot`.
- **Partida de muestra (año 3):** botón del menú; abre una partida en la semana 128 del gobierno sin tocar la del jugador (`muestras/partida_anio3.json`, incluida en el preset).
- **Modo captura para el video:** `--modo-captura` en el acceso directo, o 7 toques sobre la versión en Ajustes. Guion en `docs/VIDEO_CAPTURA.md`.
- **Descarga sin cuenta:** los artefactos de Actions piden iniciar sesión en GitHub. Para el jurado sirve una versión publicada en **Releases** (crear la etiqueta `vX.Y.Z`; el repositorio es público) o la página de itch.io. Al 15-dic-2026 no hay ninguna versión publicada.

## Para que sea realmente «oficial»: firma de código
Sin firma, Windows SmartScreen muestra «Windows protegió su PC / editor desconocido». Es normal y no es un virus, pero no es un lanzamiento oficial. Opciones:
1. **Certificado de firma de código** (OV o EV) de una autoridad certificadora; los EV evitan SmartScreen de inmediato y los OV lo hacen con reputación. Costo anual del orden de cientos de dólares (verificar precios vigentes).
2. **Microsoft Store**: se publica un paquete firmado por Microsoft y no hay aviso de SmartScreen; requiere cuenta de desarrollador (pago único, de unos 19 USD para personas; verificar) y empaquetar como MSIX (no incluido aún).
3. **Servicios de firma administrados** (p. ej. Azure Trusted Signing): su disponibilidad depende del país y del tipo de cuenta; verificar para Chile.

**Decisión del dueño (8-dic-2026, §EF punto 11, «11 a»):** la firma de código se compra **después, si el juego gana el fondo**. Hasta entonces el instalador sale sin firmar (con el aviso de SmartScreen) y el editor declarado es «The Kion» (§EF punto 10).

Con un certificado `.pfx`, solo hay que crear dos secretos en GitHub (Settings → Secrets and variables → Actions): `WINDOWS_CERT_PFX_BASE64` (el .pfx en base64) y `WINDOWS_CERT_PASSWORD`. El flujo firma el `.exe` y el instalador y lo verifica. No se ha probado con un certificado real: la primera vez revisa el registro del paso «Firma de código».

## Antes de publicarlo
- El nombre del editor ya es «The Kion» (ver DECISIONES §EF punto 10); el nombre del juego es «Mis Años en La Moneda».
- Medir rendimiento en un PC real y revisar la política de privacidad y el aviso de ficción satírica (`docs/POLITICA_PRIVACIDAD.md`, `docs/COMPLIANCE_CHILE_ONU.md`), que aplican igual.
- Probar el instalador en un Windows limpio (instalar, abrir, desinstalar). Lo único verificado hasta ahora es que el CI compila y empaqueta.

## Compilarlo en tu PC
Con Godot 4.7.2 y sus plantillas de exportación, y rcedit configurado en Editor Settings (`export/windows/rcedit`):
```
godot --headless --import --path .
godot --headless --path . --export-release "Windows" build/windows/mi-tiempo-en-la-moneda.exe
```
Para el instalador: Inno Setup 6 y `ISCC /DAppVersion=<versión> tools\windows\presidente.iss`.

## Pendientes
Lo que falta de la versión de escritorio (rediseño de pantallas, ajustes, firma, pruebas en un PC real) está registrado en `docs/PENDIENTES_USUARIO.md` (E1 a E16). La investigación de qué consideran los desarrolladores al pasar un juego de móvil a PC está en `docs/INVESTIGACION_PORT_PC.md`.
