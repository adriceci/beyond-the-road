# BEYOND THE ROAD
## Game Design Document (GDD)

**Versión:** 0.3  
**Fecha:** 30-12-2026  
**Estado:** Diseño base consolidado para prototipo técnico  
**Plataforma objetivo:** PC  
**Motor a evaluar:** Godot 4.8 stable (decisión para la versión de prueba; la adopción definitiva queda condicionada al resultado del technical spike)  
**Género:** Exploración todoterreno, conducción, simulación ambiental y sandbox de expedición  
**Modo previsto:** Un jugador (propuesta base pendiente de ratificación explícita)  
**Perspectiva:** Tercera persona; cámara de conducción detrás del vehículo y cámara de personaje a pie  

> **Principio central:** el terreno no es un escenario estático. Es un sistema dinámico que cambia por las acciones del jugador y al que el jugador debe adaptarse.

---

## 0. Estado de las decisiones

Este documento distingue entre decisiones expresamente confirmadas, propuestas de diseño y cuestiones aún abiertas. Los agentes de desarrollo no deben convertir una propuesta en un requisito confirmado sin actualizar este apartado.

### 0.1 Decisiones confirmadas

| ID | Decisión | Estado |
|---|---|---|
| DEC-001 | El juego se desarrolla para PC. | Confirmada |
| DEC-002 | El jugador podrá salir del vehículo y controlar un personaje en tercera persona. | Confirmada |
| DEC-003 | El personaje podrá utilizar herramientas e interactuar directamente con vehículos y entorno. | Confirmada |
| DEC-004 | Las modificaciones ambientales deberán persistir entre sesiones. | Confirmada |
| DEC-005 | La deformación del terreno y la destrucción del entorno forman parte del MVP. | Confirmada |
| DEC-006 | El jugador podrá reparar y acondicionar carreteras. | Confirmada |
| DEC-007 | El jugador podrá obtener materiales del entorno y utilizar materiales transportados como carga para reparar rutas. | Confirmada |
| DEC-008 | Godot será el motor utilizado para probar la arquitectura y la deformación del terreno. | Confirmada para el prototipo, no para la producción completa |

### 0.2 Propuestas de diseño que sirven como línea base

- La experiencia se centra en expediciones todoterreno, exploración y resolución de obstáculos.
- El jugador comienza con un vehículo compacto 4x4 básico.
- El mundo se organiza en regiones naturales conectadas o desbloqueables.
- El progreso combina exploración libre con contratos y objetivos.
- Se plantea utilizar fabricantes y modelos ficticios inspirados en vehículos reales para evitar depender de licencias.
- La conducción busca credibilidad física sin exigir una simulación inaccesible.

Estas propuestas deberán ratificarse durante la evolución del GDD.

### 0.3 Cuestiones pendientes

La rama `nightwork` ya trabaja con una respuesta provisional para cada una, sin confirmar: véanse las preguntas 23 a 28 de [decisiones pendientes](decisiones-pendientes.md).

- Modelo definitivo de conducción: arcade, simulación accesible, simulación exigente o híbrido.
- Mundo continuo, regiones abiertas, mapas independientes o expediciones instanciadas.
- Modelos ficticios frente a licencias de vehículos reales.
- Alcance final de las actividades a pie.
- Renderer, backend físico y configuración final del proyecto Godot.
- Objetivo de rendimiento y hardware mínimo de PC.
- Estructura definitiva de economía, campaña y progresión.

---

# 1. High Concept

**Beyond the Road** es un videojuego de exploración y conducción todoterreno en el que el jugador recorre territorios naturales aislados, prepara su vehículo, supera obstáculos y modifica el entorno para conseguir llegar a destinos remotos.

El vehículo es la principal herramienta de expedición, pero no la única. Cuando la conducción deja de ser suficiente, el jugador puede bajar, inspeccionar la situación, utilizar herramientas, recuperar materiales, reparar el vehículo y acondicionar físicamente el camino.

Las rutas no son estáticas. El paso repetido de vehículos puede compactar, desplazar o hundir materiales y crear surcos. La lluvia y la humedad pueden empeorar determinadas superficies. El jugador puede excavar material en los alrededores, transportarlo o consumir parte de su cargamento para rellenar una zona, nivelarla y compactarla.

