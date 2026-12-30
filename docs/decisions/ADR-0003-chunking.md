# ADR-0003 — Estrategia de chunking

**Estado:** Aceptada para el spike  
**Fecha:** 30-12-2026  
**Relacionado con:** HYP-006 y Fase 7 de la [especificación](../technical-spike-01.md)

## Decisión

| Parámetro | Valor |
|---|---|
| Separación entre muestras | 0,125 m |
| Muestras por chunk | 129 × 129 |
| Lado del chunk | 16 m |
| Escena de prueba | 3 × 3 chunks (48 × 48 m) |

A 0,25 m, un surco ocupa una o dos muestras y pierde la forma. A 0,125 m se distinguen el fondo y los dos cordones. Con chunks de 32 m a esa resolución, cada cambio costaba 3,3 ms solo en malla y colisión; con 16 m, alrededor de 1 ms.

## Bordes

- La fila de muestras del límite está duplicada en ambos chunks. `TerrainService` escribe siempre todas las copias.
- La masa de esa fila la cuenta un solo chunk: el de coordenada mayor.
- Cada chunk dibuja con una muestra de margen de sus vecinos, para que la luz no se corte.

`tests/integration/test_chunk_borders.gd` comprueba mutaciones en bordes y esquinas, continuidad de la colisión, masa contada una vez y un vehículo que cruza dejando surco. El surco y la sacudida son equivalentes a los de un terreno sin límite.

## Límites

- Una operación en la esquina de cuatro chunks actualiza los cuatro y cuesta unos 4 ms.
- Todos los chunks están cargados siempre. La carga y descarga según la distancia no se ha probado.
- Todos comparten la misma resolución, también los lejanos.
