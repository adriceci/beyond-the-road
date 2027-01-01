# HUD y menú de pausa

**Fecha:** 30-12-2026
**Estado:** Implementado. El cuadro de mandos (31-12-2026) está pendiente de evaluación manual.
**Relacionado con:** apartado 16 del [GDD](GDD.md) y [dirección visual](art-direction.md)

## Regla general

El suelo es el protagonista. El centro de la pantalla queda libre y cada dato aparece solo cuando sirve para decidir algo. La brújula, el minimapa y los consejos se pueden quitar en Opciones.

## Conduciendo

Un cuadro de mandos abajo a la derecha (`scripts/ui/dashboard.gd`). Los estados no llevan texto: son testigos como los de un coche, casi invisibles cuando están apagados.

- **Velocímetro** de aguja hasta 80 km/h, con la velocidad en números.
- **Marcha:** N parado, R marcha atrás y de 1 a 3 hacia delante. Es la misma que se oye en el motor. Al lado, la tracción: 2H, 4H o 4L (reductora).
- **Ruedas:** el vehículo visto desde arriba. Cada rueda tiene el color del suelo que pisa: claro si es firme, ámbar si es blando y rojo si se hunde o patina. Una rueda pinchada sale tachada. Los límites están en `scripts/vehicle/wheel_grip.gd`.
- **Piezas** (fila de arriba). La barra de debajo es lo que le queda a cada una; la de los neumáticos tiene un tramo por rueda. Un aviso nuevo parpadea unos segundos.

| Testigo | Pieza | Ámbar | Rojo |
|---|---|---|---|
| Motor | Motor | Dañado | Muy dañado |
| Engranaje con «!» | Transmisión | Dañada | Muy dañada |
| Muelle | Suspensión | Dañada | Muy dañada |
| Neumático con «!» | Neumáticos | Alguno gastado | Alguno pinchado |

- **Marcha del vehículo** (fila de abajo).

| Testigo | Significado |
|---|---|
| Coche derrapando, rojo | Alguna rueda patina |
| Rueda enterrada, ámbar o rojo | Suelo blando, o alguna rueda se hunde |
| Rueda sobre olas, azul | Alguna rueda pisa un charco |
| (P), rojo | Freno puesto, también el automático al parar |
| Surtidor, con barra | Combustible que queda |
| Termómetro, con barra | Temperatura del motor |
| Ejes, encendido | Diferencial bloqueado |
| Faro, encendido | Luces puestas |

- **Carga del vehículo**, si lleva algo.
- **Bajar**, solo con el vehículo parado.

- **Arriba, en el centro:** la brújula, con la hora, el cielo y la temperatura.
- **Minimapa:** el camino cercano y los sitios.

## Mapa de expedición

Tecla M (`expedition_map.gd`). Es de papel: solo se dibuja lo que se ha visto de cerca, y del resto se conoce el camino, a trazos (`region_map.gd`). Tiene 4 puntos por metro: primero se dibuja con uno por metro, suavizado, y luego se afina sin parar el juego. `map_paper.gdshader` alisa los bordes, y los árboles y las rocas son dibujos aparte, siempre nítidos (`map_view.gd`). Debajo se elige qué apuntar: «Ir aquí», que sale en la brújula, o barro, peligro y material. También se abre desde el portafolios. A la derecha, el tiempo, el encargo en curso y las demás regiones. Para viajar hay que estar al volante y aparcado en la zona de un sitio; si falta algo, lo dice debajo.

## Inspección del suelo

Tecla I, a pie (`ground_panel.gd`): de qué es el suelo señalado, cuánto aguanta y por qué.

## Consejos

En las primeras partidas sale un consejo cuando hace falta: patinar, suelo blando, poco combustible, de noche (`tips.gd`). Hasta terminar el primer encargo también explican lo básico: andar, conducir, el tronco, el barro y la entrega. Cada uno sale una vez.

## A pie

Todo va al 80 % del tamaño de los menús (`PLAY_SCALE` en `scripts/ui/hud_style.gd`).