La satisfacción principal debe proceder de preparar una expedición, resolver un problema físico y comprobar que las decisiones tomadas dejan una huella duradera en el mundo.

**Tagline provisional:** *The road ends. Your journey doesn't.*

## 1.1 Fantasía del jugador

El jugador debe sentirse como un conductor y técnico de expediciones independiente que conoce su vehículo, interpreta el terreno, toma decisiones logísticas y encuentra soluciones prácticas cuando una ruta se vuelve difícil o queda inutilizada.

## 1.2 Diferenciación

Beyond the Road no debe ser únicamente un juego de conducción ni una competición de velocidad. Su identidad se apoya en la combinación de:

1. Conducción todoterreno con consecuencias físicas visibles.
2. Terreno modificable y persistente.
3. Herramientas para reparar, recuperar y acondicionar el entorno.
4. Logística de materiales y cargamento con decisiones significativas.
5. Exploración de territorios naturales y rutas alternativas.

---

# 2. Pilares de diseño

| Pilar | Principio | Consecuencia jugable |
|---|---|---|
| Exploración | Descubrir territorios y rutas. | Encontrar caminos, refugios, accesos y alternativas. |
| Conducción todoterreno | El vehículo responde al terreno y a su configuración. | Elegir velocidad, tracción, neumáticos y trayectoria. |
| Deformación ambiental | El paso del vehículo modifica la superficie. | Una ruta puede empeorar con el uso y exigir intervención. |
| Destrucción e interacción | Los elementos seleccionados del entorno pueden dañarse o desplazarse. | Despejar obstáculos y generar nuevas situaciones. |
| Ingeniería de campo | El jugador puede modificar el vehículo y el camino. | Reparar, excavar, rellenar, nivelar y compactar. |
| Preparación y logística | El equipamiento y los materiales son limitados. | Decidir qué transportar y qué consumir durante una expedición. |
| Progresión | Las expediciones amplían las capacidades del jugador. | Desbloquear mejoras, contratos y regiones. |

**Regla de diseño:** el realismo físico debe generar decisiones legibles y divertidas. No se introducirán sistemas de simulación que no produzcan consecuencias jugables reconocibles.

---

# 3. Mundo y ambientación

## 3.1 Contexto narrativo provisional

El juego transcurre en una región montañosa ficticia parcialmente aislada por fenómenos meteorológicos, desprendimientos y deterioro de infraestructuras. Una pequeña organización contrata al jugador para recuperar conexiones entre asentamientos, refugios e instalaciones remotas.

La narrativa es ambiental y funcional. Las misiones explican por qué se viaja y qué se necesita transportar o recuperar, pero el foco permanece en la expedición.

## 3.2 Biomas y regiones propuestas

| Región | Entorno | Retos dominantes | Dificultad propuesta |
|---|---|---|---|
| Green Valley | Bosques, caminos de tierra, pequeños ríos. | Barro moderado, pendientes suaves y obstáculos ligeros. | Baja |
| Rocky Highlands | Montañas y caminos rocosos. | Desniveles, rocas, articulación y altura libre. | Media |
| Wild Forest | Bosque denso y caminos abandonados. | Barro profundo, árboles caídos y visibilidad reducida. | Media-alta |
| Frozen Pass | Nieve y hielo. | Baja adherencia, frío y rutas expuestas. | Alta |
| Lost Territory | Territorio remoto sin infraestructura clara. | Navegación, recuperación y acondicionamiento intensivo. | Muy alta |

Estas regiones son una visión de expansión, no el alcance obligatorio del MVP.

## 3.3 Estructura del mundo

**Propuesta:** regiones amplias y explorables conectadas por accesos o desbloqueos. No se exige construir un mundo abierto gigantesco en la primera versión.

La primera región debe ser pequeña pero sistémicamente rica: varias rutas, un camino principal que pueda deteriorarse, al menos una ruta alternativa, puntos de suministro y lugares donde extraer material.

## 3.4 Condiciones ambientales

