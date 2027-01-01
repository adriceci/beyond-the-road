# Modelos y animaciones

**Fecha:** 30-12-2026
**Estado:** En el juego, salvo lo que se indica en [lo que falta por usar](#lo-que-falta-por-usar).
**Relacionado con:** [dirección visual](art-direction.md), [audio](audio.md) y [GDD](GDD.md)

Aquí está el diseño 3D del personaje, las cinco herramientas, el vehículo, las construcciones y el escenario, con una animación de referencia para cada acción que existe hoy.

![La cabaña, el tablón, el vehículo y el bosque a su escala real](images/models/scene.png)

## Qué hay en cada carpeta

| Carpeta | Contenido |
|---|---|
| `resources/models/` | Los modelos que usa el juego |
| `art/export/` | Todos los modelos en `.glb`, también los que aún no se usan |
| `art/blend/` | Los mismos modelos para abrirlos en Blender |
| `art/reference/` | Un vídeo por animación, a su velocidad real |
| `docs/images/animations/` | Una tira de seis fotogramas por animación |
| `art/source/` | El código que genera todo lo anterior |

Godot ignora la carpeta `art/` entera. Al generar los modelos, los que usa el juego se copian a `resources/models/`.

**Los modelos se generan desde el código.** Si se cambia un `.blend` a mano, la siguiente generación lo sobrescribe. Para seguir a mano, hay que guardar una copia fuera de `art/blend/`.

## Modelos

![Personaje, herramientas y vehículo a la misma escala](images/models/scale.png)

### Personaje

![Personaje](images/models/character.png)

- 1,79 m, 2.944 triángulos y 28 huesos. Los huesos usan los nombres humanoides de Godot, para poder probar animaciones de otras fuentes.
- `Backpack` (la mochila) es una pieza aparte, porque no cabe en el asiento y hay que ocultarla al subir.
- El hueso `Tool` marca dónde va la herramienta. Basta con colgarla de él, sin ajustar nada.

### Herramientas

![Pala, pisón, rastrillo, motosierra y pico](images/models/tools.png)

| Modelo | Triángulos | Piezas propias |
|---|---|---|
| `shovel` | 312 | `Load`, el montón de material. El código ya cambia su tamaño y color |
| `tamper` | 212 | — |
| `rake` | 300 | — |
| `chainsaw` | 808 | `Chain`, la cadena. Animaciones `engine_idle` y `cutting`, de 0,1 s en bucle |
| `pickaxe` | 192 | — |

Todas llevan tres marcas: `GripRight`, `GripLeft` y `Tip` (la punta que trabaja). Menos la motosierra, ninguna tiene animación propia: las mueven las manos.

### Vehículo

![Vehículo](images/models/vehicle.png)

- 3,2 m de largo, 1,69 m de ancho y 1,78 m hasta el techo (2,18 m con el equipaje). 9.380 triángulos.
- Las ruedas, la suspensión, el giro y la caja de carga están exactamente donde las tiene hoy el vehículo provisional.
- Piezas que se mueven: `DoorLeft`, `DoorRight`, `Tailgate`, `SteeringWheel` y las cuatro ruedas. `RoofGear` (el equipaje) se puede ocultar.
- Marcas: `DriverSeat`, `DoorMarkLeft`, `TailgateMark` y `BedSideMark` (dónde se coloca el personaje), `CargoBed`, faros, escape y enganches.

![Los cinco vehículos](images/models/vehicles.png)

Los otros cuatro (de trabajo, camioneta, expedición y grúa) salen de estirar el morro, la caja y las aletas de este y añadirle piezas: `SPECS` y `EXTRAS` en `art/source/vehicle_model.py`. La cabina es la misma, así que valen todas las animaciones. Sus medidas de juego están en `resources/vehicles/` y tienen que coincidir con las del modelo; `test_vehicles` lo comprueba.

### Cabaña y refugio

![Cabaña y refugio, por delante y por detrás](images/models/places.png)

| Modelo | Triángulos | Planta | Piezas |
|---|---|---|---|
| `cabin` | 7.204 | 5,4 × 4,4 m | `Base`, `Walls`, `Roof`, `Details` |
| `refuge` | 3.104 | 5,6 × 6 m | Las mismas, más `Pole` (mástil) y `Flag` (bandera) |

- Conservan la planta, la altura, los colores y la orientación de las construcciones provisionales. El zócalo baja más de un metro bajo el suelo, para las cuestas.
- Son solo el exterior: la puerta no se abre.
- Marcas: `Smoke` (humo), `Lantern` (luz del farol) y `DoorMark` (delante de la puerta).

### Tablones

![Tablón de la cabaña, tablón del refugio y el personaje leyendo](images/models/boards.png)

`notice_board` (864 triángulos) es el de la cabaña y `notice_board_refuge` (748), el del refugio, con el tejadillo azul.

- Cada hoja (`Paper1`, `Paper2`…) es una pieza suelta que gira desde su chincheta. Se puede quitar al aceptar un encargo.
- `ReadMark` indica dónde se coloca el personaje para la animación `board_read`.

### Bosque

![Abeto fino, abeto ancho, árbol seco, arbusto y hierba](images/models/forest.png)

| Modelo | Triángulos | Uso |
|---|---|---|
| `fir_slim` | 146 | Abeto fino |
| `fir_wide` | 118 | Abeto ancho |
| `leafy` | 233 | Árbol de hoja ancha |
| `fir_slim_thin`, `fir_wide_thin`, `leafy_thin` | 169, 137, 239 | Los mismos con pocas ramas y hojas, para la montaña |
| `grass_tuft` | 8 | Mata de hierba. Hay miles a la vista: con más triángulos se nota en el rendimiento |
| `fir_dead` | 288 | Sin usar: propuesta para zonas quemadas o encharcadas |
| `bush` | 136 | Sin usar: propuesta para los bordes del bosque |

El tronco mantiene el grosor y las siete caras de las que parte el corte, así que las ranuras de la motosierra encajan. `Trunk` y `Crown` (copa) van separados, para poder cortar el árbol.

### Troncos y elementos del camino

![Tocón, tronco, caja, señal, valla y valla rota](images/models/wood.png)

| Modelo | Triángulos | Uso |
|---|---|---|
| `log` | 80 | Cualquier trozo cortado. Mide 1 m: `Bark` se estira hasta el largo real y las tapas `EndBase` y `EndTop` se mueven a los extremos |
| `stump` | 85 | Tocón de 0,3 m. Para otra altura se estira `Bark` y se sube `Top` |
| `supply_crate` | 168 | Caja de suministros de 25 kg, con el tamaño que ocupa en el vehículo |
| `signpost` | 192 | Señal vieja. Cada flecha gira por separado |
| `fence`, `fence_broken` | 60 y 72 | Tramo de valla de 2 m con un solo poste; el tramo siguiente pone el otro |

Las señales y las vallas están en el valle desde la [fase G](mvp-phase-g-closing.md).

### Rocas y piedras

![Tres rocas, dos piedras, grava y terrón](images/models/rocks.png)

| Modelo | Triángulos | Uso |
|---|---|---|
| `rock_a`, `rock_b`, `rock_c` | 36 a 48 | Rocas que cortan el paso. La B tiene musgo |
| `stone_a`, `stone_b` | 30 | Piedras pequeñas del camino y las que saltan al picar |
| `gravel_chip`, `earth_clod` | 5 y 16 | Grava suelta sobre el suelo. El terrón está sin usar |

Las rocas y las piedras no tienen entrantes. Por eso el pico puede quitarles trozos. Los huecos de los golpes los hace el código.

## Animaciones del personaje

En las que son un avance o un giro («la posición es…»), el juego no reproduce la animación: la coloca en el punto que toca.

### Moverse

| Animación | Cuándo | Dura | Momento clave |
|---|---|---|---|
| **idle** · [imagen](images/animations/idle.png) · [vídeo](../art/reference/idle.mp4) | Quieto | 4 s, bucle | — |
| **walk** · [imagen](images/animations/walk.png) · [vídeo](../art/reference/walk.mp4) | W A S D, 2,2 m/s | 0,825 s, bucle | Pisa en 0 (derecho) y 0,41 s |
| **run** · [imagen](images/animations/run.png) · [vídeo](../art/reference/run.mp4) | Mayúsculas, 4,5 m/s | 0,675 s, bucle | Pisa en 0 (derecho) y 0,34 s |
| **jump_rise** · [imagen](images/animations/jump_rise.png) · [vídeo](../art/reference/jump_rise.mp4) | Espacio, al despegar | 0,475 s | Acaba en el punto más alto |
| **jump_fall** · [imagen](images/animations/jump_fall.png) · [vídeo](../art/reference/jump_fall.mp4) | Al caer, tras un salto o por un desnivel | 0,5 s, bucle | — |
| **jump_land** · [imagen](images/animations/jump_land.png) · [vídeo](../art/reference/jump_land.mp4) | Al tocar el suelo | 0,35 s | Contacto en 0 |

![walk](images/animations/walk.png)

![jump_rise](images/animations/jump_rise.png)

La altura del salto la pone el juego. La animación solo cambia la postura.

### Herramientas

| Animación | Cuándo | Dura | Momento clave |
|---|---|---|---|
| **hold_shovel** · [imagen](images/animations/hold_shovel.png) · [vídeo](../art/reference/hold_shovel.mp4) | Con la pala en la mano | 3 s, bucle | — |
| **hold_tamper** · [imagen](images/animations/hold_tamper.png) · [vídeo](../art/reference/hold_tamper.mp4) | Con el pisón | 3 s, bucle | — |
| **hold_rake** · [imagen](images/animations/hold_rake.png) · [vídeo](../art/reference/hold_rake.mp4) | Con el rastrillo | 3 s, bucle | — |
| **hold_chainsaw** · [imagen](images/animations/hold_chainsaw.png) · [vídeo](../art/reference/hold_chainsaw.mp4) | Con la motosierra | 3 s, bucle | — |
| **hold_pickaxe** · [imagen](images/animations/hold_pickaxe.png) · [vídeo](../art/reference/hold_pickaxe.mp4) | Con el pico | 3 s, bucle | — |
| **tool_swap** · [imagen](images/animations/tool_swap.png) · [vídeo](../art/reference/tool_swap.mp4) | Teclas 1 a 9 y rueda del ratón | 0,4 s | Cambia el modelo en 0,2 s |
| **shovel_dig** · [imagen](images/animations/shovel_dig.png) · [vídeo](../art/reference/shovel_dig.mp4) | Pala, clic izquierdo | 0,5 s, bucle | Clava en 0,24 s; el suelo cambia al final |
| **shovel_deposit** · [imagen](images/animations/shovel_deposit.png) · [vídeo](../art/reference/shovel_deposit.mp4) | Pala, clic derecho | 0,4 s, bucle | Cae el material en 0,26 s; el suelo cambia al final |
| **shovel_stump** · [imagen](images/animations/shovel_stump.png) · [vídeo](../art/reference/shovel_stump.mp4) | Pala sobre un tocón | 1 s, bucle; se repite 4 veces | Clava en 0,18 s; hace palanca en 0,42 y 0,76 s |
| **tamper_compact** · [imagen](images/animations/tamper_compact.png) · [vídeo](../art/reference/tamper_compact.mp4) | Pisón, clic izquierdo | 0,5 s, bucle | Golpea al final, cuando cambia el suelo |
| **rake_level** · [imagen](images/animations/rake_level.png) · [vídeo](../art/reference/rake_level.mp4) | Rastrillo, clic izquierdo | 0,5 s, bucle | Apoya en 0, levanta en 0,28 s |
| **chainsaw_tree_low** · [imagen](images/animations/chainsaw_tree_low.png) · [vídeo](../art/reference/chainsaw_tree_low.mp4) | Motosierra, árbol cortado a 0,22 m | 3 s | La posición es el avance del corte |
| **chainsaw_tree_high** · [imagen](images/animations/chainsaw_tree_high.png) · [vídeo](../art/reference/chainsaw_tree_high.mp4) | Motosierra, árbol cortado a 1,30 m | 3 s | Se mezcla con la anterior según la altura |
| **chainsaw_log** · [imagen](images/animations/chainsaw_log.png) · [vídeo](../art/reference/chainsaw_log.mp4) | Motosierra, tronco en el suelo | 1,5 s | La posición es el avance del corte |
| **pickaxe_break** · [imagen](images/animations/pickaxe_break.png) · [vídeo](../art/reference/pickaxe_break.mp4) | Pico, sobre una roca | 1 s, bucle; 4 golpes | Arriba del todo en 0,85 s; golpea al final |

![shovel_dig](images/animations/shovel_dig.png)

![chainsaw_tree_low](images/animations/chainsaw_tree_low.png)

![pickaxe_break](images/animations/pickaxe_break.png)

### Troncos, carga y encargos

| Animación | Cuándo | Dura | Momento clave |
|---|---|---|---|
| **drag_grab** · [imagen](images/animations/drag_grab.png) · [vídeo](../art/reference/drag_grab.mp4) | X, al coger un tronco | 0,5 s | Agarra en 0,32 s |
| **drag_idle** · [imagen](images/animations/drag_idle.png) · [vídeo](../art/reference/drag_idle.mp4) | Con el tronco cogido, quieto | 2 s, bucle | — |
| **drag_walk** · [imagen](images/animations/drag_walk.png) · [vídeo](../art/reference/drag_walk.mp4) | Con el tronco cogido, 1,21 m/s | 1,25 s, bucle | Pisa en 0 y 0,625 s |
| **drag_release** · [imagen](images/animations/drag_release.png) · [vídeo](../art/reference/drag_release.mp4) | X, al soltarlo | 0,4 s | Suelta en 0,1 s |
| **log_push** · [imagen](images/animations/log_push.png) · [vídeo](../art/reference/log_push.mp4) | Al andar contra un tronco tumbado, 1,5 m/s | 0,8 s, bucle | Pisa en 0 y 0,4 s |
| **cargo_load** · [imagen](images/animations/cargo_load.png) · [vídeo](../art/reference/cargo_load.mp4) | F, de la mochila al vehículo | 0,8 s | Pasa el material en 0,48 s |
| **cargo_unload** · [imagen](images/animations/cargo_unload.png) · [vídeo](../art/reference/cargo_unload.mp4) | G, del vehículo a la mochila | 0,8 s | Pasa el material en 0,36 s |
| **cargo_dump** · [imagen](images/animations/cargo_dump.png) · [vídeo](../art/reference/cargo_dump.mp4) | T, vaciar la caja | 1,4 s | Cae el material en 0,48 s |
| **board_read** · [imagen](images/animations/board_read.png) · [vídeo](../art/reference/board_read.mp4) | E, junto al tablón | 2 s, bucle | — |
| **portfolio_read** · [imagen](images/animations/portfolio_read.png) · [vídeo](../art/reference/portfolio_read.mp4) | Tabulador, portafolios | 3 s, bucle | Pasa la hoja en 1,5 s. Lleva el modelo `portfolio` (168 triángulos) |
| **hold_stone** · [imagen](images/animations/hold_stone.png) · [vídeo](../art/reference/hold_stone.mp4) | Con una piedra en las manos | 3 s, bucle | — |

![drag_walk](images/animations/drag_walk.png)

![log_push](images/animations/log_push.png)

### Vehículo

| Animación | Cuándo | Dura | Momento clave |
|---|---|---|---|
| **vehicle_enter** · [imagen](images/animations/vehicle_enter.png) · [vídeo](../art/reference/vehicle_enter.mp4) | E, subir | 1,4 s | Abre en 0,22 s, cierra en 1,3 s; al final se toma el control |
| **vehicle_exit** · [imagen](images/animations/vehicle_exit.png) · [vídeo](../art/reference/vehicle_exit.mp4) | E, bajar | 1,4 s | Abre en 0,1 s, cierra en 1,18 s |
| **drive_idle** · [imagen](images/animations/drive_idle.png) · [vídeo](../art/reference/drive_idle.mp4) | Conduciendo | 2 s, bucle | — |
| **drive_steer** · [imagen](images/animations/drive_steer.png) · [vídeo](../art/reference/drive_steer.mp4) | A y D | 1 s | La posición es el giro: 0 izquierda, 0,5 recto, 1 derecha |
| **drive_throttle** · [imagen](images/animations/drive_throttle.png) · [vídeo](../art/reference/drive_throttle.mp4) | W | 0,3 s | La posición es cuánto se pisa |
| **drive_brake** · [imagen](images/animations/drive_brake.png) · [vídeo](../art/reference/drive_brake.mp4) | Espacio | 0,3 s | La posición es cuánto se pisa |
| **drive_reverse** · [imagen](images/animations/drive_reverse.png) · [vídeo](../art/reference/drive_reverse.mp4) | S, marcha atrás | 0,5 s | Al soltar, al revés |

![vehicle_enter](images/animations/vehicle_enter.png)

## Animaciones del vehículo

| Animación | Cuándo | Dura | Momento clave |
|---|---|---|---|
| **door_left_open** · [imagen](images/animations/door_left_open.png) · [vídeo](../art/reference/door_left_open.mp4) | Puerta izquierda suelta | 0,4 s | Gira 70° |
| **door_left_close** · [imagen](images/animations/door_left_close.png) · [vídeo](../art/reference/door_left_close.mp4) | Puerta izquierda suelta | 0,35 s | — |
| **door_right_open** · [imagen](images/animations/door_right_open.png) · [vídeo](../art/reference/door_right_open.mp4) | Puerta derecha | 0,4 s | Sin uso todavía |
| **door_right_close** · [imagen](images/animations/door_right_close.png) · [vídeo](../art/reference/door_right_close.mp4) | Puerta derecha | 0,35 s | Sin uso todavía |
| **tailgate_dump** · [imagen](images/animations/tailgate_dump.png) · [vídeo](../art/reference/tailgate_dump.mp4) | T, a la vez que `cargo_dump` | 1,4 s | Se abre entre 0,25 y 0,48 s |
| **steer** · [imagen](images/animations/steer.png) · [vídeo](../art/reference/steer.mp4) | A y D | 1 s | Volante ±90°, ruedas ±32°. Lo mueve el código |
| **wheels_roll** · [imagen](images/animations/wheels_roll.png) · [vídeo](../art/reference/wheels_roll.mp4) | Al rodar | 1 s, bucle | Una vuelta. Lo mueve el código |
| **suspension** · [imagen](images/animations/suspension.png) · [vídeo](../art/reference/suspension.mp4) | Al pisar baches | 1 s | Recorrido de 0,3 m. Lo mueve el código |

`vehicle_enter` y `vehicle_exit` existen también en el vehículo y mueven la puerta a la vez que el personaje. Las tres que mueve el código están solo en `compact_4x4_reference.glb`, que es para mirar, no para el juego: si estuvieran en el otro, pelearían con la física.

## Cómo funciona en el juego

| Archivo de `scripts/animation/` | Qué hace |
|---|---|
| `player_animator.gd` | Elige la animación del personaje a pie y le pone la herramienta en la mano |
| `driver_animator.gd` | Mueve a quien conduce: volante, pedales y mirada atrás |
| `vehicle_animator.gd` | Ruedas, volante, puertas y portón, y la subida y la bajada |
| `character_rig.gd` | Lo común: mezclar animaciones y repartirlas entre piernas y brazos |

**Las animaciones solo miran el juego; no lo cambian.** Los tiempos, los alcances y la carga son los de siempre.

- **Subir, bajar, cargar y vaciar** siguen siendo instantáneos por dentro. Hasta que la animación acaba no se puede andar, conducir ni empezar otra acción ([detalle](playtest-1.md)).
- **Quien conduce es otra copia del personaje.** Solo se ve una de las dos.
- **Bajar con animación** exige que haya sitio junto a la puerta. Si no lo hay, se baja por otro lado y sin animación.
- **Al trabajar, el modelo se acerca o se aleja** del punto señalado para que la herramienta caiga dentro. El cuerpo que choca no se mueve. Las distancias están en `REACH_M`.
- **Al tirar de un tronco,** el personaje lo sigue mirando aunque ande hacia atrás.
- **La cabina del vehículo ya choca** con ramas y troncos. El reparto del peso está fijado en `INERTIA_PER_KG` para que se conduzca igual que antes.
- **Tablón y portafolios** detienen el juego, pero la animación sigue.

### Al cambiar un modelo

- Los modelos animados se importan con `animation/fps = 40` (pestaña Importar). Con los 30 de serie, las acciones rápidas se desvían hasta 11 cm.
- El escenario lleva el color en los vértices y comparte un único material. Así se dibujan miles de copias de una vez y se despejan los árboles que tapan la cámara.
- La hierba y la grava solo aportan la forma: el color y el sitio los deciden sus sombreadores.

## Lo que falta por usar

- Árbol seco, arbusto y terrón: son propuestas, sin sitio decidido.
- Puerta derecha del vehículo: nadie la usa todavía.
- Las hojas del tablón no se quitan al aceptar un encargo.
- **Cavar (0,5 s) se ve con prisa.** Alargarlo cambiaría el ritmo del juego, así que es una decisión de diseño.

## Volver a generarlo

Hace falta Blender 5.3. Tarda unos tres minutos, o diez segundos con `-SkipImages`.

```powershell
powershell -ExecutionPolicy Bypass -File art/build.ps1 -Godot "C:\ruta\a\Godot_console.exe"
```

Genera todo y comprueba que las manos llegan a su agarre, que los bucles no saltan, que las ruedas no tocan la carrocería y que Godot importa cada hueso donde toca. Del escenario comprueba las piezas, las medidas y el material. Las posturas y los tiempos están en `art/source/clips.py`; las construcciones, en `places_model.py`, y el resto del escenario, en `scenery_model.py`.
