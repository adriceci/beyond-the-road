# HUD y menú de pausa

**Fecha:** 30-12-2026
**Estado:** Diseño aprobado por el usuario. Implementado; pendiente de evaluación manual.
**Relacionado con:** apartado 16 del [GDD](GDD.md) y [dirección visual](art-direction.md)

## Regla general

El suelo es el protagonista. El centro de la pantalla queda libre y cada dato aparece solo cuando sirve para decidir algo. No se dibuja nada que el juego todavía no tenga: combustible, marchas, daños, brújula y minimapa quedan fuera.

## Conduciendo

- **Ruedas:** el vehículo visto desde arriba. Una palabra resume la rueda que peor está: Firme, Blando, Se hunde o Patina. Los límites están en `scripts/ui/wheel_gauge.gd`.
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

## Menú de pausa

Esc detiene el juego y lo abre. Cargar y salir piden confirmación. F5 y F9 siguen funcionando sin abrirlo.

Guardar no detiene el juego: el aviso sale al terminar, en menos de medio segundo. Cargar una partida y empezar a jugar enseñan una pantalla con el avance.

## Pendiente

Las herramientas se desbloquearán o se comprarán en los diferentes niveles, y el jugador elegirá en qué hueco va cada una. Hasta que exista esa progresión, las seis están disponibles desde el principio.

## Dónde se cambia

| Qué | Dónde |
|---|---|
| Letra, tamaños y paneles | `resources/ui/hud_theme.tres` |
| Colores de aviso | `scripts/ui/hud_style.gd` |
| Color de cada material en las barras | `ui_color` en `resources/materials/` |
| Icono de cada herramienta | `icon` en `resources/tools/` |
| Herramienta de cada hueco | `tools` en el nodo `Tools` de `scenes/spike/terrain_spike.tscn` |
| Colocación | `scenes/ui/hud.tscn` y `scenes/ui/pause_menu.tscn` |

La letra es Bahnschrift, incluida en Windows. En otros sistemas se usa una parecida.
