# Technical Spike 01 — Informe de salida

**Fecha:** 30-12-2026  
**Estado:** Pendiente de evaluación manual

## Recomendación: GO WITH CHANGES

Godot 4.8 soporta el terreno que necesita Beyond the Road: se deforma, colisiona con la forma que se ve, conserva el material y se guarda. Para lograrlo hubo que cambiar cuatro cosas del planteamiento inicial, ya incorporadas:

1. **La masa es el dato principal** y la altura se deriva de ella ([ADR-0002](decisions/ADR-0002-material-unit.md)).
2. **La GPU da el relieve a la malla.** Reconstruirla en GDScript costaba 9 ms por cambio ([ADR-0001](decisions/ADR-0001-terrain-representation.md)).
3. **Chunks de 16 m con una muestra cada 12,5 cm** ([ADR-0003](decisions/ADR-0003-chunking.md)).
4. **Los cambios de las ruedas se agrupan** 20 veces por segundo ([ADR-0006](decisions/ADR-0006-wheel-deformation.md)).

La recomendación es técnica. Si conducir, hundirse y reparar resulta divertido solo puede decidirlo la evaluación manual.

![Surcos de tres pasadas, un hoyo y un montículo sobre el límite entre chunks](images/spike-01-ruts.png)

## Rendimiento

`tools/probes/performance_report.gd`, en la escena real.

Equipo: Ryzen 7 5800X, Radeon RX 9070 XT, 32 GB, Windows 11, 1600 × 900, Forward+, Jolt a 60 Hz, compilación de depuración, sin sincronización vertical.

| Medida | Mediana | Percentil 95 | Peor |
|---|---|---|---|
| Frame con el vehículo parado | 0,52 ms | 0,86 ms | 4,47 ms |
| Frame deformando el terreno | 0,52 ms | 0,91 ms | 6,64 ms |
| **Actualización completa por las ruedas** | **3,44 ms** | **4,66 ms** | **5,37 ms** |
| — Cálculo | 1,66 ms | 2,61 ms | 2,72 ms |
| — Malla | 0,60 ms | 0,93 ms | 1,01 ms |
| — Colisión | 1,01 ms | 1,94 ms | 2,37 ms |
| Pala: de la orden a la colisión efectiva | 1,36 ms | 2,02 ms | 2,13 ms |
| Lo mismo en la esquina de cuatro chunks | 4,02 ms | 5,21 ms | 5,88 ms |
| Guardar los 9 chunks | 30 ms | 33 ms | 33 ms |
| Cargar los 9 chunks | 467 ms | 475 ms | 475 ms |

El presupuesto provisional era de 5 ms por actualización. Se cumple salvo en el peor caso y en la esquina de cuatro chunks. Las filas de las ruedas no incluyen el trabajo que Jolt aplaza hasta la siguiente consulta; las de la pala sí.

| Dato | Valor |
|---|---|
| Actualizaciones por segundo al conducir | 20 |
| Vértices y triángulos por chunk | 16 641 y 32 768 |
| Datos por chunk | 0,57 MB en memoria y 0,26 MB de textura |
| Memoria de la escena completa | 30 MB |
| Carga inicial de la escena | 0,8 s |
| Tamaño de la partida | 0,52 MB |

## Criterios de aceptación

Todos se comprueban con las 54 pruebas automáticas, salvo que se indique otra cosa.

| Criterio | Resultado |
|---|---|
| El proyecto se ejecuta en Godot 4.8 stable | Cumplido |
| Terreno configurable por chunk | Cumplido |
| Malla visual desde los datos canónicos | Cumplido; el resultado del shader se comprobó en pantalla |
| Colisión desde los mismos datos | Cumplido: diferencia máxima de 1 mm |
| El vehículo detecta cambios de elevación | Cumplido |
| Surcos acumulativos | Cumplido |
| Extraer material, modificar el origen, llevarlo en inventario | Cumplido |
| Depositar consume inventario y cambia geometría y colisión | Cumplido |
| Compactar sin perder masa | Cumplido |
| El vehículo responde distinto al terreno reparado | Cumplido: el relleno compactado cede menos del 60 % de lo que cede el suelto |
| Guardar y cargar sin duplicar ni perder material | Cumplido, también en un proceso nuevo |
| Borde entre chunks | Cumplido |
| Medidas de rendimiento | Cumplido, en un solo equipo |
| Decisión documentada de representación y colisión | Cumplido |

## Cambios respecto a la especificación

- `MaterialService` es quien coordina extraer y depositar. En la especificación, esa responsabilidad aparecía también en `DeformationService`.
- Compresión y cizallamiento de la rueda se resuelven en una sola operación, `apply_wheel`.
- El barro es tierra con mucha humedad, no otro material.
- La opción B de colisión (`ConcavePolygonShape3D`) no se ha probado, porque la A cumple.

## Riesgos pendientes para el MVP

| Prioridad | Riesgo | Siguiente paso |
|---|---|---|
| Alta | Solo se ha medido en un PC potente | Repetir el informe en un equipo de gama media y en una versión exportada |
| Alta | Un mundo grande exige cargar y descargar chunks. Generar o cargar uno cuesta unos 50 ms en GDScript, un tirón visible | Hacerlo en segundo plano, o pasar esa parte a GDExtension |
| Alta | Cada vehículo adicional suma su propio coste de deformación | Limitar los vehículos activos o mover el cálculo a código nativo |
| Media | Guardar detiene el juego 30 ms y crece con el mundo | Guardar solo chunks modificados y en segundo plano |
| Media | Mezclar materiales (grava sobre barro) no está resuelto, y el GDD lo necesita | Diseñar capas por material antes de añadir grava |
| Media | Las paredes empinadas no se derrumban | Añadir desprendimiento de material suelto |
| Media | La humedad no cambia con el tiempo | Definir secado y lluvia en el diseño |
| Baja | El personaje y los objetos no deforman ni pesan sobre el terreno | Decidir si aporta algo |
| Baja | Las densidades y resistencias son provisionales | Ajustarlas jugando |

## Qué evaluar a mano

1. **Conducir** por la franja de barro varias veces por el mismo sitio. ¿Se nota el surco? ¿Es interesante o molesto?
2. **Acelerar a fondo** en el barro. ¿Patina y se hunde de forma creíble?
3. **Bajar, excavar fuera del barro, rellenar el surco y compactar.** ¿Cuánto cansa? ¿20 kg por palada es poco?
4. **Volver a pasar.** ¿Se nota la reparación?
5. **Cargar** el vehículo con tierra y comparar los surcos.
6. **Guardar** (F5), cerrar, abrir y **cargar** (F9).
