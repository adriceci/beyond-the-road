# Beyond the Road

Juego de exploración todoterreno con terreno deformable y persistente. Ahora mismo el repositorio contiene el **Technical Spike 01**: un prototipo para comprobar si Godot soporta ese terreno antes de construir el juego.

- [Diseño del juego (GDD)](docs/GDD.md)
- [Especificación del spike](docs/technical-spike-01.md)
- [ADR-0001: representación del terreno](docs/decisions/ADR-0001-terrain-representation.md)

## Estado

| Fase | Contenido | Estado |
|---|---|---|
| 0 | Proyecto y documentación | Hecha |
| 1 | Terreno estático | Pendiente |
| 2 | Mutación de terreno | Pendiente |
| 3 | Material y conservación | Pendiente |
| 4 | Deformación por rueda | Pendiente |
| 5 | Personaje y herramientas | Pendiente |
| 6 | Guardado y carga | Pendiente |
| 7 | Chunks y medición | Pendiente |

La escena actual solo tiene cámara, luz, una cuadrícula de 32 × 32 m y un panel de datos. Todavía no hay terreno ni controles.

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
godot --headless --path . --script res://tests/smoke_test.gd
godot --headless --path . --script res://tools/probes/heightmap_probe.gd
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