La lluvia, humedad, nieve y temperatura pueden modificar el estado de algunas superficies. El alcance inicial se limita a valores ambientales que influyan en humedad y adherencia. Una simulación meteorológica completa no es requisito del primer MVP.

---

# 4. Bucle principal de juego

1. **Seleccionar una expedición:** revisar destino, objetivo, restricciones y rutas conocidas.
2. **Preparar el vehículo:** elegir neumáticos, tracción, mejoras, herramientas, combustible y carga.
3. **Iniciar la expedición:** conducir, explorar y observar el estado del camino.
4. **Resolver obstáculos:** elegir una ruta alternativa, usar el vehículo, desplegar herramientas o modificar el terreno.
5. **Completar el objetivo:** entregar carga, descubrir una localización, recuperar un vehículo o acondicionar un acceso.
6. **Obtener recompensa:** dinero, reputación, acceso a misiones, materiales o mejoras.
7. **Evaluar el estado del mundo y del vehículo:** las modificaciones ambientales permanecen y pueden afectar futuras expediciones.

El jugador puede abandonar una ruta y regresar más tarde. El mundo deberá reflejar las intervenciones que realizó previamente.

---

# 5. Conducción y vehículos

## 5.1 Categorías propuestas

| Categoría | Perfil | Uso previsto |
|---|---|---|
| Compact 4x4 | Ligero y maniobrable. | Exploración y rutas estrechas. |
| Utility 4x4 | Equilibrado y versátil. | Expediciones generales. |
| Off-road Truck | Mayor capacidad de carga. | Transporte de materiales. |
| Expedition 4x4 | Preparación avanzada. | Expediciones exigentes. |
| Heavy Recovery | Gran capacidad de recuperación. | Rescate y remolque. |

El MVP utilizará un único vehículo compacto 4x4 de prueba. Los demás son categorías futuras.

## 5.2 Atributos del vehículo

Cada vehículo podrá definir:

- Masa total y distribución de masa.
- Potencia y par motor.
- Relación de transmisión.
- Sistema de tracción.
- Distancia entre ejes y vías.
- Altura libre al suelo.
- Ángulos de ataque, ventral y salida.
- Recorrido y rigidez de suspensión.
- Tipo, tamaño y presión de neumáticos.
- Capacidad de combustible y carga.
- Puntos de anclaje y recuperación.

Los atributos deberán afectar al comportamiento. No serán únicamente estadísticas visuales.

## 5.3 Controles de conducción previstos

- Acelerador y freno.
- Marcha atrás y selección de marchas.
- Dirección.
- Freno de estacionamiento.
- Selección de 2WD/4WD cuando el vehículo lo permita.
- Bloqueo de diferencial cuando esté equipado.
- Reductora cuando esté equipada.
- Cabrestante.
- Luces y cámara.

El modelo exacto de transmisión y control queda pendiente de prueba.

## 5.4 Personalización

- Neumáticos de carretera, mixtos, barro, roca y nieve.
- Suspensión y altura.
- Cabrestante y puntos de anclaje.
- Defensas y protecciones inferiores.
- Snorkel y accesorios funcionales.
- Portaequipajes, almacenamiento y combustible adicional.
- Herramientas y contenedores de carga.

Cada mejora debe incluir ventajas y posibles contrapartidas. Por ejemplo, elevar la suspensión aumenta la altura libre, pero puede elevar el centro de gravedad.

---

# 6. Personaje y actividad a pie

## 6.1 Decisión confirmada

El jugador puede salir del vehículo y controlar un personaje en tercera persona. El personaje puede desplazarse, seleccionar herramientas e interactuar con el vehículo y el entorno.

## 6.2 Función de la actividad a pie

La actividad a pie es utilitaria y complementa la conducción. Incluye:

- Inspeccionar obstáculos y terreno.
- Extraer y mover materiales.
- Rellenar, nivelar y compactar.
- Reparar componentes accesibles del vehículo.
- Utilizar herramientas de corte.
- Instalar planchas de tracción.
- Conectar y operar equipamiento de recuperación.
- Cargar y descargar materiales.

No se incluye combate, árbol de habilidades RPG ni supervivencia personal en el MVP.

## 6.3 Estados del personaje

