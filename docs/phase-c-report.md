# MVP, fase C — Informe

**Fecha:** 30-12-2026  
**Estado:** Corregida tras dos evaluaciones manuales; pendiente de la siguiente  
**Relacionado con:** [especificación](mvp-phase-c-clearing.md), [ADR-0009](decisions/ADR-0009-clearing.md)

## Resultado

Se puede talar cualquier árbol, cortar el tronco, arrastrar los trozos y romper rocas. Todo queda guardado. Los desvíos siguen abiertos sin talar nada.

| Tramo de barro | Desvío | Atajo | Camino reparado |
|---|---|---|---|
| Primero | 10,9 s | 7,4 s, tras talar 2 árboles | 4,6 s |
| Segundo | 10,2 s | 8,3 s, tras talar 1 árbol | 3,7 s |

Son tiempos de conducción de un piloto automático, uno por sentido de la marcha. Talar cuesta 3 s por árbol, más bajar y volver a subir. Los recorridos no empiezan y acaban exactamente en los mismos puntos, así que la comparación es aproximada.

**Abrir un atajo es barato.** Compensa frente al desvío casi desde la primera pasada, mientras que reparar pide unos 460 kg de grava. Si al jugar deja sin sentido las otras opciones, se puede ensanchar el cierre de árboles.

El tronco del final del camino mide 72 cm de grosor y no se puede pasar en ninguna de las cuatro direcciones probadas. Con cinco o seis cortes se abre hueco. La línea marca por dónde se cortará:

![Tronco cruzado, con la línea de corte](images/phase-c-trunk.png)

Una roca se rompe desde el punto golpeado y al final deja su masa en grava:

![Roca con el hueco de cuatro golpes](images/phase-c-rock.png)

## Rendimiento

**El límite de 5 ms no está confirmado.** Las mediciones de hoy se hicieron con otros programas usando el procesador y salen justo en el borde:

| Medida (mediana) | Dos mediciones | Límite |
|---|---|---|
| Dibujar un frame, vehículo parado | 3,05 y 2,92 ms | 3,5 ms |
| Actualizar el terreno al conducir | 4,98 y 5,02 ms | 5 ms |
| Carga inicial | 1,46 y 1,52 s | 1,5 s |

Más tarde el equipo iba aún más cargado. Alternando las dos versiones en ese momento, la fase C no es más lenta que la B:

| Medida (mediana) | Fase B | Fase C |
|---|---|---|
| Actualizar el terreno al conducir, 1.ª ronda | 10,34 ms | 8,85 ms |
| Lo mismo, 2.ª ronda | 10,71 ms | 9,91 ms |
| Carga inicial, 1.ª y 2.ª ronda | 1,67 y 1,52 s | 1,57 y 1,53 s |

Hubo una tercera ronda que no se cuenta, porque la carga del equipo cambió a mitad. Falta repetir las mediciones sin nada más abierto.

La mejora viene de calcular las huellas de las cuatro ruedas a la vez.

## Pruebas de aceptación

134 pruebas automáticas, todas en verde.

| ID | Resultado |
|---|---|
| C-01 | Cumplida |
| C-02 | Cumplida: los 180 abetos se paran en 5,7 s como máximo |
| C-03 a C-09 | Cumplidas |
| C-10 | Cumplida en los dos tramos, con los troncos caídos de verdad |
| C-11 | Cumplida |
| C-12 | Cumplida: un proceso nuevo da el mismo estado |
| C-13 | Cumplida, también con la copia de una partida real |
| C-14 | **Sin confirmar**, ver el apartado anterior |
| C-15 | Cumplida. La reparación con grava da los mismos tiempos que en la fase A |
| C-18, C-19, C-20 | Cumplidas |
| C-16, C-17 | Pendientes de la evaluación manual |

## Corregido en la primera evaluación

**Las herramientas no actuaban donde se apuntaba.** Un árbol se cortaba siempre a 15 cm del suelo, un tronco siempre a 1,2 m del extremo, y una roca menguaba entera.

| Herramienta | Ahora |
|---|---|
| Motosierra | Una línea cruza el tronco y el corte se hace justo ahí, también en los tocones |
| Pico | Un círculo pequeño marca el punto y cada golpe abre un hueco de ese tamaño |
| Pala y las demás | El mismo círculo de antes, con un trazo más grueso |

- **Un corte alto deja un tocón alto.** Si pasa de 30 cm, corta el paso al vehículo. Se puede rebajar.
- Talados a alturas de 0,6 a 1,6 m, los 180 abetos se paran en 5,6 s como máximo. 21 quedan apoyados en otro árbol.
- El tronco de los árboles en pie se veía más fino que el tronco caído. Ahora miden lo mismo.
- Un golpe de pico cuesta hasta 7 ms, una sola vez por golpe.

## Corregido en la segunda evaluación

**Las herramientas terminaban solas aunque se soltara el clic.** Ahora trabajan mientras se mantiene y, al soltarlo, se quedan a medias: el corte sin acabar, el hueco más pequeño o media palada. Los cortes a medias se ven, se guardan con la partida y se pueden continuar.

## Cambios respecto a la especificación

- **El tronco del camino está encajado en el suelo** hasta el primer corte. Suelto, el vehículo lo empujaba camino abajo.

## Limitaciones conocidas

- La copa de un árbol caído se ve, pero no choca: el vehículo y el personaje la atraviesan.
- Las ramas desaparecen de golpe al cortar por la copa.
- Una roca agujereada sigue chocando con su forma entera hasta que se rompe.
- Talar no tiene sonido ni animación en las manos.
- Los tocones son permanentes y no se puede trabajar el suelo a su alrededor.
- Un árbol puede quedar apoyado en otro. Se puede volver a cortar hasta que baje.
