# Informe de cierre del MVP

31-12-2026. Todo lo que el [GDD](GDD.md) pide para el MVP (apartado 18) está hecho en la rama `nightwork`. Falta que lo juegues: nadie ha evaluado todavía si es divertido.

## Qué hay

| Sistema del GDD | Dónde se ve en el juego |
|---|---|
| Vehículo y conducción | 4x4 con averías, cabrestante y carga |
| Terreno y deformación | Tierra, barro, grava y charcos; surcos, excavar, rellenar, nivelar y compactar |
| Reparación de caminos | Encargo «Arreglar el barro», medido en el propio suelo |
| Herramientas y materiales | Taller de la cabaña, donde se compran con lo ganado |
| Recuperación | Cabrestante, planchas y rescate |
| Destrucción | Árboles, troncos, rocas, vallas y señales |
| Reparación de vehículo | Neumáticos y daños mecánicos, con repuestos o en el taller |
| Misiones | Explorar, transportar suministros, llevar grava y arreglar el camino |
| Guardado | Local y versionado (versión 15); las partidas antiguas se cargan |

El GDD menciona una herramienta para aflojar el terreno. Aquí la pala excava directamente y el pico es para las rocas, como ya se aprobó en fases anteriores.

## Pruebas

Pasa todo menos una prueba, `test_c04_cutting_keeps_length_and_mass`: un tronco recién cortado rueda un poco más de lo que la prueba admite. Fallaba ya en `master` y se dejó así por decisión tuya.

## Rendimiento en el valle

Medido en este equipo (Ryzen 7 5800X, RX 9070 XT) a 1600 × 900.

| Medida | Al cerrar la fase D | Ahora | Límite |
|---|---|---|---|
| Fotograma, vehículo parado | 4,49 ms | 4,42 ms | 4,5 ms |
| Fotograma, conduciendo | 4,14 ms | 4,07 ms | — |
| Carga inicial | 5,9 s | 6,0 s | 8 s |

La diferencia por fotograma es ruido de la medida. Sigue muy cerca del límite y no se ha probado en un equipo modesto.

## Lo que solo puedes comprobar tú

| Prueba | Pregunta |
|---|---|
| D-14 | ¿Una sesión dura entre 15 y 20 minutos y te hace dudar entre opciones? |
| D-15 | ¿Se sigue el camino sin mapa? |
| E-11 | ¿Comprar, enganchar y salir de un atasco es claro y divertido? |
| F-07 | ¿Las averías se entienden y no fastidian? |
| S-14 y S-15 | ¿Distingues los suelos de oído? ¿Cansa algún sonido? |
| G-06 | ¿Romper vallas agrada? ¿Arreglar el barro se hace largo? |

Las decisiones que he tomado por ti están en [decisiones-pendientes.md](decisiones-pendientes.md).

## Después de la primera prueba

Los cambios pedidos al jugarlo están en [playtest-1.md](playtest-1.md).

## Ramas

Todo está en `nightwork`. Cada fase conserva su rama como copia: `nightwork-fase-d6`, `nightwork-fase-e`, `nightwork-fase-f`, `nightwork-fase-g-sonido`, `nightwork-fase-g-vallas` y `nightwork-fase-h`. `master` no se ha tocado.
