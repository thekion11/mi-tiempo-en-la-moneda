# Modelos 3D de referencia

Archivos HTML autocontenidos (Three.js desde CDN) que se abren en cualquier navegador. No forman parte del juego en Godot
(la carpeta `recursos/` tiene `.gdignore`); se guardan como fuente para otras versiones del juego o para material de difusión.

- `nucleo-banos-universal.html`: el modelo original del núcleo de baños universal con visión de género (planta abierta sin puerta
  exterior, pasillo de 1,8 m, 4 lavamanos sin contacto, 5 cabinas de piso a cielo con luz de libre/ocupado, cabina accesible y
  familiar con mudador). Se conserva tal como se aprobó; no se edita.
- `banos-dos-modelos-cuatro-versiones.html`: el mismo núcleo y el baño tradicional separado, cada uno en cuatro estados
  (bien hecho, recorte de presupuesto, sobreprecio, abandono). Es la referencia de los eventos «Baños en estaciones de Metro».

Dentro del juego, la maqueta se dibuja con `game/componentes/banos_3d.gd` y `game/componentes/banos_piezas.gd`.
