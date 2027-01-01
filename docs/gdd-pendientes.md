# Lo que falta del GDD

31-12-2026. Comparación del [GDD](GDD.md) (versión 0.3) con el juego tal como está en `nightwork`. La lista se hizo mirando `master` (`d5c29af`); aquí consta qué se ha hecho con cada punto. Las ideas para seguir están en [propuestas.md](propuestas.md).

## Resumen

Todos los puntos de la lista están desarrollados en `nightwork`, menos tres que **solo puedes cerrar tú**, porque hay que jugar, escuchar o medir en otro equipo:

1. **Cuánto dura una expedición.** El GDD pide de 15 a 20 minutos y sigue sin cronometrarse jugando.
2. **Rendimiento en un PC de gama media.** Hay tres calidades y margen en este equipo, pero no se ha probado en uno modesto.
3. **Un mando real.** Funciona con pulsaciones simuladas.

El ejecutable para Windows ya se genera; los pasos están en el [README](../README.md#generar-el-ejecutable).

Tampoco se han escuchado los sonidos nuevos: están generados por cálculo, como los demás.

## Restos del MVP

| GDD | Punto | Cómo ha quedado |
|---|---|---|
| 18.1 | Expedición de 15 a 20 minutos | **Sin comprobar.** Hay más encargos y más camino, pero nadie lo ha cronometrado |
| 9.3 | El reparto del peso cambia el centro de gravedad | Hecho: la carga detrás aligera la dirección y arriba hace volcar antes |
| 9.2, 9.3 | Volumen y procedencia de los materiales | Hecho: la mochila y el vehículo cuentan litros, y se sabe de dónde sale cada material |
| 10.2 | Canal que vacíe un charco | Hecho: una zanja con salida lo vacía ([ADR-0010](decisions/ADR-0010-puddles.md)) |
| 12.1 | Daño visible en la carrocería | Hecho: la chapa se abolla donde se golpea y se endereza en el taller |
| 13.1 | Ramas que se rompen | Hecho |
| 14.5 | Guardar tras las operaciones importantes | Hecho: guardado automático y varias partidas |
| 20, RSK-009 | Rendimiento en un PC de gama media | **Sin medir ahí.** En este equipo, 3,3 ms por imagen; el límite fijado es 4,5 |

## Vehículo y conducción (apartados 4 y 5)

| GDD | Punto | Cómo ha quedado |
|---|---|---|
| 5.4 | Neumáticos, suspensión elevada, defensas, snorkel, portaequipajes y contenedores | Hecho: 13 mejoras en el taller, casi todas con alguna pega |
| 5.3 | Marchas y reductora | Hecho |
| 5.3, 16.1 | 2WD, 4WD y bloqueo del diferencial | Hecho |
| 5.3 | Luces | Hecho |
| 5.2, 11.2 | Presión de neumáticos y compresor | Hecho |
| 5.2, 16.1 | Combustible | Hecho |
| 11.2 | Gato hidráulico | Hecho |
| 5.1 | Los otros cuatro tipos de vehículo | Hecho: se compran en el taller. Comparten cabina y cambian morro, caja, ruedas y medidas |

## Mundo y clima (apartado 3)

| GDD | Punto | Cómo ha quedado |
|---|---|---|
| 3.4 | Lluvia, secado y temperatura | Hecho ([ADR-0011](decisions/ADR-0011-weather.md)) |
| 3.2 | Las otras cuatro regiones | Hecho: bosque salvaje, altos de roca, paso helado y territorio perdido, de 80 × 256 m ([ADR-0012](decisions/ADR-0012-regions.md)) |
| 7.3 | Nieve, arena y asfalto | Hecho: son materiales del terreno, se excavan y se depositan |
| 14.4 | Cargar y descargar zonas al moverse | Hecho para la colisión y el detalle de la malla. Los datos de la región siguen en memoria ([ADR-0013](decisions/ADR-0013-zones.md)) |
| 17.1 | Niebla y atardeceres | Hecho |
| 17.1 | Barro en el vehículo | Hecho: se pega al rodar y lo limpian los charcos y la lluvia, también en marcha |

## Encargos y progresión (apartados 4 y 15)

| GDD | Punto | Cómo ha quedado |
|---|---|---|
| 15.1 | Encargos de recuperación | Hecho: coches atascados que se sacan con el cabrestante |
| 15.1 | Encargos de acceso provisional | Hecho |
| 15.1 | Más variedad | Hecho: cada región nueva tiene cinco encargos propios |
| 4, 15.3 | Reputación y desbloqueo | Hecho: abre encargos, mejoras, vehículos y regiones |
| 15.3 | Mejoras de vehículo como recompensa | Hecho |

## Personaje y herramientas (apartados 6 y 11)

| GDD | Punto | Cómo ha quedado |
|---|---|---|
| 6.2, 10.3 | Inspeccionar el terreno | Hecho: tecla I |
| 6.4 | Herramientas en el vehículo, con peso y volumen | Hecho |
| 11.1 | Aflojar tierra compacta con el pico | Hecho |

## Interfaz (apartado 16)

| GDD | Punto | Cómo ha quedado |
|---|---|---|
| 16.1 | Brújula y minimapa | Hecho. Se pueden quitar en Opciones |
| 16.3 | Mapa de expedición | Hecho: tecla M. Desde él se viaja a otra región |
| 16.3 | Personalización del vehículo | Hecho: mejoras a la vista y ocho colores |
| 16.1 | Tracción, diferencial, combustible y temperatura en el cuadro | Hecho |

## Lo que el GDD no menciona

| Punto | Cómo ha quedado |
|---|---|
| Mando y cambio de teclas | Hecho. **Falta probarlo con un mando real** |
| Opciones de imagen | Hecho: ventana, sincronización, escala y tres calidades |
| Varias partidas guardadas | Hecho |
| Ayuda para la primera partida | Hecho: consejos que salen cuando hacen falta |
| Versión para instalar o compartir | Ejecutable de Windows generado y probado en este equipo. Va sin firmar, así que Windows avisa al abrirlo en otro |

## Cuestiones abiertas del propio GDD (apartado 0.3)

He seguido con la opción más natural en cada una. Están en [decisiones pendientes](decisiones-pendientes.md) para que las confirmes.

| Cuestión | Lo que se ha hecho |
|---|---|
| Modelo de conducción | Simulación accesible (23) |
| Estructura del mundo | Regiones separadas que se abren con la reputación (24) |
| Vehículos ficticios o con licencia | Ficticios (25) |
| Alcance de las actividades a pie | Una parte grande del juego, como hasta ahora |
| Godot, renderer y físicas | Godot 4.8, Forward+ y Jolt (26) |
| Hardware mínimo | Sin decidir: falta medir en un equipo modesto (27) |
| Economía y progresión | Dinero para comprar y reputación para abrir (28) |