- Idle.
- Walking.
- Running.
- Interacting.
- Using Tool.
- Entering Vehicle.
- Exiting Vehicle.
- Incapacitated (solo si se introduce una mecánica de accidente; pendiente).

El cambio entre conductor y personaje debe bloquearse cuando el vehículo esté en movimiento o en una condición insegura definida por el sistema de interacción.

## 6.4 Herramientas e inventario

El inventario distingue:

1. Herramientas transportadas por el personaje.
2. Herramientas y materiales guardados en el vehículo.
3. Equipamiento instalado en el vehículo.

Las herramientas deben describir identificador, categoría, peso, volumen, acciones soportadas, alcance, duración y consumibles requeridos. La durabilidad se incluirá solo si aporta decisiones jugables.

---

# 7. Sistema de terreno — BR-TRN

## 7.1 Objetivo

Representar superficies con geometría y propiedades físicas modificables. La geometría visual, la colisión y las propiedades utilizadas por la conducción deben corresponder al mismo estado lógico del terreno.

## 7.2 Propiedades de una superficie

- Material superficial.
- Elevación.
- Humedad.
- Compactación.
- Densidad aparente.
- Cohesión.
- Deformabilidad.
- Adherencia.
- Capacidad de carga.
- Espesor de la capa superficial.

Los valores se definen mediante perfiles de material y parámetros configurables, no mediante constantes dispersas por los scripts.

## 7.3 Materiales iniciales

| Material | Comportamiento objetivo |
|---|---|
| Tierra | Deformación moderada, excavable y compactable. |
| Barro | Alta deformabilidad y sensibilidad a la humedad; puede formar surcos profundos. |
| Grava | Material granular desplazable, útil para acondicionar caminos. |
| Roca | No deformable como superficie ordinaria; algunos bloques pueden ser objetos independientes. |

Nieve, arena, asfalto y mezclas de materiales quedan para ampliaciones posteriores, salvo que sean necesarios para validar el diseño.

## 7.4 Respuesta al vehículo

La deformación depende de masa, distribución de carga, neumático, superficie de contacto, fuerza transmitida, deslizamiento, velocidad, humedad y compactación previa.

Se deben representar dos fenómenos agregados:

- **Compresión:** el peso reduce la altura de la superficie y aumenta su compactación.
- **Cizallamiento:** la rueda desplaza material y forma surcos y acumulaciones laterales.

## 7.5 Surcos

Un surco se describe como una modificación persistente de la superficie que incluye profundidad, anchura, perfil transversal, material desplazado y compactación local.

Consecuencias posibles:

- Pérdida de adherencia.
- Dificultad de dirección.
- Contacto de bajos o diferencial.
- Pérdida de avance.
- Atasco.

El paso repetido por una misma trayectoria puede profundizar los surcos. El jugador debe poder deteriorar accidentalmente una ruta al insistir en atravesarla.

## 7.6 Consistencia

No se aceptará un surco que solo exista en el shader. La colisión y el comportamiento del vehículo deben reflejar la modificación. Las normales, materiales visuales y efectos de partículas pueden ser aproximados, pero la forma que afecta a las ruedas debe ser real.

---

# 8. Deformación del terreno — BR-DEF

## 8.1 Operaciones soportadas en el MVP

| Operación | Resultado esperado |
|---|---|
| Wheel Compression | Compresión del material bajo las ruedas. |
| Wheel Shearing | Desplazamiento superficial y formación de surcos. |
| Excavation | Extracción de material y reducción de elevación. |
| Deposit | Incorporación de material y aumento de elevación. |
| Leveling | Distribución del material para reducir irregularidades. |
| Compaction | Cambio de densidad/compactación y resistencia. |

La erosión por agua se deja fuera del primer prototipo. Puede añadirse más adelante usando reglas de desplazamiento limitadas.

## 8.2 Conservación de material

El material no puede aparecer ni desaparecer arbitrariamente.

- La excavación reduce la reserva de material del origen.
- El material extraído se convierte en inventario o carga.
- El depósito consume del inventario o carga.
- La compactación puede reducir el volumen ocupado, pero no la masa.
- Los efectos visuales de tierra desplazada no constituyen una fuente de material adicional.

