# Beyond the Road

Juego de exploración todoterreno con terreno deformable y persistente. El **Technical Spike 01** demostró que Godot soporta ese terreno. Sobre él se está construyendo el MVP.

- [Diseño del juego (GDD)](docs/GDD.md)
- [Especificación del spike](docs/technical-spike-01.md)
- [Informe de salida del spike](docs/spike-01-report.md)
- [Fase A del MVP: grava y capas](docs/mvp-phase-a-materials.md) y su [informe](docs/phase-a-report.md)
- [Fase B del MVP: hierba, bosque y obstáculos](docs/mvp-phase-b-vegetation.md) y su [informe](docs/phase-b-report.md)
- [Fase C del MVP: talar y despejar](docs/mvp-phase-c-clearing.md) y su [informe](docs/phase-c-report.md)
- [Fase D del MVP: primera expedición](docs/mvp-phase-d-expedition.md) y su [informe](docs/phase-d-report.md)
- [Fase E del MVP: taller y recuperación](docs/mvp-phase-e-garage.md)
- [Fase F del MVP: averías y reparación](docs/mvp-phase-f-repair.md)
- [Fase G del MVP: vallas, señales y arreglo del camino](docs/mvp-phase-g-closing.md)
- [Informe de cierre del MVP](docs/mvp-report.md)
- [Decisiones pendientes de aprobar](docs/decisiones-pendientes.md)
- [Lo que falta del GDD](docs/gdd-pendientes.md) y [propuestas, ya desarrolladas](docs/propuestas.md)
- [Dirección visual](docs/art-direction.md)
- [HUD y menú de pausa](docs/hud.md)
- [Audio](docs/audio.md) y [créditos de los sonidos](docs/audio-credits.md)
- [Decisiones técnicas (ADR)](docs/decisions/)

## Estado

| Etapa | Contenido | Estado |
|---|---|---|
| Spike 01 | Terreno deformable, vehículo, herramientas y guardado | Aprobado |
| MVP, fase A | Grava, capas de materiales y aspecto del suelo | Aprobada |
| MVP, fase B | Hierba, bosque y desvíos | Aprobada |
| MVP, fase C | Talar, cortar, arrastrar y romper rocas | Aprobada |
| MVP, fase D | Región con camino, encargos y entregas | Terminada. Falta tu evaluación manual |
| MVP, fase E | Taller, cabrestante, planchas y rescate | Terminada. Falta tu evaluación manual |
| MVP, fase F | Averías del vehículo y reparaciones | Terminada. Falta tu evaluación manual |
| MVP, fase G, sonido | Motor, suelo, herramientas, bosque, avisos y volúmenes | Terminada. Falta que la escuches |
| MVP, fase G, cierre | Vallas y señales que se rompen y encargo de arreglar el camino | Terminada. Falta tu evaluación manual |
| Después del MVP | Regiones, clima, cinco vehículos y sus mejoras, reputación, mapa, opciones, camino de troncos y furgoneta de suministros | Desarrollado en `nightwork`. Falta tu evaluación manual |

Al empezar se elige una partida o se crea una nueva. Con la reputación se abren otras cuatro regiones: se viaja desde el mapa (M), con el vehículo aparcado en la zona de un sitio.

El juego arranca en el valle: 80 × 320 m, con un camino de unos 310 m, dos tramos de barro con su desvío, un derrumbe de grava, un tronco cruzado y una subida con piedras. Está en `scenes/region/valley.tscn`.

Los encargos se aceptan a pie, en el tablón de la cabaña: cada hoja clavada es uno, y se pueden llevar varios a la vez. Con Tab se ven los aceptados y su progreso. Para terminarlos, sube al refugio, deja el vehículo en la zona pintada y mira su tablón. El de arreglar el barro se mide en el propio suelo: tiene que aguantar un vehículo. Los suministros se cargan solos al aceptar, con el vehículo en la zona de la cabaña. La grava hay que conseguirla; si llevas menos de la pedida, puedes cobrar la parte o volver a por más.

Con lo que se gana se compran herramientas en el banco de trabajo que hay junto a la cabaña. En el valle se empieza con las manos (tecla 1), la pala (2) y la motosierra (3); en la zona de pruebas están todas desde el principio.

