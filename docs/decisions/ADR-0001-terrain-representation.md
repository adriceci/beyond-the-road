# ADR-0001 — Representación del terreno

**Estado:** Propuesta, en evaluación. La decisión se toma al terminar el spike.  
**Fecha:** 30-12-2026  
**Relacionado con:** HYP-001 a HYP-004 de la [especificación](../technical-spike-01.md)

## Contexto

El terreno debe deformarse, colisionar con la forma que se ve y guardarse. No hacen falta cuevas ni voladizos (GDD 8.3), así que basta con una altura por punto de una cuadrícula.

## Opciones

| Opción | A favor | En contra |
|---|---|---|
| A. `HeightMapShape3D` por chunk | Usa directamente las alturas; más barata que una malla cóncava | Separación fija de 1 unidad: hay que escalar el nodo |
| B. `ConcavePolygonShape3D` por chunk | Admite cualquier malla | Más lenta; hay que regenerar los triángulos |

En ambas, la malla visual es un `ArrayMesh` generado desde los mismos datos canónicos.

## Propuesta de partida

Empezar por la opción A con Jolt Physics, encapsulada en `TerrainCollisionBuilder` para poder cambiarla.

## Sondeo previo

`tools/probes/heightmap_probe.gd` cambia todas las alturas de un mapa de 32 × 32 m 30 veces y lanza 400 rayos sobre los puntos de la cuadrícula. El coste incluye asignar `map_data` y un rayo.

| Muestras | Separación | Error máximo | Coste mediano (Jolt) | Coste máximo (Jolt) |
|---|---|---|---|---|
| 65 × 65 | 0,5 m | 0,00000 m | 0,248 ms | 0,414 ms |
| 129 × 129 | 0,25 m | 0,00000 m | 0,846 ms | 1,297 ms |
| 257 × 257 | 0,125 m | 0,00000 m | 3,169 ms | 4,654 ms |

Equipo: Ryzen 7 5800X, Radeon RX 9070 XT, 32 GB, Windows 11, Godot `4.8.stable.official.6b1d9928d`, modo headless.

Lo que indica:

- La escala uniforme funciona. Las alturas se dividen por la separación, porque el nodo también escala el eje Y.
- El cambio de colisión se ve en el mismo frame, al menos con rayos.
- A 0,125 m, la colisión sola consume más de la mitad del presupuesto provisional de 5 ms. Convendría usar chunks más pequeños.
- GodotPhysics3D dio el mismo error y un coste menor en una ejecución aparte (0,036, 0,060 y 0,151 ms de mediana). Se mantiene Jolt por ser el motor por defecto en proyectos nuevos de Godot 4.8; se revisará si el coste resulta un problema.

Lo que no demuestra: comportamiento con cuerpos rígidos encima, precisión entre puntos de la cuadrícula, coste de la malla visual ni continuidad entre chunks.

## Pendiente para decidir

- [ ] Coincidencia entre malla, consulta y colisión (Fase 1)
- [ ] Vehículo sobre terreno que cambia (Fases 2 y 4)
- [ ] Resolución: comparar 0,25 m y 0,125 m con un surco del ancho de un neumático
- [ ] Coste completo de mutación, malla y colisión
- [ ] Borde entre dos chunks (Fase 7)
- [ ] Comparación con la opción B si A falla