El modelo numérico definitivo debe elegirse en el spike. La referencia de diseño es conservar masa mediante cantidades físicas o una magnitud equivalente estable.

## 8.3 Límites geométricos

El MVP debe cubrir surcos, excavaciones, rellenos y nivelación de superficies transitables. No necesita cuevas, túneles, voladizos ni edición tridimensional arbitraria. Si en el futuro se requieren esas formas, se evaluará una representación volumétrica o geometría adicional.

---

# 9. Materiales y logística — BR-MAT

## 9.1 Fuentes

- Material extraído del terreno.
- Suministros de depósitos o puntos de misión.
- Material transportado como cargamento.

## 9.2 Datos de material

Cada lote o cantidad agregada debe identificar:

- Tipo de material.
- Cantidad o masa.
- Volumen estimado.
- Densidad de referencia.
- Humedad cuando proceda.
- Procedencia.
- Ubicación actual: terreno, inventario, contenedor, vehículo o zona depositada.

## 9.3 Transporte

Los materiales ocupan volumen y añaden masa. El peso y su distribución afectan a aceleración, frenada, centro de gravedad y capacidad de atravesar superficies blandas.

## 9.4 Carga de misión consumida

Ejemplo de diseño: una misión exige entregar 500 kg de grava. El jugador encuentra una zona con surcos y decide utilizar 100 kg de la carga para reparar el camino. El vehículo pierde ese peso, la carretera mejora y quedan 400 kg disponibles para entregar. La recompensa debe reconocer la entrega parcial y no duplicar el material gastado.

El consumo debe ser una decisión explícita del jugador.

---

# 10. Reparación y acondicionamiento de caminos — BR-RPR

## 10.1 Objetivo

Permitir que el jugador recupere o mejore la transitabilidad mediante operaciones físicas sobre la superficie.

## 10.2 Operaciones

1. **Extracción:** obtener tierra, barro o grava de una zona apta.
2. **Rellenado:** depositar material en surcos y depresiones.
3. **Nivelación:** redistribuir material para corregir irregularidades.
4. **Compactación:** aumentar la resistencia del relleno.
5. **Drenaje simplificado:** crear o despejar un canal de evacuación en situaciones seleccionadas.

## 10.3 Flujo de reparación

1. Inspeccionar el tramo.
2. Identificar la zona problemática.
3. Elegir operación y material.
4. Seleccionar una fuente de material.
5. Extraer o descargar material.
6. Transportarlo si es necesario.
7. Depositarlo en el destino.
8. Nivelar.
9. Compactar cuando corresponda.
10. Validar la transitabilidad mediante inspección o prueba de conducción.

## 10.4 Calidad de reparación

La calidad depende de cantidad, tipo de material, humedad, compactación y geometría final.

Un relleno de barro húmedo puede solucionar temporalmente el desnivel, pero volver a deformarse. La grava correctamente distribuida y compactada debe ofrecer una superficie más estable.

No debe existir una opción de “reparar” que simplemente restablezca el terreno original sin consumir material ni modificar su estado físico.

---

# 11. Herramientas — BR-TOL

## 11.1 Herramientas de terreno

| Herramienta | Acciones |
|---|---|
| Pala | Excavar y depositar pequeñas cantidades. |
| Pico/azada | Aflojar material compacto. |
| Compactador manual | Compactar rellenos localizados. |
| Motosierra | Cortar determinados obstáculos de madera. |

## 11.2 Herramientas mecánicas

| Herramienta | Acciones |
|---|---|
| Kit mecánico | Reparaciones básicas de campo. |
| Gato hidráulico | Elevar el vehículo para intervenir. |
| Compresor | Ajustar presión de neumáticos. |
| Kit de neumáticos | Reparar pinchazos. |

## 11.3 Recuperación

| Equipamiento | Acciones |
|---|---|
| Cabrestante | Recuperar el vehículo y desplazar objetos compatibles. |
| Planchas de tracción | Proporcionar una superficie temporal para superar barro o arena. |

Cada herramienta debe validar objetivo, distancia, estado, inventario, consumibles y duración antes de ejecutar una acción.

