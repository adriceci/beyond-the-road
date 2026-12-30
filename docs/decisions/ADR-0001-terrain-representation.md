# ADR-0001 — Representación del terreno

**Estado:** Recomendada al terminar el spike, pendiente de evaluación manual.  
**Fecha:** 30-12-2026  
**Relacionado con:** HYP-001 a HYP-004 de la [especificación](../technical-spike-01.md)

## Decisión recomendada

`HeightMapShape3D` por chunk con Jolt para la colisión, y una malla plana desplazada en la GPU para la vista. Las dos salen de los mismos datos canónicos. Tamaño y resolución: [ADR-0003](ADR-0003-chunking.md).

El resto del documento conserva los resultados en el orden en que se obtuvieron.

## Contexto

El terreno debe deformarse, colisionar con la forma que se ve y guardarse. No hacen falta cuevas ni voladizos (GDD 8.3), así que basta con una altura por punto de una cuadrícula.

## Opciones

| Opción | A favor | En contra |
|---|---|---|
| A. `HeightMapShape3D` por chunk | Usa directamente las alturas; más barata que una malla cóncava | Separación fija de 1 unidad: hay que escalar el nodo |
| B. `ConcavePolygonShape3D` por chunk | Admite cualquier malla | Más lenta; hay que regenerar los triángulos |

En ambas, la malla visual se genera desde los mismos datos canónicos (en la Fase 2 cambia cómo).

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

Lo que el sondeo no demuestra: comportamiento con cuerpos rígidos encima, precisión entre puntos de la cuadrícula, coste de la malla visual ni continuidad entre chunks.

## Resultados de la Fase 1

`tests/integration/test_static_terrain.gd` compara malla, consulta y colisión en 500 puntos al azar por resolución, sobre un relieve irregular. Coinciden con una diferencia máxima de 1 mm a 0,5, 0,25 y 0,125 m, también tras regenerar el chunk.

- Malla y consulta dividen cada celda por la misma diagonal que `HeightMapShape3D`: de (x+1, z) a (x, z+1). Con la contraria, las pruebas fallan.
- Los cuerpos en reposo se hunden 2 cm. Es el margen de penetración de Jolt (`penetration_slop`) y ocurre igual sobre una caja plana. Importa para surcos de pocos centímetros.

Coste de regenerar un chunk completo de 32 × 32 m con `tools/probes/terrain_build_probe.gd` (mediana de 20, mismo equipo):

| Muestras | Separación | Malla | Colisión |
|---|---|---|---|
| 65 × 65 | 0,5 m | 2,38 ms | 0,42 ms |
| 129 × 129 | 0,25 m | 9,22 ms | 1,48 ms |
| 257 × 257 | 0,125 m | 37,24 ms | 6,28 ms |

La colisión incluye convertir las alturas a la escala del nodo, por eso cuesta más que en el sondeo. El cuello de botella es construir la malla en GDScript: a 0,25 m ya supera el presupuesto provisional de 5 ms.

## Resultados de la Fase 2

**La malla visual ya no se reconstruye.** Hay una malla plana común y cada chunk sube su estado a una textura; el shader desplaza los vértices en la GPU. La diagonal de los triángulos no cambia, así que sigue coincidiendo con la colisión. La textura incluye una muestra de margen con las alturas vecinas para calcular las normales.

La colisión recalcula solo la zona modificada, aunque Jolt reconstruye la forma entera.

Coste por cambio en un círculo de 1 m de radio (`tools/probes/terrain_build_probe.gd`, medianas):

| Muestras | Separación | Chunk | Mutación | Malla y colisión |
|---|---|---|---|---|
| 65 × 65 | 0,5 m | 32 m | 0,18 ms | 0,28 ms |
| 129 × 129 | 0,25 m | 32 m | 0,50 ms | 0,87 ms |
| 257 × 257 | 0,125 m | 32 m | 1,71 ms | 3,31 ms |
| 129 × 129 | 0,125 m | 16 m | 1,71 ms | 1,03 ms |

A 0,25 m, malla y colisión pasan de 10,7 ms a 0,87 ms. A 0,125 m compensa usar chunks de 16 m.

Contrapartida: la malla que conoce la CPU es plana. Las pruebas reconstruyen los triángulos con la misma textura que lee la GPU; el resultado del shader se comprobó en pantalla.

## Preguntas resueltas

- Malla, consulta y colisión coinciden (Fase 1) y siguen coincidiendo tras excavar, rellenar y rodar.
- El vehículo reacciona al terreno que cambia y lo cambia al rodar (Fases 2 y 4).
- Resolución elegida: 0,125 m, con chunks de 16 m (Fase 7).
- El borde entre chunks no deja grietas ni escalones (Fase 7).
- La opción B no se ha probado, porque la A cumple. Sigue siendo la alternativa si aparece un problema.
