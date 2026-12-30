# Beyond the Road

Juego de exploración todoterreno con terreno deformable y persistente. Ahora mismo el repositorio contiene el **Technical Spike 01**: un prototipo para comprobar si Godot soporta ese terreno antes de construir el juego.

- [Diseño del juego (GDD)](docs/GDD.md)
- [Especificación del spike](docs/technical-spike-01.md)
- [Informe de salida del spike](docs/spike-01-report.md)
- [Decisiones técnicas (ADR)](docs/decisions/)

## Estado

| Fase | Contenido | Estado |
|---|---|---|
| 0 | Proyecto y documentación | Hecha |
| 1 | Terreno estático | Hecha |
| 2 | Mutación de terreno | Hecha |
| 3 | Material y conservación | Hecha |
| 4 | Deformación por rueda | Hecha |
| 5 | Personaje y herramientas | Hecha |
| 6 | Guardado y carga | Hecha |
| 7 | Chunks y medición | Hecha, pendiente de evaluación manual |

La escena muestra un terreno de 48 × 48 m con una franja de barro y un vehículo de prueba del que se puede bajar.

Al conducir:

| Control | Acción |
|---|---|
| W, S | Acelerar, frenar y marcha atrás |
| A, D | Girar |
| Ratón | Girar la cámara (vuelve sola detrás al avanzar) |
| Esc, clic | Soltar el ratón, recuperarlo |
| Espacio | Freno |
| E | Bajar (con el vehículo parado) |
| R | Devolver el vehículo al inicio |
| C | Entrar y salir del modo de observación |

A pie:

| Control | Acción |
|---|---|
| W, A, S, D y ratón | Moverse y mirar |
| Mayús | Correr |
| 1, 2, 3, 4 | Excavar, depositar, compactar, nivelar |
| Clic (mantener para repetir) | Usar la herramienta en el círculo verde |
| Clic derecho | Depositar, con cualquier herramienta: primero la palada en mano y luego la mochila |
| F, G | Dejar material en el vehículo, cogerlo |
| E | Subir al vehículo |
| Esc | Soltar el ratón |

Con la mochila llena aún se puede llevar una palada en las manos. Con la pala también llena no se puede excavar hasta depositar.

En modo de observación:

| Control | Acción |
|---|---|
| Mover el ratón | Ver los datos del punto |
| Clic | Excavar (el material se guarda en un inventario de debug) |
| Mayús + clic | Depositar lo excavado |
| Botón derecho y arrastrar | Girar la cámara |
| Botón central y arrastrar | Desplazar la cámara |
| Rueda | Acercar o alejar |

En cualquier modo, F5 guarda la partida y F9 la carga.

La forma del terreno (pendiente, ondulación, ancho y humedad del barro) se cambia en el nodo `Terrain` de `scenes/spike/terrain_spike.tscn`.

## Versión fijada

| Elemento | Valor |
|---|---|
| Motor | Godot 4.8 stable, edición estándar (sin .NET) |
| Build | `4.8.stable.official.6b1d9928d` |
| Lenguaje | GDScript tipado (declarar sin tipo es un error del proyecto) |
| Física | Jolt Physics, 60 Hz |
| Renderer | Forward+ |

No actualices el motor a mitad del spike: registra el cambio y repite las pruebas.

## Abrir y ejecutar

1. Descarga Godot 4.8 stable del [archivo oficial](https://godotengine.org/download/archive/) y descomprímelo.
2. Abre Godot, pulsa **Importar** y elige el archivo `project.godot` de esta carpeta.
3. Pulsa **F5** para ejecutar la escena principal.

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
godot --disable-vsync --path . --script res://tools/probes/performance_report.gd
```

## Carpetas

| Carpeta | Contenido |
|---|---|
| `docs/` | Diseño, especificación y decisiones técnicas (ADR) |
| `scenes/` | Escenas de Godot (`.tscn`) |
| `scripts/` | Código del juego, separado por módulo |
| `resources/` | Datos configurables, como los tipos de material |
| `tests/` | Pruebas automáticas |
| `tools/` | Ayudas de debug y sondeos técnicos |
