# BEYOND THE ROAD
## Technical Spike 01 — Godot: arquitectura y deformación de terreno

**Versión:** 0.1  
**Fecha:** 30-12-2026  
**Motor objetivo de prueba:** Godot 4.8 stable  
**Lenguaje inicial propuesto:** GDScript tipado  
**Objetivo:** Validar arquitectura, terreno deformable, colisión, conservación de material y persistencia antes de ampliar el desarrollo.  
**Relacionado con:** `Beyond-the-Road_GDD_v0.3.md`  
**Estado:** Especificación para implementación del prototipo  

---

# 1. Objetivo del spike

Construir una pequeña escena jugable que demuestre que Beyond the Road puede modificar físicamente una superficie de terreno, actualizar la colisión utilizada por el vehículo, extraer y depositar material sin crearlo ni destruirlo arbitrariamente y conservar el estado modificado al guardar y cargar la partida.

El spike no busca producir una demo comercial ni implementar el sistema completo de conducción. Busca reducir los mayores riesgos técnicos del MVP.

## 1.1 Pregunta principal

¿Puede Godot soportar un terreno basado en altura, dividido en chunks, cuya geometría y colisión se actualicen de forma controlada, con cambios persistentes y coste de ejecución aceptable para PC?

## 1.2 Resultado mínimo esperado

En una escena de prueba:

1. Un vehículo de pruebas atraviesa un parche de tierra/barro.
2. Las ruedas generan una depresión/surcos visibles y físicos.
3. Repetir el recorrido profundiza la deformación.
4. El jugador abandona el vehículo y camina hasta la zona.
5. Extrae material de un punto de origen.
6. La extracción produce una depresión en el origen y añade una cantidad al inventario.
7. Deposita material en los surcos.
8. La superficie se eleva y la colisión se actualiza.
9. El jugador compacta el relleno.
10. El vehículo atraviesa el tramo con un comportamiento coherente con la nueva superficie.
11. Se guarda la partida, se reinicia la escena y el terreno/materiales/inventario conservan el estado.

---

# 2. Alcance

## 2.1 Dentro del spike

- Proyecto Godot 4.8.
- Una escena de terreno de prueba.
- Un chunk de terreno y, si el coste es asumible, una prueba de borde entre dos chunks.
- Representación visual procedural del terreno.
- Colisión de terreno actualizable.
- Muestreo de contacto bajo cuatro ruedas de prueba.
- Modelo simplificado de vehículo para medir respuesta al terreno.
- Deformación por compresión y cizallamiento aproximados.
- Excavación y depósito de material.
- Compactación simplificada.
- Personaje a pie con pala y compactador básicos.
- Inventario cuantitativo de un material.
- Guardado/carga local del estado del chunk.
- Mediciones de rendimiento y memoria.
- Pruebas automatizadas o repetibles para conservación y persistencia.

## 2.2 Fuera del spike

- Física definitiva de vehículos.
- Suspensión final, transmisión completa, reductora y diferencial realistas.
- Múltiples vehículos y regiones.
- Clima dinámico completo.
- Simulación de partículas o granulado individual.
- Erosión hidráulica avanzada.
- Destrucción ambiental general.
- Múltiples materiales de terreno con mezclas complejas.
- Misiones, economía y progresión.
- Arte final, interfaz final y audio final.
- Multijugador.

---

# 3. Base tecnológica

## 3.1 Versión de motor

Usar **Godot 4.8 stable** como versión fijada para esta prueba. El archivo del proyecto y la documentación del repositorio deben registrar la versión exacta utilizada. No usar una build `dev`, `alpha` o `beta` para la línea base.

