# ADR-0008 — Hierba, árboles y rocas

**Estado:** Propuesta, pendiente de la evaluación manual de la [fase B](../mvp-phase-b-vegetation.md)  
**Fecha:** 30-12-2026

## Decisión

**La hierba es un dato del terreno:** un byte por muestra, junto a las capas. No se deduce del suelo, porque rodar sobre tierra firme no la deforma y sí la aplasta.

- Tiene su propia textura. Marcarla no rehace la malla ni la colisión, que es lo caro.
- Las matas se colocan solas en la GPU, como las piedras.
- No interviene en la masa, la resistencia ni el agarre.

**Los árboles y las rocas no se guardan.** Se calculan a partir de una semilla y del terreno inicial. Su altura sale de la roca del fondo, que no cambia, para que coincidan también en una partida con otro relieve.

- Chocan en una capa de física propia. Las ruedas no la ven: solo choca la carrocería.
- `DeformationService` rechaza cualquier herramienta a menos de 0,6 m. Así vale para todas, también al volcar.

## Consecuencias

- **Cambiar la semilla, los desvíos o los cierres mueve los árboles en las partidas guardadas.** Si uno cae sobre el vehículo o el personaje, se recolocan al cargar.
- Cuando los árboles se puedan cortar o mover, habrá que guardar los que cambien. Bastará con su índice y su estado.
- El esquema de guardado pasa a la versión 4. Las partidas anteriores reciben hierba donde el suelo sigue como al principio.
