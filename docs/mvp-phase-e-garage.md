# Fase E del MVP: taller y recuperación

**Estado:** terminada en `nightwork-fase-e`. Falta tu evaluación manual. Las decisiones que conviene que apruebes están en [decisiones-pendientes.md](decisiones-pendientes.md).

**Objetivo:** que el dinero sirva para algo y que un atasco se pueda resolver con ingenio en lugar de pulsar R.

## Qué hay nuevo

### El taller

Junto a la cabaña hay un banco de trabajo. A pie, **E** lo abre y detiene el juego.

- A la izquierda, todas las herramientas, con su precio o el hueco en el que están.
- A la derecha, para qué sirve la elegida. Si no es tuya, se compra; si lo es, se elige su hueco.
- Si el hueco está ocupado, las dos herramientas se cambian el sitio. También se puede quitar una de la barra: sigue siendo tuya.

| Herramienta | Precio |
|---|---|
| Pala (excavar y depositar), motosierra y manos | Se tienen desde el principio |
| Rastrillo | 80 € |
| Compactador | 120 € |
| Pico | 200 € |
| Planchas de tracción | 250 € |
| Cabrestante | 600 € |

El primer viaje paga 150 €, los suministros 400 € y cada entrega de grava 450 €. La motosierra va incluida porque sin ella no se puede quitar el tronco del camino.

### El cabrestante

1. A pie y con el cabrestante elegido, señala un árbol, un tocón, una roca grande o un tronco, y haz clic. El cable llega a 20 m del vehículo y necesita vía libre.
2. Mantén **V** para recoger, a pie o al volante.
3. **X** suelta el cable.

Contra un árbol se mueve el vehículo. Contra un tronco suelto, el tronco viene hacia el vehículo. Tira con 15 000 N (el peso del vehículo son unos 10 800 N). Al dejar de recoger, el vehículo se queda sujeto. El cable se suelta solo si se tala el árbol, se corta el tronco o el vehículo se aleja demasiado.

### Las planchas de tracción

Son dos. Un clic pone una donde está el rectángulo y otro clic sobre ella la recoge, salvo que el vehículo esté encima. Las ruedas agarran sobre los tacos y no hunden el suelo. Se quedan donde se dejan, también al guardar.

### El rescate

En el valle, **R** ya no es gratis: pregunta antes y cobra 80 €, o lo que se tenga si es menos. Nunca deja a nadie atascado sin salida. A quien va a pie lo lleva junto al vehículo. En la zona de pruebas todo sigue siendo gratis.

## Partidas anteriores

Se guardan ahora con la versión 13. Una partida anterior conserva las siete herramientas que ya tenía, en sus mismos huecos; el cabrestante y las planchas se compran.

## Criterios y resultado

| # | Criterio | Prueba | Resultado |
|---|---|---|---|
| E-01 | Se empieza con cuatro herramientas y se ven las nueve en el taller | `test_garage` | Pasa |
| E-02 | Comprar cobra una sola vez y solo si hay dinero | `test_garage` | Pasa |
| E-03 | Se cambian de hueco sin perder ninguna | `test_garage` | Pasa |
| E-04 | Se guarda, y las partidas anteriores se cargan | `test_garage` | Pasa. Comprobado también con una copia de tu partida del valle |
| E-05 | El cable tira del vehículo aunque nadie lo conduzca | `test_recovery` | Pasa |
| E-06 | Saca el vehículo cargado de donde no sale solo | `test_recovery` | Pasa |
| E-07 | Arrastra un tronco que a mano no se puede | `test_recovery` | Pasa |
| E-08 | Las planchas se ponen, se recogen y se guardan | `test_recovery` | Pasa |
| E-09 | Sobre las planchas se arranca mejor en el barro | `test_recovery` | Pasa |
| E-10 | El rescate cobra como mucho lo que hay | `test_garage` | Pasa |
| E-11 | Comprar, enganchar y salir de un atasco resulta claro y divertido | Tú | Pendiente |

En la batería completa solo falla `test_c04_cutting_keeps_length_and_mass`, que ya fallaba antes.

## Dónde se ajusta

| Qué | Dónde |
|---|---|
| Precio y descripción | `resources/tools/*.tres` |
| Herramientas del principio y en venta | `tools` y `catalog` en el nodo `Tools` de cada escena |
| Fuerza, velocidad y largo del cable | Constantes de `scripts/recovery/winch.gd` |
| Agarre de las planchas | `scripts/recovery/plank.gd` |
| Precio del rescate | `RESCUE_COST` en `scripts/core/spike_session.gd` |

## Limitaciones

- El cable va en línea recta: no rodea árboles ni se engancha en las rocas por el camino.
- El personaje no tiene un gesto propio para enganchar el cable ni para poner las planchas.
- El cable se suelta al cargar una partida.
