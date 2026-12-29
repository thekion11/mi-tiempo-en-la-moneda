# Material rodante de la inauguración

Qué vehículo dibuja la animación de la inauguración para cada tipo de obra, y de dónde sale su aspecto.
El modelo está en `vehiculos.py` (genera `vehiculos.blend` aquí y `game/modelos/vehiculos.glb`, que carga el juego).

Las proporciones no son las reales: los coches son más cortos y algo más bajos para que el tren se lea desde la altura
de la cámara. Lo que sigue es el aspecto (colores, frente, puertas, número de coches).

| Tipo | Coches | Aspecto | Fuente |
|---|---|---|---|
| Metro (Línea 7 y líneas nuevas de Metro) | 6 en el juego; la L7 real tiene 5 | Acero inoxidable, frente negro, cuatro puertas por lado, franja del color de la línea | Alstom Metropolis AS-22-UTO: 5 coches, 102 m, sin conductor, 1.247 pasajeros (comunicado de Alstom, enero de 2026; Meganoticias 512766). **Real.** |
| Metro L8 y L9 | 6 | Igual que el de Metro | No hay material definido en público (solo licitaciones de ingeniería de 2021 y 2022). **Inventado.** |
| Tren de cercanías y tren a Valparaíso | 8 | Blanco, faldón y franja del color de la línea, dos puertas por lado, pantógrafo en el coche de cabeza | El tren Santiago–Valparaíso no tiene material decidido. **Inventado**, parecido a los automotores de EFE. |
| Tranvía | 4 cuerpos | Blanco, ventanas altas, frente del color de la línea, pantógrafo en cada cuerpo | **Inventado.** |
| Bus articulado o corredor | 3 cuerpos | Blanco con franja de la línea, dos puertas, ruedas a la vista | **Inventado.** |

Calidad liviana: cada coche lleva solo caja, banda de ventanas, franja y frente (26 a 64 caras por coche, contra 210 a
400 en la cercana). En la prueba de cuadros por segundo del 29-dic el modelo de Blender costó lo mismo que los coches
armados a mano (16,2 por segundo en promedio, en esta máquina sin tarjeta gráfica).
