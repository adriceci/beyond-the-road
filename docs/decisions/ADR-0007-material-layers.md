# ADR-0007 — Capas de materiales

**Estado:** En desarrollo con la [fase A](../mvp-phase-a-materials.md)  
**Fecha:** 30-12-2026  
**Amplía:** [ADR-0002](ADR-0002-material-unit.md)

## Decisión

Cada muestra del terreno es una pila de **hasta 4 capas** sobre la roca. Una capa tiene material, masa seca, compactación y humedad. Una capa suelta tiene compactación 0.

- **La masa se conserva por material.** `TerrainService` rechaza cualquier cambio que convierta un material en otro.
- **«Superficie»** son las capas superiores seguidas del mismo material. Excavar, nivelar y desplazar solo afectan a la superficie: nunca se mezclan dos materiales.
- **Al compactar,** lo suelto pasa a la capa firme del mismo material que tiene debajo o, si no la hay, crea una.
- **Si aparece una quinta capa,** se unen las dos más próximas del mismo material, sumando masa y volumen. Con dos materiales siempre hay una pareja.
- Los datos se guardan en arrays con cuatro huecos por muestra. Altura, material visible, humedad, compactación y grosor suelto son cachés que se recalculan.

## Diferencia con el spike

La humedad era de toda la columna y ahora es de cada capa. Tierra seca depositada sobre barro sigue seca hasta que se une a él al compactarla.

Con solo tierra, los surcos difieren menos de un 5 % de los del spike.