La política oficial de Godot recomienda la versión estable más reciente de Godot 4 para proyectos nuevos. El archivo oficial registra Godot 4.8 stable con fecha 10 de diciembre de 2026. Referencias: [política de versiones](https://docs.godotengine.org/en/stable/about/release_policy.html) y [archivo oficial de versiones](https://godotengine.org/download/archive/).

Si aparece una actualización de parche durante el spike, no actualizar automáticamente: registrar el cambio, revisar notas y repetir las pruebas de regresión.

## 3.2 Lenguaje

Usar GDScript tipado para el spike, salvo que el repositorio ya tenga una decisión distinta. El spike debe reducir variables, facilitar iteración y no introducir C# o GDExtension sin una necesidad medida.

## 3.3 Física

Utilizar el backend de física 3D disponible en la instalación fijada. Registrar explícitamente el backend usado. No cambiar de backend a mitad de las mediciones.

La documentación de `HeightMapShape3D` indica que representa una cuadrícula de alturas, no admite por sí misma voladizos/cuevas y tiene un coste de colisión mayor que formas primitivas, aunque menor que `ConcavePolygonShape3D`. También advierte de restricciones de escala en GodotPhysics3D y de que los cuerpos dinámicos no admiten escalado de la misma manera. Por tanto, las escalas y el backend deben validarse empíricamente antes de elegir resolución. Referencia: [HeightMapShape3D](https://docs.godotengine.org/en/stable/classes/class_heightmapshape3d.html).

---

# 4. Hipótesis técnicas que debe validar el spike

Estas hipótesis son propuestas, no decisiones irreversibles.

## HYP-001 — Terreno como heightfield por chunk

Representar las superficies deformables mediante un conjunto de muestras de altura en una cuadrícula regular. Cada chunk mantiene una copia canónica de sus datos de terreno.

**Ventajas esperadas:** estructura simple, fácil de guardar, edición localizada y correspondencia directa con surcos/excavaciones/rellenos.  
**Limitaciones esperadas:** no representa cuevas ni voladizos y requiere una estrategia especial para elementos u objetos que sobresalgan de la superficie.

## HYP-002 — Malla visual y colisión separadas, derivadas de la misma fuente

El estado canónico del terreno alimenta dos representaciones:

- Malla visual generada o actualizada desde los datos de altura.
- Forma de colisión generada o actualizada desde esos mismos datos.

La geometría no debe ser la única fuente de verdad.

## HYP-003 — HeightMapShape3D como primer candidato de colisión

Probar `HeightMapShape3D` por chunk. La API documenta `map_data`, `map_width` y `map_depth`. La cuadrícula está centrada en el origen del `CollisionShape3D`, y sus muestras tienen separación de una unidad antes de aplicar la escala. Para separación submétrica, probar la escala uniforme del nodo y registrar el efecto en el backend seleccionado. No asumir que una escala no uniforme es compatible.

Si la actualización dinámica de la forma no es estable o resulta demasiado costosa, probar como alternativa `ConcavePolygonShape3D` sobre un `StaticBody3D`, regenerada únicamente en la zona modificada. La documentación advierte que las formas cóncavas son más lentas y deben reservarse para geometría estática de nivel.

Referencias:
- [HeightMapShape3D](https://docs.godotengine.org/en/stable/classes/class_heightmapshape3d.html)
- [ConcavePolygonShape3D](https://docs.godotengine.org/en/stable/classes/class_concavepolygonshape3d.html)

## HYP-004 — ArrayMesh para la malla visual

Usar `ArrayMesh` para construir la superficie a partir de arrays de vértices, normales, UVs e índices. La documentación también expone actualizaciones de regiones de vértices, pero el spike puede comenzar reconstruyendo la superficie del chunk completo y medir después una actualización localizada.

Referencia: [ArrayMesh](https://docs.godotengine.org/en/stable/classes/class_arraymesh.html).

## HYP-005 — Material como cantidad física agregada

No simular cada grano. Representar la cantidad de material mediante masa/volumen agregado asociado a celdas, regiones o lotes. La geometría visible se calcula a partir de ese estado y de la compactación/densidad.

La conservación de material debe ser comprobable por código.

## HYP-006 — Chunks con bordes compartidos

Cada chunk tendrá una región interior y muestras de borde compartidas o duplicadas con una regla explícita de propiedad. Una modificación cercana al borde debe actualizar los chunks afectados sin crear grietas visuales ni saltos de colisión.

---

# 5. Escena de prueba y configuración espacial

## 5.1 Escena

Crear una escena `TerrainSpike.tscn` que contenga:

- Terreno de prueba plano con una ligera pendiente opcional.
- Una zona deformable de tierra/barro.
- Un área de extracción.
- Un vehículo simplificado de cuatro ruedas.
- Un personaje en tercera persona.
- Cámara de observación y marcadores de medición.
- UI mínima de debug.

## 5.2 Tamaño inicial

Usar como punto de partida una zona de aproximadamente 32 m × 32 m. Probar una resolución de 0,25 m o 0,5 m por muestra; registrar ventajas y costes de ambas.

No fijar la resolución definitiva a priori. Si `HeightMapShape3D` requiere una configuración de escala concreta, validar la equivalencia entre separación de muestras, alturas y coordenadas del mundo. El objetivo es que un surco del ancho aproximado de un neumático se represente con suficiente detalle sin disparar el coste de actualización.

## 5.3 Chunks

Primera iteración: un chunk aislado para validar el flujo completo.  
Segunda iteración: dos chunks adyacentes para probar continuidad y actualización de bordes.

Tamaño de chunk, resolución y política de solape deben mantenerse configurables.

---

# 6. Modelo de datos

## 6.1 TerrainChunkData

Recurso o clase de datos independiente de los nodos de representación.

Campos conceptuales:

| Campo | Tipo conceptual | Uso |
|---|---|---|
| chunk_id | String/Vector2i | Identificador estable. |
| resolution | int | Muestras por eje. |
| sample_spacing | float | Separación entre muestras en unidades del mundo. |
| heights | PackedFloat32Array | Alturas canónicas. |
| material_ids | PackedInt32Array o capas equivalentes | Tipo superficial por celda/muestra. |
| moisture | PackedFloat32Array | Humedad simplificada. |
| compaction | PackedFloat32Array | Compactación local. |
| loose_material_mass | PackedFloat32Array | Material suelto disponible en superficie. |
| base_version | int/String | Identificador de la versión base del chunk. |
| revision | int | Revisión de modificaciones. |

La estructura exacta debe respetar el modelo de propiedad de datos de Godot y evitar copias innecesarias de grandes arrays.

## 6.2 MaterialDefinition

Definición configurable de material:

- `material_id`
- `display_name`
- `bulk_density`
- `deformability`
- `cohesion`
- `compaction_rate`
- `moisture_sensitivity`
- `traction_parameters`
- `color_or_surface_profile`

Los rangos y unidades deben documentarse. No utilizar valores arbitrarios sin unidad.

## 6.3 MaterialInventory

- `material_id`
- `mass_kg` o unidad interna documentada
- `source_id`
- `container_id`
- `moisture_state` cuando aplique

Para el spike basta con un material (tierra) y dos ubicaciones: terreno e inventario. La arquitectura debe permitir añadir más tipos.

## 6.4 TerrainMutation

Toda modificación debe expresarse como una operación explícita:

- `mutation_id`
- `chunk_id`
- `operation_type`
- `affected_region`
- `material_id`
- `mass_delta`
- `height_delta` o parámetros de operación
- `source_id`
- `target_id`
- `timestamp_or_sequence`

La mutación debe validarse antes de aplicarse y producir un resultado reproducible. No se permitirá que herramientas escriban directamente los arrays internos.

---

# 7. Arquitectura propuesta

## 7.1 Capas

```text
Gameplay Layer
  PlayerController
  VehicleController
  ToolController
  Inventory / Cargo
       |
       v
Simulation Layer
  TerrainService
  DeformationService
  MaterialService
  SurfaceQueryService
       |
       v
World State Layer
  TerrainChunkData
  MaterialInventory
  EnvironmentalObjectState
       |
       v
Persistence Layer
  SaveGameService
  ChunkSerializer
  SaveVersionMigrator
```

## 7.2 Componentes

### TerrainWorld

Coordina chunks cargados, coordenadas mundo-locales, consultas de superficie y distribución de modificaciones al chunk correcto.

### TerrainChunk

Contiene o referencia datos canónicos y componentes de representación:

- `MeshInstance3D` para la malla visual.
- `StaticBody3D` con `CollisionShape3D` para la superficie.
- Componente de debug opcional.

### TerrainMeshBuilder

Convierte los datos canónicos en arrays de geometría, normales y UVs. No decide reglas de conservación de material.

### TerrainCollisionBuilder

Convierte la altura canónica en la forma de colisión elegida. Debe encapsular la implementación para permitir sustituir HeightMapShape3D por otra solución sin cambiar el resto de los sistemas.

### DeformationService

Calcula y valida operaciones de compresión, cizallamiento, excavación, depósito, nivelación y compactación. No debe manejar directamente el inventario UI ni guardar archivos.

### MaterialService

Valida origen, cantidad, masa y destino de materiales. Coordina la transferencia terreno-inventario y la transferencia inventario-terreno.

### SurfaceQueryService

Ofrece consultas estables de altura, normal aproximada, material, humedad, compactación y propiedades de adherencia en una coordenada del mundo.

### SaveGameService

Guarda snapshots y deltas/versiones de los chunks y el inventario. No contiene reglas físicas.

---

# 8. Contratos de módulos

Los nombres son propuestas de interfaz. Los agentes pueden adaptar la sintaxis GDScript, pero no alterar responsabilidades sin registrar un cambio de arquitectura.

## 8.1 TerrainService

Responsabilidades:

- Resolver coordenadas a chunk y muestra.
- Obtener y modificar estado canónico mediante comandos validados.
- Consultar superficie.
- Marcar chunks como dirty.
- Notificar a render y colisión de las regiones afectadas.

Operaciones conceptuales:

```gdscript
get_surface_sample(world_position: Vector3) -> SurfaceSample
get_chunk_data(chunk_id: Vector2i) -> TerrainChunkData
apply_mutation(mutation: TerrainMutation) -> MutationResult
get_dirty_chunks() -> Array[Vector2i]
```

`SurfaceSample` debe contener altura, normal aproximada, material, humedad, compactación y parámetros de superficie usados por el vehículo.

## 8.2 DeformationService

Operaciones conceptuales:

```gdscript
apply_wheel_compression(input: WheelDeformationInput) -> MutationResult
apply_wheel_shear(input: WheelDeformationInput) -> MutationResult
excavate(input: ExcavationRequest) -> MaterialTransferResult
deposit(input: DepositRequest) -> MutationResult
level(input: LevelingRequest) -> MutationResult
compact(input: CompactionRequest) -> MutationResult
```

Cada operación debe validar límites, material disponible y cantidad antes de cambiar el estado.

## 8.3 MaterialService

Operaciones conceptuales:

```gdscript
extract_from_terrain(request: ExtractionRequest) -> MaterialTransferResult
transfer_to_inventory(transfer: MaterialTransfer) -> bool
deposit_from_inventory(request: DepositRequest) -> MutationResult
get_available_mass(location_id: String, material_id: String) -> float
```

El flujo de extracción y depósito debe ser transaccional desde el punto de vista de gameplay: no debe descontar de un origen y fallar después sin compensar o revertir la operación.

## 8.4 Persistence

Operaciones conceptuales:

```gdscript
save_world(save_slot: String) -> SaveResult
load_world(save_slot: String) -> LoadResult
save_chunk(chunk_id: Vector2i) -> SaveResult
restore_chunk(chunk_id: Vector2i) -> LoadResult
```

El sistema registra versión del esquema, versión del mundo base y checksum/hash cuando sea viable.

---

# 9. Flujo de deformación por rueda

## 9.1 Entrada

Cada rueda de prueba aporta:

- Posición de contacto en mundo.
- Carga normal aproximada.
- Fuerza longitudinal/lateral o indicador de slip.
- Velocidad angular y velocidad del vehículo.
- Huella aproximada del neumático.
- Material y estado del terreno consultados.

## 9.2 Cálculo

Para el spike no se exige un modelo de suelo de alta fidelidad. Se implementa una aproximación determinista y configurable:

1. Consultar material y estado bajo la huella.
2. Calcular deformación por carga y deformabilidad.
3. Calcular desplazamiento adicional por slip/cizallamiento.
4. Aplicar un límite de deformación por tick/operación.
5. Distribuir el material desplazado dentro de la zona local o incrementar el material suelto lateral.
6. Actualizar elevación/propiedades canónicas.
7. Marcar la región como dirty.
8. Actualizar malla y colisión de forma controlada.

## 9.3 Frecuencia

No reconstruir malla y colisión en cada subpaso de física sin medirlo. Acumular contribuciones por rueda y agrupar actualizaciones a una frecuencia configurable. El vehículo debe seguir teniendo una respuesta estable mientras se agrupan modificaciones.

El spike debe comparar al menos:

- Actualización inmediata por operación.
- Acumulación durante un intervalo corto y actualización agrupada.

## 9.4 Resultado reproducible

Con la misma secuencia de entradas y estado inicial, el resultado debe ser suficientemente determinista para las pruebas automatizadas. Si se introduce aleatoriedad visual, no debe cambiar la cantidad física de material.

---

# 10. Extracción, depósito y conservación de material

## 10.1 Unidad

Usar masa como cantidad canónica (por ejemplo, kg) o definir una unidad interna equivalente con conversión explícita. Evitar que el volumen visual sea la única medida de inventario.

## 10.2 Extracción

- Validar que el material existe en la zona seleccionada.
- Determinar la cantidad máxima extraíble.
- Restar material del origen.
- Crear un transfer/stack de inventario con la misma masa.
- Modificar elevación del origen en función de densidad/compactación.
- Actualizar visualización y colisión.

## 10.3 Depósito

- Validar material y masa disponible.
- Validar que la superficie acepta el depósito.
- Restar inventario.
- Añadir masa a la zona destino.
- Calcular el volumen a partir de densidad/compactación.
- Modificar elevación.
- Actualizar visualización y colisión.

## 10.4 Compactación

La compactación altera densidad aparente/volumen y parámetros de resistencia, pero conserva masa:

`mass_before == mass_after` (dentro de la tolerancia numérica acordada).

## 10.5 Invariantes

- La masa total del sistema no cambia por sí sola.
- Extracción: masa en terreno disminuye exactamente lo que aumenta en inventario.
- Depósito: masa en inventario disminuye exactamente lo que aumenta en terreno.
- Una operación inválida no modifica ninguno de los dos lados.
- Guardar/cargar no duplica ni elimina material.

---

# 11. Actualización de malla y colisión

## 11.1 Orden de actualización

1. Validar la mutación.
2. Aplicar al estado canónico.
3. Actualizar la malla visual.
4. Actualizar la forma de colisión.
5. Confirmar nueva revisión del chunk.
6. Emitir evento de actualización completada.

La política de actualización deberá evitar que el vehículo consulte una geometría nueva mientras la colisión todavía refleja la geometría antigua. Si no puede realizarse de forma atómica, se debe bloquear o aplazar la mutación hasta un punto seguro y medir la discontinuidad.

## 11.2 Malla visual

Comenzar reconstruyendo la malla del chunk completo. Después medir si conviene regenerar solo un rectángulo de vértices o emplear `ArrayMesh.surface_update_vertex_region`.

Calcular normales coherentes después de modificar altura. Mantener UVs y material superficial de forma estable.

## 11.3 Colisión — candidato A

`HeightMapShape3D` por chunk:

- Construir `map_data` a partir de las alturas canónicas.
- Definir `map_width` y `map_depth`.
- Comprobar centrado del mapa y transformaciones.
- Asegurar que la separación entre muestras en mundo coincide con la malla.
- Probar la sustitución/actualización de la forma en un punto seguro del ciclo físico.
- Validar que las ruedas detectan la nueva geometría.

La API documenta los datos de mapa como un array de altura con tamaño `map_width * map_depth`. La documentación también avisa sobre el espaciado, escala y limitaciones de geometría. No asumir que la configuración funcionará a cualquier resolución sin pruebas.

## 11.4 Colisión — candidato B

`ConcavePolygonShape3D` regenerada desde la malla del chunk y asignada a un cuerpo estático. Usarla como alternativa si HeightMapShape3D no satisface la prueba de actualización o precisión.

No utilizar una forma cóncava como colisión dinámica de rueda o vehículo. La documentación de Godot recomienda su uso para geometría estática de nivel y advierte que es la opción más lenta frente a heightmap.

## 11.5 Bordes de chunk

Si dos chunks comparten borde:

- Las muestras de borde deben producir la misma altura.
- Una mutación cercana al límite debe actualizar ambos lados.
- La colisión debe coincidir entre chunks.
- No debe existir grieta visible ni escalón físico.

---

# 12. Vehículo simplificado de prueba

El objetivo no es construir todavía el vehículo final. El vehículo es un instrumento de validación.

Requisitos mínimos:

- Chasis con masa configurable.
- Cuatro puntos de contacto/raycast de rueda.
- Aceleración y frenada simples.
- Dirección básica.
- Visualización de ruedas.
- Indicador de carga total.
- Instrumentación de posición, velocidad, contacto y altura de la superficie.

Se puede usar un cuerpo rígido con suspensión simplificada o un modelo de prueba que aplique fuerzas en cuatro puntos. El agente debe documentar la elección y justificarla. No debe ocultar la deformación tras una solución arcade que no transfiera cargas al terreno.

El spike debe probar, al menos, dos masas de vehículo y dos estados de carga para verificar que la deformación responde de forma diferente.

---

# 13. Personaje y herramientas de prueba

## 13.1 Personaje

Controlador de tercera persona sencillo con caminar, correr, cámara, interacción y entrada/salida del vehículo. No se requiere animación final.

## 13.2 Pala

- Raycast o selección de zona válida.
- Previsualización de la región afectada.
- Acción de extracción con duración/cantidad limitada.
- Transferencia de material al inventario.
- Actualización de terreno y colisión.

## 13.3 Depósito

- Selección de superficie destino.
- Cantidad depositada configurable.
- Validación de inventario.
- Actualización de altura, material y colisión.

## 13.4 Compactador

- Selección de región.
- Cambio del parámetro de compactación.
- Masa conservada.
- Cambio medible en resistencia/deformación posterior.

Las animaciones se pueden sustituir por placeholders. La operación lógica no.

---

# 14. Persistencia del spike

## 14.1 Contenido

Guardar como mínimo:

- Identificador del mundo/prototipo.
- Versión del esquema.
- Identificador del chunk.
- Dimensiones y resolución.
- Alturas.
- Materiales/capas relevantes.
- Humedad y compactación.
- Material suelto disponible.
- Inventario y cantidades.
- Posición del personaje y vehículo.
- Configuración y masa/carga del vehículo.

## 14.2 Estrategia inicial

Para el spike, es aceptable guardar un snapshot completo del pequeño chunk en un archivo local. La arquitectura debe permitir sustituirlo por snapshots más deltas en el juego completo.

No añadir una base de datos compleja, servicio remoto ni backend al spike.

## 14.3 Seguridad del guardado

- Escribir primero en un archivo temporal.
- Validar que la escritura terminó correctamente.
- Sustituir el archivo anterior mediante una operación segura soportada por la plataforma.
- Mantener versión de esquema.
- Rechazar o migrar versiones incompatibles de forma explícita.
- No guardar una operación a medias: material, inventario y terreno deben ser coherentes.

## 14.4 Prueba de persistencia

1. Crear surcos.
2. Extraer material.
3. Depositar y compactar material.
4. Guardar.
5. Cerrar y reiniciar el juego.
6. Cargar.
7. Comparar hashes o valores de alturas, cantidades e inventario.
8. Verificar conducción sobre la geometría reconstruida.

---

# 15. Estructura inicial del repositorio

Propuesta para mantener límites claros entre módulos:

```text
beyond-the-road/
├── project.godot
├── README.md
├── docs/
│   ├── GDD.md
│   ├── technical-spike-01.md
│   └── decisions/
│       └── ADR-0001-terrain-representation.md
├── scenes/
│   ├── spike/
│   │   └── terrain_spike.tscn
│   ├── terrain/
│   │   └── terrain_chunk.tscn
│   ├── vehicle/
│   │   └── test_vehicle.tscn
│   └── player/
│       └── test_player.tscn
├── scripts/
│   ├── core/
│   │   ├── services/
│   │   └── events/
│   ├── terrain/
│   │   ├── terrain_world.gd
│   │   ├── terrain_chunk.gd
│   │   ├── terrain_chunk_data.gd
│   │   ├── terrain_service.gd
│   │   ├── terrain_mesh_builder.gd
│   │   ├── terrain_collision_builder.gd
│   │   └── surface_query_service.gd
│   ├── deformation/
│   │   ├── deformation_service.gd
│   │   └── terrain_mutation.gd
│   ├── materials/
│   │   ├── material_definition.gd
│   │   ├── material_service.gd
│   │   └── material_inventory.gd
│   ├── player/
│   │   ├── player_controller.gd
│   │   └── tool_controller.gd
│   ├── vehicle/
│   │   └── test_vehicle_controller.gd
│   └── persistence/
│       ├── save_game_service.gd
│       └── terrain_chunk_serializer.gd
├── resources/
│   └── materials/
├── tests/
│   ├── unit/
│   ├── integration/
│   └── fixtures/
└── tools/
    └── debug/
```

La estructura es una propuesta inicial, no una obligación de replicar cada archivo si el spike demuestra que una separación diferente es mejor. Evitar scripts monolíticos y dependencias cíclicas.

---

# 16. Fases de implementación

## Fase 0 — Bootstrap y documentación

**Entregables:**
- Proyecto Godot 4.8 que abre y ejecuta.
- Versión exacta registrada.
- Escena de prueba vacía.
- Estructura inicial de carpetas.
- README con instrucciones de ejecución.
- ADR inicial para registrar la representación de terreno a evaluar.

**Criterio de salida:** proyecto importable y ejecutable en una máquina limpia con la versión fijada.

## Fase 1 — Terreno estático

**Entregables:**
- Datos canónicos de altura.
- Generador de malla.
- Colisión estática.
- Consulta de altura/material.
- Prueba de un chunk.

**Criterio de salida:** malla, consulta y colisión comparten coordenadas y elevación sin diferencias visibles o físicas.

## Fase 2 — Mutación de terreno

**Entregables:**
- API de mutación.
- Excavación y depósito geométricos.
- Regeneración visual.
- Regeneración de colisión.
- Prueba con vehículo simplificado.

**Criterio de salida:** una mutación modifica la geometría y el vehículo responde a la nueva colisión.

## Fase 3 — Material y conservación

**Entregables:**
- Definiciones de material.
- Extracción desde el terreno.
- Inventario de material.
- Depósito desde inventario.
- Compactación.
- Pruebas de conservación.

**Criterio de salida:** ninguna operación crea o destruye masa sin una regla explícita; fallos no dejan estado parcial.

## Fase 4 — Deformación por rueda

**Entregables:**
- Cuatro puntos de contacto.
- Compresión aproximada.
- Cizallamiento por slip.
- Acumulación y actualización agrupada.
- Prueba de pasadas repetidas.

**Criterio de salida:** repetir el recorrido produce surcos acumulativos y altera el comportamiento del vehículo.

## Fase 5 — Personaje y herramientas

**Entregables:**
- Movimiento a pie.
- Entrar/salir del vehículo.
- Pala.
- Depósito.
- Compactador.
- Feedback mínimo.

**Criterio de salida:** el flujo extracción → inventario → depósito → compactación puede ejecutarse desde el personaje.

## Fase 6 — Guardado y carga

**Entregables:**
- Serializador del chunk.
- Guardado de inventario.
- Guardado de posición de jugador y vehículo.
- Versión de esquema.
- Restauración de geometría y colisión.

**Criterio de salida:** el escenario vuelve al mismo estado lógico y físico tras cerrar y reabrir el juego.

## Fase 7 — Chunks y medición

**Entregables:**
- Dos chunks adyacentes.
- Modificación próxima al borde.
- Revisión de costuras.
- Mediciones de tiempo, memoria y frecuencia de actualización.

**Criterio de salida:** modificación en borde sin grieta visual ni discontinuidad física; resultados de benchmark documentados.

---

# 17. Plan de pruebas

## 17.1 Pruebas unitarias

| ID | Prueba | Resultado esperado |
|---|---|---|
| UT-001 | Índice de muestra desde coordenada local. | Índice estable y dentro de límites. |
| UT-002 | Conversión mundo/chunk. | Misma muestra antes y después de ida/vuelta. |
| UT-003 | Extracción parcial. | Origen disminuye e inventario aumenta la misma masa. |
| UT-004 | Extracción superior a disponibilidad. | Operación rechazada sin cambios. |
| UT-005 | Depósito parcial. | Inventario disminuye y terreno recibe la misma masa. |
| UT-006 | Depósito sin material suficiente. | Operación rechazada sin cambios. |
| UT-007 | Compactación. | Masa constante; densidad/volumen cambia según regla. |
| UT-008 | Serialización/deserialización. | Datos equivalentes tras round trip. |

## 17.2 Pruebas de integración

| ID | Prueba | Resultado esperado |
|---|---|---|
| IT-001 | Vehículo sobre terreno plano. | Movimiento y contactos estables. |
| IT-002 | Vehículo sobre surco. | La colisión refleja el surco. |
| IT-003 | Dos pasadas por la misma trayectoria. | La deformación aumenta de forma acumulativa. |
| IT-004 | Excavación. | Se ve y se colisiona con el hueco. |
| IT-005 | Relleno. | Se ve y se colisiona con la nueva superficie. |
| IT-006 | Compactación y nueva pasada. | Respuesta del terreno distinta de forma medible. |
| IT-007 | Guardar/cargar. | Estado de terreno e inventario conservado. |
| IT-008 | Dos chunks. | Sin discontinuidad en el límite. |

## 17.3 Prueba de regresión de conservación

Definir una masa total de referencia:

`total_mass = terrain_mass + loose_material_mass + inventory_mass + cargo_mass`

Comprobar que la masa total se conserva antes y después de una secuencia de extracción, depósito, compactación, guardado y carga, dentro de una tolerancia numérica definida y documentada.

---

# 18. Instrumentación y objetivos de rendimiento

No fijar un objetivo de FPS definitivo sin conocer el hardware mínimo. El spike debe medir y registrar, como mínimo:

- Tiempo de cálculo de deformación.
- Tiempo de reconstrucción de malla.
- Tiempo de actualización de colisión.
- Tiempo total desde mutación hasta colisión efectiva.
- Tiempo de guardado/carga de un chunk.
- Memoria usada por datos del terreno.
- Número de vértices/triángulos del chunk.
- Número de actualizaciones por segundo.
- Variación de frame time durante la deformación.

**Presupuesto provisional de prueba:** intentar que una actualización localizada no produzca un bloqueo perceptible y medir si el flujo completo puede mantenerse dentro de un presupuesto aproximado de 5 ms por actualización en el PC de referencia. Este valor es un objetivo de investigación, no un requisito definitivo del juego.

Registrar equipo, sistema operativo, resolución, renderer, backend físico, versión de motor y configuración del proyecto para que los resultados sean reproducibles.

---

# 19. Criterios de aceptación del spike

El spike se considera satisfactorio cuando:

- [ ] El proyecto se ejecuta en Godot 4.8 stable.
- [ ] Existe una representación de terreno configurable por chunk.
- [ ] La malla visual se genera desde los datos canónicos.
- [ ] La colisión se genera desde los mismos datos canónicos.
- [ ] El vehículo detecta cambios reales de elevación.
- [ ] Las ruedas generan surcos de forma acumulativa.
- [ ] Se puede extraer material del terreno.
- [ ] La extracción modifica el origen.
- [ ] El material extraído aparece en inventario.
- [ ] Se puede depositar material en otra zona.
- [ ] El depósito consume inventario y modifica geometría/colisión.
- [ ] Se puede compactar el relleno sin perder masa.
- [ ] El vehículo responde de forma distinta al terreno reparado.
- [ ] Se puede guardar y cargar el estado modificado.
- [ ] No se duplica ni pierde material tras guardar/cargar.
- [ ] Se ha probado un borde entre dos chunks o se ha documentado por qué se aplaza.
- [ ] Se han registrado medidas de rendimiento.
- [ ] Se ha documentado la decisión recomendada de representación y colisión.

Si falla la actualización de colisión o el coste de regeneración es inaceptable, no se debe seguir construyendo gameplay sobre esa solución. Se debe evaluar la alternativa antes de continuar.

---

# 20. Organización de AI Agents

Los agentes deben trabajar por contratos y entregables. Un agente no debe modificar arbitrariamente módulos asignados a otro.

| Agente | Responsabilidad | Dependencias |
|---|---|---|
| A0 — Technical Lead | Proyecto, decisiones, integración y ADR. | Ninguna |
| A1 — Terrain Data | Datos canónicos, coordenadas, chunks y consulta. | A0 |
| A2 — Terrain Rendering/Collision | Malla y colisión a partir de datos. | Contrato de A1 |
| A3 — Deformation/Materials | Mutaciones, extracción, depósito y masa. | A1 y contrato de A2 |
| A4 — Vehicle Test | Vehículo de prueba y contacto con el suelo. | A1/A2 |
| A5 — Player/Tools | Personaje, pala, inventario y compactador. | A3 y contrato de A1 |
| A6 — Persistence | Serialización, snapshots y restauración. | Esquemas de A1/A3 |
| A7 — QA/Performance | Tests, regresión y benchmarks. | Todos los contratos |

## 20.1 Reglas de trabajo

- A0 mantiene la rama principal y aprueba cambios de contrato.
- Los agentes crean cambios aislados y describen archivos modificados.
- Ningún agente cambia una interfaz pública sin actualizar el documento y notificar dependencias.
- Los agentes ejecutan las pruebas del módulo antes de solicitar integración.
- A7 valida invariantes de masa y persistencia en cada cambio relacionado.
- No se permite añadir dependencias externas sin aprobación y justificación.
- Las decisiones técnicas relevantes se registran como ADR.

## 20.2 Definición de terminado

Una tarea está terminada únicamente cuando:

1. La implementación coincide con el contrato.
2. Incluye pruebas apropiadas.
3. Las pruebas existentes siguen pasando.
4. No deja errores relevantes en consola.
5. Documenta decisiones o limitaciones.
6. Se integra sin acoplar módulos de forma no aprobada.

---

# 21. ADR iniciales a crear

## ADR-0001 — Representación del terreno

Comparar HeightMapShape3D, malla visual procedural y alternativa ConcavePolygonShape3D. Registrar limitaciones, resolución, backend y resultado de pruebas.

## ADR-0002 — Unidad de material

Definir unidad canónica, densidades de referencia, conversión masa-volumen y tolerancia de conservación.

## ADR-0003 — Estrategia de chunking

Definir tamaño, resolución, muestras de borde, propiedad de límites y política de actualización de vecinos.

## ADR-0004 — Persistencia

Definir snapshot/delta, formato, versionado, integridad y operaciones atómicas.

---

# 22. Entregables del spike

1. Proyecto Godot ejecutable.
2. Escena interactiva de deformación.
3. Vehículo de prueba.
4. Personaje y herramientas mínimas.
5. Extracción, inventario, depósito y compactación.
6. Guardado y carga del terreno modificado.
7. Suite de pruebas de conservación y persistencia.
8. Informe de rendimiento.
9. ADR-0001 con decisión recomendada de geometría y colisión.
10. Lista de riesgos pendientes para pasar al MVP.

---

# 23. Referencias oficiales de Godot

- [Política de versiones de Godot](https://docs.godotengine.org/en/stable/about/release_policy.html) — recomendación de utilizar la versión estable más reciente de Godot 4 y política de compatibilidad.
- [Archivo oficial de versiones](https://godotengine.org/download/archive/) — Godot 4.8 stable publicado el 10 de diciembre de 2026.
- [HeightMapShape3D](https://docs.godotengine.org/en/stable/classes/class_heightmapshape3d.html) — formato de altura, cuadrícula, escala, limitaciones y colisión.
- [ArrayMesh](https://docs.godotengine.org/en/stable/classes/class_arraymesh.html) — generación de superficies desde arrays y actualización de regiones de vértices.
- [ConcavePolygonShape3D](https://docs.godotengine.org/en/stable/classes/class_concavepolygonshape3d.html) — alternativa de colisión trimesh y consideraciones de rendimiento/uso estático.
- [MultiMeshInstance3D](https://docs.godotengine.org/en/stable/classes/class_multimeshinstance3d.html) — posible optimización futura para múltiples instancias de vegetación y objetos repetidos; no es necesario para este spike.

---

# 24. Decisión de salida

Al terminar el spike, el Technical Lead debe emitir una recomendación explícita:

- **GO:** Godot y la estrategia de terreno son viables para continuar al MVP.
- **GO WITH CHANGES:** el enfoque funciona tras modificar resolución, chunking, colisión o frecuencia de actualización.
- **NO-GO:** la solución no cumple los criterios críticos; debe probarse una arquitectura alternativa antes de continuar.

La decisión debe acompañarse de métricas, capturas, resultados de pruebas y limitaciones. No se considerará suficiente una demo visual sin colisión real, conservación de material y persistencia comprobada.
