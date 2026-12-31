# Opciones de aspecto para tierra, barro y grava

**Fecha:** 31-12-2026  
**Estado:** Elegidas **T1 + B1 + G1**, ya en el juego.  
**Relacionado con:** [Dirección visual](art-direction.md)

## Por qué el suelo se ve plano

- Cada material tiene un solo tono, con variaciones suaves de alrededor del 10 %.
- El detalle es muy pequeño y desaparece a pocos metros de la cámara.
- Falta un tamaño intermedio, de 10 cm a varios metros, que rompa la uniformidad.

Todas las opciones añaden ese tamaño intermedio. Siguen saliendo de los datos del terreno, así que lo suelto, lo compactado y lo mojado cambian de aspecto. No usan imágenes: se calculan en la tarjeta gráfica, sin repeticiones visibles.

## Qué cambió al pasarlas al juego

- **B1 ya no pinta el agua.** Parecería un charco sin afectar a la conducción. Ahora los charcos son agua de verdad ([ADR-0010](decisions/ADR-0010-puddles.md)) y el barro solo se oscurece donde está más mojado.
- T1 y G1 pasan sin cambios.
- El laboratorio para compararlas se ha borrado. Las láminas muestran las opciones como eran entonces.

![Charco en el valle](images/materials/charco.jpg)

## Tierra

| Opción | Idea | A favor | En contra |
|---|---|---|---|
| T1 Vetas ocres | Manchas irregulares de tres ocres | Rompe la uniformidad también de lejos; encaja en cualquier zona | Poco relieve |
| T2 Seca y agrietada | Placas con grietas; terrones al removerla | La que más relieve tiene | Sugiere sequía, y el juego tiene bosque y lluvia |
| T3 Suelo de bosque | Humus oscuro, agujas de abeto y chinas | La que más encaja con el bosque | Lo oscuro puede confundirse con sombra o humedad |

![Actual, T1, T2 y T3, de arriba abajo](images/materials/tierra.png)

## Barro

| Opción | Idea | A favor | En contra |
|---|---|---|---|
| B1 Charcos | El agua llena lo bajo y las rodadas | Se reconoce al instante; las rodadas se encharcan | Los charcos son un dibujo: no hay agua que simular ni medir |
| B2 Espeso y batido | Superficie revuelta y pastosa | Transmite que el vehículo se va a hundir | Menos brillo; más parecido a la tierra |
| B3 Costra cuarteada | Placas claras que se secan sobre barro oscuro | Mucho contraste y variedad | La costra puede parecer suelo firme |

![Actual, B1, B2 y B3, de arriba abajo](images/materials/barro.png)

## Grava

| Opción | Idea | A favor | En contra |
|---|---|---|---|
| G1 Mezcla de tamaños | Piedras grandes entre pequeñas, con alguna parda | Conserva el gris azulado que la identifica | Compactada y suelta se distinguen menos que en G2 |
| G2 Zahorra | Piedras en arena, que las cubre al compactar | La que mejor muestra lo compactado | Compactada se acerca al color de la tierra |
| G3 Canto rodado | Piedras redondas de varios colores | La más vistosa | Recuerda a un río; llama mucho la atención |

![Actual, G1, G2 y G3, de arriba abajo](images/materials/grava.png)

En cada lámina, la columna izquierda está vista de cerca y la derecha, desde más atrás.

## Recomendación

**T1 + B1 + G1.** Es la combinación más variada que conserva el color que identifica a cada material.

## Rendimiento

En una RX 9070 XT, las diferencias entre opciones quedaban dentro de la variación normal de la medida. El agua añade unas 0,02 ms por imagen a 1920 × 1080. Falta medirlo en un equipo modesto.