---

# 12. Reparación del vehículo — BR-VRP

## 12.1 Componentes del MVP

| Componente | Daño previsto | Reparación |
|---|---|---|
| Neumáticos | Pinchazo o pérdida de integridad. | Kit de neumáticos. |
| Suspensión | Daño básico por impactos. | Kit mecánico o taller. |
| Motor | Deterioro simplificado. | Reparación limitada o taller. |
| Transmisión | Deterioro simplificado. | Reparación limitada o taller. |
| Carrocería | Daño visual. | Reparación cosmética posterior. |

La primera prioridad es implementar neumáticos y un modelo sencillo de daños mecánicos. No se requiere simular cada pieza interna del motor en el MVP.

## 12.2 Reparación de campo

El jugador estaciona el vehículo, accede al componente, inspecciona el daño, valida herramientas y consumibles, ejecuta la reparación y actualiza el estado del componente.

El taller permite reparaciones completas. Las reparaciones de campo son limitadas por tipo de daño y recursos.

---

# 13. Destrucción ambiental — BR-DST

## 13.1 Elementos seleccionados para el MVP

| Elemento | Interacción |
|---|---|
| Ramas | Rotura por impacto o herramienta. |
| Árboles pequeños | Corte o derribo controlado. |
| Troncos | Desplazamiento con herramienta o cabrestante. |
| Vallas de madera | Rotura por impacto. |
| Señales | Daño o desplazamiento. |
| Rocas pequeñas | Desplazamiento o destrucción controlada según tipo. |

## 13.2 Estados de objeto

`INTACT`, `DAMAGED`, `BROKEN`, `DETACHED`, `DISPLACED` y `DESTROYED`.

Cada tipo de objeto define transiciones permitidas, umbrales y respuesta física. Un tronco desplazado puede acabar bloqueando otra parte de la ruta.

## 13.3 Persistencia

Los objetos modificados conservan su estado, transformación y, cuando proceda, estado de integridad. Los objetos destruidos no reaparecen tras cargar la partida.

No se exige destrucción universal de todos los elementos del escenario.

---

# 14. Persistencia ambiental — BR-SAV

## 14.1 Decisión confirmada

Las modificaciones del terreno y los objetos ambientales modificados deben persistir entre sesiones. La persistencia completa es un requisito del MVP.

## 14.2 Datos persistentes

**Terreno:** elevación, surcos, excavaciones, rellenos, material superficial, humedad y compactación.  
**Materiales:** cantidades extraídas, transportadas, depositadas y consumidas.  
**Objetos:** estado, posición, rotación, integridad y relación con elementos desprendidos relevantes.  
**Vehículos:** posición, configuración, daños, carga y estado mecánico.  
**Personaje:** última posición segura, inventario y herramientas.  
**Mundo:** progreso de misiones, contratos y estados de región.

## 14.3 Modelo de persistencia propuesto

El mundo se divide en sectores o chunks. Cada sector tiene un estado base y un conjunto de cambios respecto a ese estado. Los cambios pueden consolidarse periódicamente en snapshots.

La implementación debe permitir reconstruir el estado completo sin depender de reproducir una secuencia ilimitada de eventos desde el inicio de la partida.

## 14.4 Simulación fuera de zona

La persistencia completa no implica mantener todas las físicas activas. Los objetos y sectores descargados conservan su último estado estable. Al volver a cargarlos, se reconstruyen visualización, colisión y propiedades desde los datos guardados.

## 14.5 Integridad

- Guardado atómico o con estrategia equivalente de recuperación.
- Versionado del esquema de guardado.
- Evitar duplicación o pérdida de materiales tras cargar.
- Reconstruir colisión a partir del mismo estado lógico que la geometría.
- Guardar modificaciones críticas tras operaciones que cambien masa o geometría.

---

# 15. Misiones y progresión

## 15.1 Tipos de misión propuestos

**Exploración:** localizar refugios, rutas alternativas o puntos de interés.  
**Transporte:** llevar suministros, combustible o materiales.  
**Recuperación:** sacar vehículos u objetos de zonas complicadas.  
**Acondicionamiento:** despejar, rellenar, nivelar o reparar un camino.  
**Acceso provisional:** crear una superficie de paso con materiales transportados.

