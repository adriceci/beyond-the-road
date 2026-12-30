# ADR-0002 — Unidad de material y estado canónico

**Estado:** Aceptada para el spike  
**Fecha:** 30-12-2026  
**Relacionado con:** HYP-005 y apartados 6, 10 y 17.3 de la [especificación](../technical-spike-01.md)

## Contexto

La especificación trata las alturas como dato canónico (6.1), pero también pide que la geometría se calcule a partir de la masa (HYP-005). Con dos fuentes de verdad es fácil crear o perder material sin darse cuenta.

## Decisión

**La masa seca, en kilogramos, es el estado canónico. La altura se deriva de ella.**

Cada muestra representa una columna de suelo de `separación²` metros cuadrados:

```text
altura = roca + masa_firme / (área × densidad(compactación)) + masa_suelta / (área × densidad_suelta)
```

- `densidad(c)` va de 1200 kg/m³ (suelto) a 1800 kg/m³ (compactado) en la tierra de prueba.
- La capa firme tiene compactación variable. La suelta es lo recién depositado o removido.
- Compactar cambia volumen, nunca masa. Excavar toma primero de la capa suelta.
- La roca no se puede excavar: limita la profundidad.
- La humedad es una propiedad de la superficie. No cuenta como masa ni se conserva.

## Garantías

- `TerrainService.apply_mutation` es la única vía para cambiar el terreno. Rechaza entera cualquier mutación cuyas columnas no cuadren con la masa declarada (tolerancia: 0,000001 kg).
- Las masas usan coma flotante de 64 bits.
- Las muestras de borde existen en varios chunks, pero su masa se cuenta una vez.

## Simplificaciones

- Solo hay un material, tierra. **El barro es tierra con mucha humedad**, no un material aparte: así, excavarlo, secarlo o mezclarlo no exige convertir masas entre tipos. Depositar un material distinto al del suelo se rechaza.
- Las densidades y resistencias son órdenes de magnitud razonables, no medidas.