La zona de pruebas anterior se conserva, con su propia partida guardada. Para abrirla en Godot, haz doble clic en `scenes/spike/terrain_spike.tscn` y pulsa **F6**. Muestra un bosque de 48 × 48 m con un camino, dos tramos de barro, un derrumbe de grava y un vehículo de prueba del que se puede bajar.

Para reparar un tramo: carga grava en el derrumbe, vuélcala o deposítala sobre las rodadas, nivélala y compáctala. Hacen falta unos 460 kg por tramo. También se puede rodear por un desvío entre los árboles: el primero sale a la izquierda y pasa junto a la grava; el segundo, a la derecha.

Al final del camino hay un tronco cruzado que el vehículo no puede pasar. Hay que cortarlo con la motosierra y apartar los trozos, a mano o empujándolos. También se puede abrir un atajo talando árboles.

El camino tiene tramos llanos y tramos castigados, con ondulaciones, roderas y baches, y piedras pequeñas que sacuden y frenan el vehículo. Las piedras y los troncos tumbados se hunden al pasarles por encima, más cuanto más cargado vaya.

No se puede trabajar el suelo a menos de 0,6 m de un árbol, un tocón o una roca, ni debajo de un tronco: el círculo se pone rojo.

Un tocón bajo se saca con la pala, manteniendo el clic unos 4 segundos. Tiene que quedar como mucho un 10 % del árbol; si es más alto, primero hay que rebajarlo con la motosierra.

Al conducir:

| Control | Acción |
|---|---|
| W, S | Acelerar, frenar y marcha atrás |
| A, D | Girar |
| Ratón | Girar la cámara (vuelve sola detrás al avanzar) |
| Esc | Menú de pausa: guardar, cargar, controles, opciones y salir |
| Espacio | Freno |
| E | Bajar (con el vehículo parado) |
| R | Pedir un rescate: el vehículo vuelve a la cabaña por 80 € |
| Z | Tracción: trasera, a las cuatro o reductora |
| B | Bloquear el diferencial |
| N | Desinflar o inflar los neumáticos, parado |
| L | Luces |
| M | Mapa de expedición. También a pie |
| V, X | Con el cable enganchado: recoger (mantener) y soltarlo. También a pie |
| C | Entrar y salir del modo de observación |

A pie:

| Control | Acción |
|---|---|
| W, A, S, D y ratón | Moverse y mirar |
| Mayús | Correr. El peso de la mochila frena: desde 40 kg se corre menos y desde 60 kg ya no se puede |
| Espacio | Saltar |
| Tab | Ver los contratos aceptados, también al volante |
| 1 a 9 | Herramienta de ese hueco. En el taller se elige cuál va en cada uno |
| Motosierra | Corta un árbol, un tocón o un tronco justo por la línea |
| Pico | Abre un hueco en la roca donde está el círculo. Lo picado queda alrededor como piedras pequeñas. Sobre una de ellas, la convierte en grava |
| Manos | Coge una piedra pequeña y la deja donde está el círculo |
| Cabrestante | Engancha el cable del vehículo al árbol, la roca o el tronco señalado |
| Planchas | Pone una plancha en el suelo o recoge la señalada |
| Varilla | Se clava en el suelo y dice si aguanta el vehículo cargado, solo vacío o nada |
| E, arrastrando un tronco | Repone la valla o la señal rota de al lado. Sobre el barro, asienta el trozo atravesado para hacer un camino de troncos |
| Rueda del ratón | Herramienta siguiente (arriba) o anterior (abajo) |
| X | Arrastrar un trozo de tronco, soltarlo. Tumbado también se empuja andando contra él: va hacia donde andas y gira si le das por un extremo |
| I | Inspeccionar el suelo |
| J | Poner o quitar el gato, junto a una rueda |
| H (mantener) | Reparar el vehículo parado con un kit |
| Clic (mantener) | Usar la herramienta donde está la marca verde. Al soltar se para donde esté |
| Clic derecho | Depositar, con cualquier herramienta: primero la palada en mano y luego la mochila |
| Q | Elegir qué material depositar o volcar |
| F, G | Dejar material en el vehículo, cogerlo |
| T | Volcar 100 kg detrás del vehículo |
| E | Subir al vehículo, mirar el tablón o abrir el taller, lo que esté más cerca |
| Esc | Menú de pausa |