## 15.2 Resultados parciales

Las misiones podrán reconocer entregas parciales o soluciones alternativas. Por ejemplo, utilizar parte de la grava de un contrato para acondicionar una ruta puede mejorar la transitabilidad, pero reducir la cantidad entregada y la recompensa.

## 15.3 Progresión

La progresión propuesta combina dinero, reputación, mejoras de vehículo, herramientas, contratos y acceso a nuevas regiones.

---

# 16. Interfaz y experiencia de usuario

## 16.1 HUD de conducción

- Velocímetro.
- Marcha.
- Tracción y diferencial.
- Combustible.
- Temperatura o estado mecánico cuando aplique.
- Daños.
- Brújula.
- Minimapa y objetivo activo.

## 16.2 HUD a pie

- Herramienta equipada.
- Cantidad de material transportado.
- Indicador de objetivo interactuable.
- Acción disponible y requisitos.
- Estado del inventario.

## 16.3 Interfaces adicionales

- Mapa de expedición.
- Garaje y personalización.
- Inventario y carga.
- Contratos y misiones.
- Inspección y reparación.

La interfaz debe priorizar la lectura del terreno y no saturar la pantalla.

---

# 17. Dirección artística y sonido

## 17.1 Dirección visual propuesta

- 3D estilizado con proporciones de vehículos y entornos creíbles.
- Entornos naturales atmosféricos.
- Iluminación natural.
- Materiales de terreno claramente diferenciables.
- Vehículos con siluetas y accesorios legibles.
- Efectos físicos que comuniquen compresión, barro desplazado, polvo, agua y daños.

No se busca realismo gráfico extremo. La prioridad es coherencia visual, legibilidad de la deformación y un coste artístico asumible.

## 17.2 Sonido

El sonido debe reforzar la lectura física: motor, transmisión, suspensión, contacto con grava, barro, agua, impactos, herramientas, cabrestante y ambiente natural.

---

# 18. Alcance del MVP

El MVP debe demostrar una expedición completa en una región pequeña y sistémicamente rica.

| Sistema | Alcance del MVP |
|---|---|
| Mundo | Una región montañosa de prueba. |
| Vehículos | Un vehículo compacto 4x4. |
| Personaje | Movimiento en tercera persona y herramientas. |
| Conducción | Aceleración, freno, dirección y comportamiento sobre terreno. |
| Terreno | Tierra, barro y grava. |
| Deformación | Compresión, surcos, excavación, relleno, nivelación y compactación. |
| Materiales | Extracción, inventario, carga, depósito y conservación. |
| Reparación de caminos | Flujo completo de rellenado y compactación. |
| Herramientas | Pala, herramienta para aflojar terreno y compactador. |
| Recuperación | Cabrestante o solución equivalente y planchas de tracción. |
| Destrucción | Selección limitada de madera, vallas y objetos pequeños. |
| Reparación de vehículo | Neumáticos y daños mecánicos básicos. |
| Persistencia | Estado de terreno, materiales, objetos, vehículo y personaje. |
| Misiones | Exploración, transporte y acondicionamiento. |
| Guardado | Guardado local versionado. |

## 18.1 Vertical slice propuesto

Una expedición de 15–20 minutos:

1. Recoger una misión en el garaje.
2. Preparar vehículo y herramientas.
3. Transportar suministros por un camino forestal.
4. Generar o encontrar surcos profundos.
5. Inspeccionar el tramo a pie.
6. Extraer material cercano o consumir parte de la carga.
7. Rellenar, nivelar y compactar.
8. Atravesar el tramo reparado.
9. Entregar la carga restante.
10. Guardar, cerrar, volver a cargar y comprobar que el mundo conserva sus modificaciones.

## 18.2 Fuera del MVP

- Multijugador.
- Mundo abierto gigantesco.
- Construcción libre de estructuras.
- Simulación granular de cada partícula.
- Erosión e hidráulica avanzadas.
- Cuevas, túneles y voladizos editables.
- Destrucción universal.
- Gran catálogo de vehículos.
- Sistemas completos de supervivencia personal.
- Campaña narrativa extensa.

