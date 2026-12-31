# ADR-0004 — Persistencia

**Estado:** Aceptada para el spike  
**Fecha:** 30-12-2026  
**Relacionado con:** apartado 14 de la [especificación](../technical-spike-01.md)

## Decisión

Una partida es un snapshot completo en un solo archivo local (`user://saves/<partida>.sav`).

| Parte | Contenido |
|---|---|
| Cabecera | Firma, versión del esquema, tamaño y SHA-256 |
| Datos | Diccionario binario de Godot comprimido con Zstandard |

- **Se guarda la masa, no la altura.** Al cargar, la altura se recalcula y da exactamente el mismo valor. Así no puede haber una partida cuya forma no cuadre con su material.
- **Todo o nada.** Terreno, inventarios, vehículo y personaje van juntos. Al cargar se comprueba todo antes de cambiar nada.
- **Escritura segura.** Se escribe en un archivo temporal, se relee para comprobarlo y solo entonces sustituye al anterior, que pasa a ser la copia (`.bak`). Si la partida principal está dañada, se carga la copia y se avisa.
- **Versiones.** Un esquema más nuevo se rechaza con un mensaje. Las partidas anteriores se actualizan al cargarlas en `SaveVersionMigrator`. El esquema 2 añadió la palada en mano y el 3 separó el terreno en capas ([ADR-0007](ADR-0007-material-layers.md)). El 4 añadió la hierba ([ADR-0008](ADR-0008-vegetation.md)) y el 5, los árboles talados, las rocas y los troncos. El 6 añadió la altura de cada corte y los golpes a las rocas, y el 7, los cortes a medias ([ADR-0009](ADR-0009-clearing.md)). El 12 añadió los charcos ([ADR-0010](ADR-0010-puddles.md)).
- El formato no admite objetos, de modo que abrir una partida ajena no ejecuta código.

## Comprobado

- Un segundo proceso de Godot carga la partida y obtiene los mismos datos, byte a byte.
- Recuperación ante archivos dañados, temporales a medias, esquemas futuros y contenido incoherente.

## Para el juego completo

- Guardar solo los chunks modificados respecto al mundo base. `TerrainChunkSerializer` ya trabaja chunk a chunk.
- ~~Guardar en segundo plano.~~ Hecho en la fase D: el estado se copia en un frame y otro hilo lo comprime, lo escribe y lo verifica. Al salir se espera a que termine. Cargar también se reparte: otro hilo lee y comprueba, y el terreno se cambia por partes con el juego detenido.
- No está probado un corte de corriente durante la escritura.
