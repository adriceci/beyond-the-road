# ADR-0013 — Carga por zonas

**Estado:** Implementada; pendiente de medir en un PC modesto  
**Fecha:** 31-12-2026

## Decisión

Los **datos** del terreno están siempre en memoria. Lo que se carga y se descarga al moverse es lo que cuesta (`ZoneLoader`):

- **Colisión:** se crea a menos de 44 m del vehículo o del personaje y se quita a más de 60 m. Un tronco o un coche que se mueve solo conserva su suelo aunque no haya nadie cerca.
- **Malla:** de lejos usa una de cada 2, 4 u 8 muestras. El borde de cada chunk las usa todas, así que no hay rendijas entre dos chunks con distinto detalle.
- **Hierba y piedrecitas:** la mitad de matas a partir de 26 m, y nada en los chunks que no tienen.

Un cambio del terreno en una zona descargada queda en los datos, y la colisión nueva ya lo lleva.

## Por qué no se descargan también los datos

Una región ocupa unos 370 MB, que un PC modesto tiene de sobra, y desde un alto se ve entera. Descargar los datos obligaría a leer del disco al conducir. Hará falta si algún día hay una región mucho mayor; entonces bastaría con que `TerrainService` pidiera los chunks a `RegionArchive`.

## Medidas

Ryzen 7 5800X y Radeon RX 9070 XT, a 1600 × 900, calidad alta, parado junto a la cabaña del valle:

| | Tiempo por imagen |
|---|---|
| Antes de las zonas | 5,1 ms |
| Con zonas | 3,3 ms |

Una imagen cada 16,7 ms son 60 por segundo. No se ha medido en un equipo modesto.