Las teclas se cambian en Opciones. También se puede jugar con mando.

Con la mochila llena aún se puede llevar una palada en las manos. Con la pala también llena no se puede excavar hasta depositar.

En modo de observación:

| Control | Acción |
|---|---|
| Mover el ratón | Ver los datos y las capas del punto |
| Clic | Excavar (el material se guarda en un inventario de debug) |
| Mayús + clic | Depositar lo excavado |
| Botón derecho y arrastrar | Girar la cámara |
| Botón central y arrastrar | Desplazar la cámara |
| Rueda | Acercar o alejar |

En cualquier modo, F5 guarda la partida sin detener el juego y F9 la carga. Las partidas anteriores a la fase A se cargan bien, pero conservan su terreno: no tienen derrumbe. Todas reciben hierba, árboles y el tronco cruzado.

La forma del terreno (pendiente, tramos de barro, desvíos, derrumbe), el bosque, el tronco cruzado, los charcos y la cantidad de hierba se cambian en el nodo `Terrain` de cada escena.

## Versión fijada

| Elemento | Valor |
|---|---|
| Motor | Godot 4.8 stable, edición estándar (sin .NET) |
| Build | `4.8.stable.official.6b1d9928d` |
| Lenguaje | GDScript tipado (declarar sin tipo es un error del proyecto) |
| Física | Jolt Physics, 60 Hz |
| Renderer | Forward+ |

No actualices el motor a mitad de una fase: registra el cambio y repite las pruebas.

## Abrir y ejecutar

1. Descarga Godot 4.8 stable del [archivo oficial](https://godotengine.org/download/archive/) y descomprímelo.
2. Abre Godot, pulsa **Importar** y elige el archivo `project.godot` de esta carpeta.
3. Pulsa **F5** para jugar. El valle tarda unos segundos en prepararse. La zona de pruebas anterior es `scenes/spike/terrain_spike.tscn`: ábrela y pulsa **F6**.

## Pruebas

Desde esta carpeta, cambiando `godot` por la ruta del ejecutable que termina en `_console.exe`. La primera línea solo hace falta en una copia recién descargada:

```powershell
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd
```

Para ejecutar solo una parte, añade `-- materials` (parte del nombre del archivo) al final.

Para repetir las mediciones de rendimiento:

```powershell
godot --headless --path . --script res://tools/probes/heightmap_probe.gd
godot --headless --path . --script res://tools/probes/terrain_build_probe.gd
godot --headless --fixed-fps 60 --path . --script res://tools/probes/wheel_interval_probe.gd
godot --headless --fixed-fps 60 --path . --script res://tools/probes/repaired_ground_probe.gd
godot --headless --fixed-fps 60 --path . --script res://tools/probes/road_repair_probe.gd -- 500 460
godot --disable-vsync --path . --script res://tools/probes/performance_report.gd
```

## Generar el ejecutable

Hacen falta las plantillas de exportación de Godot 4.8 (en Godot, **Editor > Administrar plantillas de exportación**). En este equipo ya están las de Windows de 64 bits.

```powershell
godot --headless --path . --export-release "Windows" build/BeyondTheRoad.exe
```

Sale un solo archivo de unos 112 MB que funciona sin instalar Godot. La carpeta `build/` no se guarda en git. Usa las mismas partidas que el juego abierto desde Godot.

No actives `editor/export/convert_text_resources_to_binary` en el proyecto: con esa conversión se perdían datos de las escenas y el valle salía vacío. Lo vigila `test_project_baseline`.

## Carpetas

| Carpeta | Contenido |
|---|---|
| `docs/` | Diseño, especificación y decisiones técnicas (ADR) |
| `scenes/` | Escenas de Godot (`.tscn`) |
| `scripts/` | Código del juego, separado por módulo |
| `resources/` | Datos configurables, como los tipos de material |
| `tests/` | Pruebas automáticas |
| `tools/` | Ayudas de debug y sondeos técnicos |
