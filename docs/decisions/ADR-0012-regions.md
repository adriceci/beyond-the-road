# ADR-0012 — Varias regiones en una partida

**Estado:** Implementada; pendiente de evaluación manual  
**Fecha:** 31-12-2026

## Decisión

**Regiones separadas, no un mapa continuo.** Hay cinco: el valle, el bosque salvaje, los altos de roca, el paso helado y el territorio perdido. Se abren por reputación (`RegionCatalog`) y se viaja desde el mapa de expedición, con el vehículo aparcado en la zona de un sitio.

- Cada región es una escena propia, con su generador, su clima y sus encargos. Solo hay una en memoria.
- **Lo que se queda en la región:** el terreno, los árboles, las planchas, las vallas, los coches atascados, el tiempo y los encargos.
- **Lo que viaja:** el vehículo con su carga y sus averías, los demás vehículos, las herramientas, los repuestos, el dinero, la reputación y la hora.
- Una partida guarda completa la región actual y comprimidas las demás (`RegionArchive`). Un hoyo cavado en una región sigue ahí al volver.
- Una partida se abre siempre en su región, aunque se esté en otra.

Los materiales nuevos son nieve, arena y asfalto. Se ponen por zonas con `GroundPatch`, sin tocar el código.

## Consecuencias

- Al viajar hay una pantalla de carga de unos segundos.
- Las regiones no visitadas no ocupan nada. Cada visitada suma sus megas a la partida.
- Si lo guardado de una región estuviera dañado, esa región empieza de nuevo y el resto de la partida se conserva.
- No se puede viajar con planchas puestas ni con el cabrestante enganchado: se quedarían atrás.
