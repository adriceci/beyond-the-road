# ADR-0006 — Deformación por rueda

**Estado:** Aceptada para el spike  
**Fecha:** 30-12-2026  
**Relacionado con:** apartado 9 de la [especificación](../technical-spike-01.md)

## Modelo

Cada rueda aporta presión, recorrido y patinazo. Con eso ocurren dos cosas:

1. **Compresión.** El suelo se compacta hasta aguantar la presión del neumático. Más carga o más humedad dan un surco más hondo. Al repetir el paso, cada vez cede menos.
2. **Desplazamiento.** En suelo húmedo, o si la rueda patina, parte del material pasa a los cordones laterales como tierra suelta. Esto no se agota: insistir en el barro sigue ahondando el surco.

El efecto depende de la distancia recorrida, no del tiempo: ir despacio no hunde más, y un vehículo parado no modifica nada. Toda la operación conserva la masa.

## Frecuencia de actualización

`tools/probes/wheel_interval_probe.gd`, 12 m de barro a 3 m/s. El coste incluye cálculo, malla y colisión, sin contar el trabajo que Jolt aplaza hasta su siguiente consulta.

| Separación | Intervalo | Mediana por actualización | Peor | Total por segundo de juego | Surco |
|---|---|---|---|---|---|
| 0,25 m | 1 tick | 1,57 ms | 2,60 ms | 101,5 ms | 64 mm |
| 0,25 m | 3 ticks | 1,57 ms | 3,02 ms | 33,7 ms | 64 mm |
| 0,25 m | 6 ticks | 2,10 ms | 3,27 ms | 21,6 ms | 62 mm |
| 0,25 m | 12 ticks | 2,71 ms | 3,92 ms | 13,8 ms | 64 mm |
| 0,125 m | 1 tick | 3,33 ms | 10,49 ms | 208,0 ms | 82 mm |
| 0,125 m | 3 ticks | 3,42 ms | 5,43 ms | 70,4 ms | 82 mm |
| 0,125 m | 6 ticks | 5,35 ms | 7,56 ms | 53,9 ms | 82 mm |
| 0,125 m | 12 ticks | 7,20 ms | 9,90 ms | 36,4 ms | 82 mm |

**Decisión:** agrupar cada 3 ticks (20 veces por segundo). Da el mismo surco con un tercio del coste total. Intervalos mayores concentran más trabajo en un solo frame.

## Límites

- Una huella desplaza como máximo 2 cm de profundidad por operación, y el surco deja de crecer hacia los lados con 45 cm de desnivel.
- No hay desprendimiento de taludes: las paredes empinadas se sostienen.
- La humedad no cambia sola: el terreno no se seca ni se encharca.