- **Barra de 9 huecos**, uno por cada número del teclado. Cada hueco puede llevar una herramienta; los que no la tienen se ven vacíos.
- **Rueda del ratón:** hacia arriba, la herramienta siguiente; hacia abajo, la anterior. Se salta los huecos vacíos y da la vuelta. No cambia mientras se trabaja.
- **Punto central** y anillo de avance mientras se trabaja.
- **Bajo el nombre de la herramienta**, lo que hace falta saber de lo que se señala: peso de los trozos, altura del corte o estado de la roca.
- **Carga** de la mochila y la pala, y la del vehículo si está cerca.
- **Junto al vehículo**, los testigos de sus piezas y los repuestos que se llevan: de neumático y mecánicos (llave).
- **Acciones posibles ahora**, con su tecla. Los clics se dibujan como un ratón con el botón en oscuro.

## Encargos

- **Arriba a la izquierda**, solo el nombre del destino con su distancia y la tecla que abre el portafolios. Lo que falta por entregar se ve en el portafolios. Si no queda nada pendiente, no se ve.
- **Marca en el borde** hacia el destino: arriba si está delante, a los lados si está a los lados y abajo si está detrás. Desaparece a menos de 40 m si se tiene a la vista.
- **Tablón:** una hoja clavada por encargo (`contract_board.gd`). Al elegirla se amplía como lista de comprobación, y al aceptarla se arranca. Sigue abierto para aceptar o entregar varios seguidos. Se abre a pie con la tecla de interactuar y detiene el juego. Si el vehículo está más cerca que el tablón, la tecla sirve para subir.
- **Previsión del tiempo**, arriba a la derecha del tablón y en el mapa: una fila para ahora y otra para la siguiente hora a la que el tiempo cambia. Cada una lleva la hora, un dibujo, el nombre entre paréntesis y los grados: «14:00 ☁ (Nublado) 12 °C» (`weather_row.gd`). La brújula enseña la de ahora.
- **Portafolios** (`portfolio.gd`): se abre y se cierra con Tab, a pie o al volante, y detiene el juego. Enseña las hojas aceptadas; al elegir una, su lista y su progreso. Los puntos de la lista salen de `contract_step.gd`, que mira el estado del juego y no guarda nada.
- **El dinero** se ve siempre, arriba a la derecha: conduciendo, a pie, en el tablón y en el menú de pausa.

- **Con un tramo de camino por arreglar**, la marca lleva primero a él y, al llegar, el objetivo dice cuánto está ya firme: «Tramo firme · 40 de 70 %».

## Menú de pausa

Esc detiene el juego y lo abre. Cargar y salir piden confirmación. F5 y F9 siguen funcionando sin abrirlo.

Guardar no detiene el juego: el aviso sale al terminar, en menos de medio segundo. Cargar una partida y empezar a jugar enseñan una pantalla con el avance.

En **Opciones > Imagen**, «Medir y recomendar» prueba las tres calidades con lo que se ve en ese momento y ofrece la mejor que va a 60 imágenes por segundo (`performance_test.gd`).

## Pendiente

El taller tiene tres pestañas: **Herramientas**, **Vehículo** (estado, mejoras, pintura, otros vehículos y repuestos) y **Venta**, con todo lo que se puede vender en ese momento. Con el mando se pasa de una a otra con LB y RB.

En el valle las herramientas se compran en el taller de la cabaña, donde también se elige en qué hueco va cada una (véase la [fase E](mvp-phase-e-garage.md)). En la zona de pruebas están todas desde el principio.

Mientras hay un cable enganchado se ven sus dos teclas, V y X, también al volante.

Las averías encienden su testigo cuando ya se notan. Al aparecer, un aviso las nombra unos segundos. A pie salen también como acción «Reparar» (H), junto al vehículo.

## Dónde se cambia

| Qué | Dónde |
|---|---|
| Letra, tamaños y paneles | `resources/ui/hud_theme.tres` |
| Colores de aviso | `scripts/ui/hud_style.gd` |
| Dibujo de cada testigo | `lamp_*.svg` en `resources/ui/icons/` |
| Color de cada material en las barras | `ui_color` en `resources/materials/` |
| Icono de cada herramienta | `icon` en `resources/tools/` |
| Herramienta de cada hueco | `tools` en el nodo `Tools` de cada escena, solo al empezar |
| Colocación | `scenes/ui/hud.tscn`, `scenes/ui/pause_menu.tscn` y `scenes/ui/contract_board.tscn` |
| Texto y orden de los encargos | `resources/contracts/` y `contract_list` en `scenes/region/valley.tscn` |
| Cabaña, refugio y tablón | `scenes/places/`; su sitio, en `scenes/region/valley.tscn` |

La letra es Bahnschrift, incluida en Windows. En otros sistemas se usa una parecida.
