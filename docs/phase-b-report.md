# MVP, fase B — Informe

**Fecha:** 30-12-2026  
**Estado:** Aprobada tras la evaluación manual  
**Relacionado con:** [especificación](mvp-phase-b-vegetation.md), [ADR-0008](decisions/ADR-0008-vegetation.md)

## Resultado

El camino cruza un bosque y cada tramo de barro se puede cruzar, reparar o rodear:

| Tramo | Desvío | El mismo camino, reparado |
|---|---|---|
| Primero | 10,9 s | 4,6 s |
| Segundo | 10,2 s | 3,7 s |

Tiempos de un piloto automático que levanta el pie en las curvas. Una búsqueda de huecos confirma que el desvío es el único paso para el vehículo sin pisar barro.

![Primer desvío, con el barro a la derecha y la grava al fondo](images/phase-b-detour.png)

Las rodadas quedan marcadas en la hierba aunque el suelo no se hunda. A la izquierda, una pasada; a la derecha, tres:

![Rodadas sobre la hierba, una excavación y un montón de grava](images/phase-b-grass.png)

## Rendimiento

Mismo equipo y mismas condiciones que en la [fase A](phase-a-report.md). Tres mediciones; se muestra la mediana peor de las tres.

| Medida | Fase A | Fase B | Percentil 95 | Límite (mediana) |
|---|---|---|---|---|
| Dibujar un frame, vehículo parado | 1,60 ms | 2,77 ms | 3,39 ms | 3,5 ms |
| Actualizar el terreno al conducir | 4,58 ms | 4,46 ms | 7,92 ms | 5 ms |
| Carga inicial | 1,04 s | 1,15 s | — | 1,5 s |

La medida de conducir ya no es la misma: antes se rodaba por campo abierto y ahora por el primer desvío. La primera versión no cumplía dos límites (5,6 ms y 1,68 s). Se corrigió así:

- Una rueda que apenas patina sobre suelo firme ya no lo recalcula. El umbral pasa de 2 a 10 mm por huella.
- La distancia a los desvíos se calcula por tramos, no muestra a muestra.

| Dato | Fase A | Fase B |
|---|---|---|
| Datos por chunk | 1,90 MB | 1,92 MB |
| Memoria de la escena | 54 MB | 69 MB |
| Tamaño de la partida | 0,64 MB | 0,72 MB |

## Pruebas de aceptación

104 pruebas automáticas, todas en verde.

| ID | Resultado |
|---|---|
| B-01, B-02 | Cumplidas: la hierba baja de 0,75 a 0,39, 0,05 y 0 en tres pasadas |
| B-03, B-04, B-05 | Cumplidas. Con y sin hierba, los surcos y la trayectoria son idénticos |
| B-06 | Cumplida: la huella de la partida incluye la hierba |
| B-07 | Cumplida, también con la copia de una partida real |
| B-08, B-09 | Cumplidas |
| B-10, B-11 | Cumplidas, vacío y con 500 kg |
| B-12 | Cumplida |
| B-13 | Cumplida en la mediana. El percentil 95 al conducir supera los 5 ms |
| B-14 | Cumplida: la reparación con grava da los mismos tiempos que en la fase A |
| B-15, B-16 | Cumplidas: evaluación manual positiva, tras corregir el choque con los montones |

## Cambios respecto a la especificación

- **Las ramas se vuelven transparentes** cuando quedan entre la cámara y el vehículo o el personaje. No estaba previsto, pero sin ello tapaban la vista en los desvíos.
- **Los cierres solo tienen árboles,** no rocas: un tronco fino deja pasar al personaje.

## Corregido en la evaluación manual

**El vehículo chocaba con un montón de tierra hecho con la pala como si fuera un muro.** Había tres causas:

| Causa | Corrección |
|---|---|
| La tierra suelta se apilaba con paredes de hasta 63° | Se desmorona hasta quedar en unos 34° |
| La carrocería, una caja, se clavaba en la ladera antes de que la rueda subiera | Los bajos están biselados y resbalan |
| Una rueda hundida por encima de su eje no encontraba el suelo | Los rayos salen de más arriba |

Con el acelerador a fondo sube con una rueda montones de 10 a 120 paladas (0,4 a 0,9 m). A medio acelerador se queda parado en los mayores de unos 0,6 m. Las rocas chocan ahora con paredes verticales, porque con los bajos nuevos el vehículo las trepaba.

En una comparación alterna, el terreno al conducir cuesta lo mismo antes y después (5,5-5,9 ms y 5,7-6,2 ms). Ese día el equipo iba más lento que en la tabla de arriba, y con esa lentitud **se supera el límite de 5 ms**. En montones grandes, una palada cuesta hasta unos 30 ms.

## Limitaciones conocidas

- Solo se desmorona lo que se mueve con la pala o al volcar. Un montón de una partida anterior conserva su forma hasta que se trabaja junto a él.

- Las ruedas sobresalen de la carrocería y no chocan. Los troncos chocan 10 cm antes de lo que se ve para compensarlo.
- El aspecto se ha revisado con capturas, no con pruebas.
- Con el PC muy cargado, el motor de física muestra a veces el aviso «Jolt Physics job system exceeded the maximum number of jobs». También ocurre con la versión de la fase A y no ha cambiado ningún resultado.
- Todo se ha medido en un único PC, bastante potente. La cantidad de hierba se ajusta con `grass_per_cell`, en el nodo `Terrain`.
