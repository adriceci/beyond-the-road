# HUD y menú de pausa

**Fecha:** 30-12-2026
**Estado:** Diseño aprobado por el usuario. Implementado; pendiente de evaluación manual.
**Relacionado con:** apartado 16 del [GDD](GDD.md) y [dirección visual](art-direction.md)

## Regla general

El suelo es el protagonista. El centro de la pantalla queda libre y cada dato aparece solo cuando sirve para decidir algo. No se dibuja nada que el juego todavía no tenga: combustible, marchas, daños, brújula y minimapa quedan fuera.

## Conduciendo

- **Ruedas:** el vehículo visto desde arriba. Una palabra resume la rueda que peor está: Firme, Blando, Se hunde o Patina. Si alguna pisa un charco, se antepone «En agua». Los límites están en `scripts/ui/wheel_gauge.gd`.
- **Velocidad**, en km/h.
- **Carga del vehículo**, si lleva algo.
- **Bajar**, solo con el vehículo parado.

## A pie

- **Barra de 9 huecos**, uno por cada número del teclado. Cada hueco puede llevar una herramienta; los que no la tienen se ven vacíos.
- **Rueda del ratón:** hacia arriba, la herramienta siguiente; hacia abajo, la anterior. Se salta los huecos vacíos y da la vuelta. No cambia mientras se trabaja.
- **Punto central** y anillo de avance mientras se trabaja.
- **Bajo el nombre de la herramienta**, lo que hace falta saber de lo que se señala: peso de los trozos, altura del corte o estado de la roca.
- **Carga** de la mochila y la pala, y la del vehículo si está cerca.
- **Acciones posibles ahora**, con su tecla. Los clics se dibujan como un ratón con el botón en oscuro.

## Encargos

- **Arriba a la izquierda**, solo el nombre del destino con su distancia y la tecla que abre el portafolios. Lo que falta por entregar se ve en el portafolios. Si no queda nada pendiente, no se ve.
- **Marca en el borde** hacia el destino: arriba si está delante, a los lados si está a los lados y abajo si está detrás. Desaparece a menos de 40 m si se tiene a la vista.
- **Tablón:** una hoja clavada por encargo (`contract_board.gd`). Al elegirla se amplía como lista de comprobación, y al aceptarla se arranca. Sigue abierto para aceptar o entregar varios seguidos. Se abre a pie con la tecla de interactuar y detiene el juego. Si el vehículo está más cerca que el tablón, la tecla sirve para subir.
- **Portafolios** (`portfolio.gd`): se abre y se cierra con Tab, a pie o al volante, y detiene el juego. Enseña las hojas aceptadas; al elegir una, su lista y su progreso. Los puntos de la lista salen de `contract_step.gd`, que mira el estado del juego y no guarda nada.
- **El dinero** se ve siempre, arriba a la derecha: conduciendo, a pie, en el tablón y en el menú de pausa.

- **Con un tramo de camino por arreglar**, la marca lleva primero a él y, al llegar, el objetivo dice cuánto está ya firme: «Tramo firme · 40 de 70 %».

## Menú de pausa

Esc detiene el juego y lo abre. Cargar y salir piden confirmación. F5 y F9 siguen funcionando sin abrirlo.

Guardar no detiene el juego: el aviso sale al terminar, en menos de medio segundo. Cargar una partida y empezar a jugar enseñan una pantalla con el avance.

## Pendiente

En el valle las herramientas se compran en el taller de la cabaña, donde también se elige en qué hueco va cada una (véase la [fase E](mvp-phase-e-garage.md)). En la zona de pruebas están todas desde el principio.

Mientras hay un cable enganchado se ven sus dos teclas, V y X, también al volante.

Las averías solo aparecen cuando ya se notan: bajo la adherencia, al volante, y como acción «Reparar» (H), a pie junto al vehículo.

## Dónde se cambia

| Qué | Dónde |
|---|---|
| Letra, tamaños y paneles | `resources/ui/hud_theme.tres` |
| Colores de aviso | `scripts/ui/hud_style.gd` |
| Color de cada material en las barras | `ui_color` en `resources/materials/` |
| Icono de cada herramienta | `icon` en `resources/tools/` |
| Herramienta de cada hueco | `tools` en el nodo `Tools` de cada escena, solo al empezar |
| Colocación | `scenes/ui/hud.tscn`, `scenes/ui/pause_menu.tscn` y `scenes/ui/contract_board.tscn` |
| Texto y orden de los encargos | `resources/contracts/` y `contract_list` en `scenes/region/valley.tscn` |
| Cabaña, refugio y tablón | `scenes/places/`; su sitio, en `scenes/region/valley.tscn` |

La letra es Bahnschrift, incluida en Windows. En otros sistemas se usa una parecida.