---

# 19. Arquitectura funcional y contratos entre sistemas

El GDD define responsabilidades de gameplay, no impone todavía la implementación exacta.

| Módulo | Responsabilidad | No debe hacer directamente |
|---|---|---|
| BR-TRN Terrain | Estado lógico, materiales y propiedades de superficie. | Gestionar inventarios de jugador. |
| BR-DEF Deformation | Calcular y aplicar cambios de superficie. | Guardar archivos por su cuenta. |
| BR-MAT Materials | Procedencia, cantidad, masa y ubicación de materiales. | Modificar mallas directamente. |
| BR-RPR Road Repair | Coordinar operaciones de acondicionamiento. | Escribir datos internos de terreno sin su API. |
| BR-TOL Tools | Selección y ejecución de herramientas. | Alterar estado interno de otros módulos. |
| BR-VRP Vehicle Repair | Daños y reparaciones del vehículo. | Cambiar directamente inventario/carga sin contrato. |
| BR-DST Destruction | Estados de objetos ambientales. | Gestionar persistencia física de sectores. |
| BR-SAV Persistence | Guardado, carga, migración y recuperación. | Contener reglas de gameplay. |
| BR-VEH Vehicle | Física, configuración y carga del vehículo. | Poseer el modelo de terreno. |
| BR-PLY Player | Movimiento e interacciones del personaje. | Ejecutar deformación por su cuenta. |
| BR-MIS Missions | Objetivos, condiciones y recompensas. | Duplicar el conteo de materiales. |

Los sistemas deberán comunicarse mediante interfaces explícitas, mensajes o comandos validados. Se evitarán referencias cruzadas que permitan a cualquier módulo modificar recursos internos de otro.

---

# 20. Riesgos y validación

| ID | Riesgo | Prioridad |
|---|---|---|
| RSK-001 | Coste de deformación y reconstrucción de malla. | Crítica |
| RSK-002 | Actualización fiable de colisión tras cambiar el terreno. | Crítica |
| RSK-003 | Conservación de masa/material. | Alta |
| RSK-004 | Persistencia y reconstrucción de sectores. | Crítica |
| RSK-005 | Coste de múltiples vehículos y superficies activas. | Alta |
| RSK-006 | Coherencia entre terreno, rueda y vehículo. | Crítica |
| RSK-007 | Persistencia de objetos destruidos/desplazados. | Alta |
| RSK-008 | Tamaño y frecuencia de guardados. | Alta |
| RSK-009 | Rendimiento en PC de gama media. | Alta |

El primer Technical Spike aborda principalmente RSK-001, RSK-002, RSK-003 y RSK-004.

---

# 21. Principios no negociables

1. El entorno reacciona a las acciones del jugador.
2. Las modificaciones físicas tienen consecuencias jugables.
3. Los materiales tienen procedencia y cantidad verificables.
4. Una reparación mejora físicamente el terreno.
5. El vehículo responde a la geometría y propiedades actuales.
6. Las modificaciones persisten entre sesiones.
7. Las herramientas ofrecen soluciones alternativas.
8. El mundo no se restablece automáticamente al abandonar una zona.
9. La persistencia no obliga a simular en tiempo real regiones descargadas.
10. La complejidad física debe mejorar la experiencia y no convertirse en simulación opaca.

---

# 22. Historial de versiones

| Versión | Cambios |
|---|---|
| 0.1 | Concepto inicial, ambientación, gameplay, vehículos y propuesta de MVP. |
| 0.2 | La deformación del terreno, la destrucción ambiental, las herramientas y la reparación de carreteras pasan a ser pilares y sistemas del MVP. |
| 0.3 | Se confirma la actividad a pie en tercera persona, la persistencia ambiental completa y Godot para el prototipo técnico. Se amplían contratos funcionales y criterios de aceptación. |

---

# 23. Documento relacionado

El documento `Beyond-the-Road_Technical-Spike-01_Godot.md` define la prueba de arquitectura y deformación del terreno, incluyendo hipótesis técnicas, estructura del proyecto, contratos, fases de implementación, pruebas y criterios de salida.
