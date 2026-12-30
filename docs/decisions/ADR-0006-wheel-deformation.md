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
| 0,25 m | 1 tick | 1,33 ms | 2,45 ms | 86,3 ms | 64 mm |
| 0,25 m | 3 ticks | 1,34 ms | 2,59 ms | 29,6 ms | 64 mm |
| 0,25 m | 6 ticks | 1,72 ms | 2,73 ms | 18,1 ms | 62 mm |
| 0,25 m | 12 ticks | 2,19 ms | 3,40 ms | 11,7 ms | 64 mm |
| 0,125 m | 1 tick | 2,35 ms | 3,97 ms | 149,2 ms | 82 mm |
| 0,125 m | 3 ticks | 2,51 ms | 4,17 ms | 52,4 ms | 82 mm |
| 0,125 m | 6 ticks | 3,58 ms | 5,08 ms | 36,1 ms | 82 mm |
| 0,125 m | 12 ticks | 5,01 ms | 6,89 ms | 25,4 ms | 82 mm |

**Decisión:** agrupar cada 3 ticks (20 veces por segundo). Da el mismo surco con un tercio del coste total. Intervalos mayores concentran más trabajo en un solo frame.

## Límites

- Una huella desplaza como máximo 2 cm de profundidad por operación, y el surco deja de crecer hacia los lados con 45 cm de desnivel.
- No hay desprendimiento de taludes: las paredes empinadas se sostienen.
- La humedad no cambia sola: el terreno no se seca ni se encharca.

## Cambios en la fase A

- Cada rueda aplica **una sola huella alargada** por actualización, que cubre el tramo recorrido. Antes eran varias solapadas y el coste crecía con la velocidad.
- **El suelo que aguanta la presión no se recalcula** si no hay material suelto ni patinazo. Desde la fase B, el patinazo cuenta a partir de 10 mm por huella.
- La tierra con menos de un 30 % de humedad no se desplaza hacia los lados.
- La carga se reparte entre capas ([ADR-0007](ADR-0007-material-layers.md)).
