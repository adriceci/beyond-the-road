# MVP, fase A — Informe

**Fecha:** 30-12-2026  
**Estado:** Terminada. Falta la evaluación manual (A-15 y A-16).  
**Relacionado con:** [especificación](mvp-phase-a-materials.md), [ADR-0007](decisions/ADR-0007-material-layers.md)

## Resultado

Reparar con grava cambia el camino. Ocho pasadas por el primer tramo de barro, con el acelerador al 60 % (`tools/probes/road_repair_probe.gd`):

| Carga | Sin reparar | Con 460 kg de grava compactada |
|---|---|---|
| Vacío | Atascado en la 8.ª pasada | Las ocho en 3,0–3,1 s |
| 300 kg | Atascado en la 7.ª | Las ocho en 3,4 s |
| 500 kg | Atascado en la 6.ª | Las ocho en 3,6–3,8 s |

460 kg son 23 paladas y caben en un viaje del vehículo.

![Tierra suelta y compactada, grava suelta y compactada, barro con surcos y el derrumbe al fondo](images/phase-a-materials.png)

![Rodadas con grava sobre el barro: compactada al fondo y suelta delante](images/phase-a-repair.png)

## Rendimiento

Mismo equipo y mismas condiciones que el [informe del spike](spike-01-report.md). Escena real, 1600 × 900.

| Medida | Spike | Fase A (mediana) | Percentil 95 | Peor | Límite (mediana) |
|---|---|---|---|---|---|
| Frame con el vehículo parado | 0,52 ms | 1,60 ms | 2,06 ms | 7,24 ms | 2 ms |
| Frame deformando el terreno | 0,52 ms | 1,25 ms | 2,00 ms | 9,24 ms | 2 ms |
| **Actualización por las ruedas** | 3,44 ms | **4,58 ms** | 6,79 ms | 7,19 ms | 5 ms |
| Pala: de la orden a la colisión | 1,36 ms | 1,84 ms | 2,74 ms | 2,98 ms | — |
| Lo mismo en la esquina de cuatro chunks | 4,02 ms | 4,54 ms | 6,38 ms | 6,38 ms | — |
| Guardar los 9 chunks | 30 ms | 50 ms | 54 ms | 54 ms | — |
| Cargar los 9 chunks | 467 ms | 691 ms | 713 ms | 713 ms | — |

La actualización por las ruedas no es comparable directamente: el escenario ahora tiene camino firme y el vehículo va más rápido. Sobre grava reparada, con 300 kg de carga (`tools/probes/repaired_ground_probe.gd`):

| Suelo | Mediana | Percentil 95 |
|---|---|---|
| Solo barro | 2,68 ms | 4,45 ms |
| Barro y grava compactada | 2,61 ms | 3,43 ms |
| Barro, grava compactada y grava suelta | 3,35 ms | 4,79 ms |
| Cuatro capas | 4,36 ms | 6,24 ms |

| Dato | Spike | Fase A |
|---|---|---|
| Datos por chunk | 0,57 MB | 1,90 MB |
| Memoria de la escena | 30 MB | 54 MB |
| Carga inicial | 0,8 s | 1,0 s |
| Tamaño de la partida | 0,52 MB | 0,64 MB |

Los datos por chunk superan los 1,40 MB previstos porque se guardan más valores ya calculados.

## Pruebas de aceptación

82 pruebas automáticas, todas en verde.

| ID | Resultado |
|---|---|
| A-01, A-02, A-04 | Cumplidas (`test_layers.gd`) |
| A-03 | Cumplida: diferencia menor del 1,5 % en cinco pasadas |
| A-05 | Cumplida: el barro baja 1 cm con 15 cm de grava y 22 cm sin ella |
| A-06 | Cumplida con 400 kg de carga: 15 cm compactados, 3,0 cm; sueltos, 6,6 cm; 5 cm compactados, 10,1 cm |
| A-07 | Cumplida en la prueba y en el escenario real |
| A-08 | Cumplida, también en la esquina de cuatro chunks |
| A-09 | Cumplida con un terreno guardado en la versión 2 y con la copia de una partida real |
| A-10 | Cumplida |
| A-11 | Cumplida en la mediana; el percentil 95 supera los 5 ms |
| A-12 | Cumplida |
| A-13 | Cumplida. La imagen antes y después de cargar difiere en 135 de 147 200 píxeles comparados |
| A-14 | Cumplida en la mediana |
| A-15, A-16 | **Pendientes de evaluación manual** |

## Cambios respecto a la especificación

- **El barro ocupa dos tramos cortos** en lugar de toda la franja. Reparar 48 m no era razonable, y la especificación ya lo señalaba como riesgo.
- **La tierra con menos de un 30 % de humedad ya no se aparta a los lados** al rodar: solo se compacta. Permite no recalcular el suelo firme.
- **Cada rueda deja una sola huella alargada** por actualización, en lugar de varias solapadas.

## Limitaciones conocidas

- El barro se puede rodear por el campo, que es firme. Sin obstáculos, reparar es opcional.
- El cálculo de las piedras en la GPU no se puede probar sin ventana. Las pruebas comprueban los datos que recibe; el resultado se revisó en pantalla.
- Todo se ha medido en un único PC, bastante potente.
