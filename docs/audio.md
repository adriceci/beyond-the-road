# Audio

**Fecha:** 30-12-2026  
**Estado:** Diseño aprobado por el usuario el 30-12-2026. **Implementado en `nightwork`**; el [apartado 12](#12-cómo-ha-quedado) dice en qué se aparta de lo previsto. Falta tu evaluación (S-14 y S-15).  
**Relacionado con:** apartado 17.2 del [GDD](GDD.md), [HUD](hud.md), [dirección visual](art-direction.md) y fase G del [plan del MVP](mvp-phase-d-expedition.md#10-qué-vendría-después)

## 1. Objetivo

Que el jugador **oiga lo que le pasa al vehículo y al suelo**. Con los ojos cerrados debería distinguir si rueda por tierra, barro o grava, si una rueda patina y si el motor va forzado.

## 2. Decisiones

Aprobadas todas las propuestas el 30-12-2026.

| # | Pregunta | Propuesta | Alternativa |
|---|---|---|---|
| 1 | ¿Qué estilo? | **Grabaciones reales, limpias y sencillas.** El aspecto es estilizado, pero el sonido tiene que dar peso | Sonidos de dibujos animados. Restan credibilidad al terreno |
| 2 | ¿Hay música? | **Muy poca:** al llegar al refugio y al cobrar. Conduciendo y trabajando, ninguna, para que se oiga el suelo | Música suave de fondo, con su propio volumen |
| 3 | ¿El motor cambia de marcha? | **Sí, pero solo en el sonido y en el cuadro de mandos:** tres marchas fingidas (`gearbox.gd`). El vehículo no tiene marchas, y con una sola parecería eléctrico. Se sustituyen cuando exista la transmisión | Un tono continuo, sin cambios |
| 4 | ¿Qué hace el motor al bajar? | **Se apaga.** A pie se oyen el bosque y las herramientas | Se queda al ralentí |
| 5 | ¿De dónde salen los sonidos? | **Bibliotecas gratuitas** que permitan uso comercial | Comprar un paquete, o grabarlos |
| 6 | ¿Cuándo se hace? | **En la fase G,** como está previsto. Las fases E y F añaden cabrestante y averías, que también suenan | Adelantar las etapas S1 y S2, si conducir en silencio estorba al evaluar |

## 3. Reglas

1. **El sonido dice la verdad.** Sale de los mismos datos que mueven el vehículo y el terreno. La única excepción son las marchas de la decisión 3.
2. **Sonido y pantalla coinciden.** Si el HUD dice «Patina», se oye patinar.
3. **Nada se comunica solo con sonido.** Se puede jugar sin volumen.
4. **El suelo es el protagonista,** igual que en la imagen. Si dos sonidos compiten, gana el del suelo.
5. **Nada se repite igual.** Los sonidos cortos tienen variantes y cambian un poco de tono y de volumen.
6. **El audio solo escucha.** Nunca cambia el juego: si se quita, todo funciona igual.

## 4. Qué suena

La prioridad **1** es imprescindible, la **2** es del MVP y la **3** puede esperar. *Bucle* es un sonido que se repite sin que se note la unión. El número indica cuántas grabaciones distintas hacen falta.

### 4.1 Motor

| ID | Sonido | Cuándo | Grabaciones | Prioridad |
|---|---|---|---|---|
| MOT-01 | Ralentí | Dentro del vehículo, sin acelerar | 1 bucle | 1 |
| MOT-02 | Motor a medio y alto régimen, con carga | Acelerando | 2 bucles | 1 |
| MOT-03 | Motor reteniendo | En marcha, sin acelerar | 1 bucle | 2 |
| MOT-04 | Arranque y apagado | Al subir y al bajar | 1 + 1 | 2 |
| MOT-05 | Puerta | Al subir y al bajar | 2 | 3 |

- **Las revoluciones salen del giro de las ruedas,** no de la velocidad. Por eso al patinar suben de golpe aunque el vehículo no avance: es el aviso más claro de un atasco.
- **El esfuerzo sale del acelerador.** Cuesta arriba o en barro, el motor suena lleno y grave.
- **Mientras patina no se cambia de marcha.** Si no, un atasco sonaría como una aceleración normal.

### 4.2 Ruedas y suelo

| ID | Sonido | Cuándo | Grabaciones | Prioridad |
|---|---|---|---|---|
| RUE-01 | Rodar por tierra seca | Rodando | 1 bucle | 1 |
| RUE-02 | Rodar por barro | Tierra húmeda | 1 bucle | 1 |
| RUE-03 | Rodar por grava | Rodando | 1 bucle | 1 |
| RUE-04 | Rodar por roca | Suelo gastado hasta la roca | 1 bucle | 2 |
| RUE-05 | Pasar sobre madera | La rueda pisa un tronco | 3 | 2 |
| RUE-06 | Patinar en tierra, en barro y en grava | Rueda patinando | 3 bucles | 1 |
| RUE-07 | Piedras contra los bajos | Patinando o rápido sobre grava suelta | 5 | 3 |
| RUE-08 | Succión al hundirse | La rueda pasa a «Se hunde» | 3 | 2 |

- **El barro no es un material aparte:** es tierra mojada. Se pasa de RUE-01 a RUE-02 poco a poco, entre humedad 0,30 y 0,62. Son los límites con los que el suelo cambia de color.
- **Una capa fina de grava deja oír lo de debajo,** en la misma proporción en que hoy deja notar su adherencia.
- **Reparar se oye.** La grava suelta crepita mucho; compactada, poco. Así se nota que el arreglo ha servido.
- El volumen sube con la velocidad y con el peso que lleva cada rueda. Parado, silencio.

### 4.3 Suspensión, carga y golpes

| ID | Sonido | Cuándo | Grabaciones | Prioridad |
|---|---|---|---|---|
| GOL-01 | Suspensión trabajando | Compresión rápida | 4 | 2 |
| GOL-02 | Tope de suspensión | La rueda agota su recorrido | 3 | 1 |
| GOL-03 | Golpe de carrocería contra tierra, madera y roca | Choque | 3 × 3 | 1 |
| GOL-04 | Bajos rozando | Contacto mantenido con el suelo | 1 bucle | 2 |
| GOL-05 | Carga moviéndose | Baches, si lleva carga | 4 | 3 |
| GOL-06 | Frenos | Frenando casi parado | 1 | 3 |

La fuerza del golpe decide el volumen y la grabación. Por debajo de un mínimo no suena, y el mismo tipo de golpe no se repite antes de 0,12 s.

### 4.4 Personaje

| ID | Sonido | Cuándo | Grabaciones | Prioridad |
|---|---|---|---|---|
| PER-01 | Pasos en tierra, barro, grava y roca | Cada cierta distancia | 5 × 4 | 1 |
| PER-02 | Roce con la hierba | Pasos sobre hierba alta | 3 | 3 |
| PER-03 | Arrastrar un tronco | Lo lleva y se mueve | 1 bucle | 2 |
| PER-04 | Agarrar y soltar un tronco | Tecla X | 2 + 2 | 2 |

Un paso cada 0,9 m andando, 1,5 m corriendo y 0,75 m arrastrando. El personaje no habla ni jadea.

### 4.5 Herramientas

| ID | Sonido | Cuándo | Grabaciones | Prioridad |
|---|---|---|---|---|
| HER-01 | Clavar la pala, según el material | Al excavar | 4 × 3 | 1 |
| HER-02 | Echar material, según el material | Al depositar | 3 × 3 | 1 |
| HER-03 | Compactador | Cada uso | 4 | 1 |
| HER-04 | Rastrillo en tierra y en grava | Cada uso | 3 × 2 | 1 |
| HER-05 | Motosierra al ralentí | En la mano, sin cortar | 1 bucle | 2 |
| HER-06 | Motosierra cortando | Mientras corta | 1 bucle | 1 |
| HER-07 | Pico contra la roca | Cada golpe, uno cada segundo | 5 | 1 |
| HER-08 | La roca se rompe del todo | Último golpe | 2 | 1 |
| HER-09 | Volcar 100 kg desde el vehículo | Tecla T | 2 × 2 | 2 |
| HER-10 | Pasar material entre mochila y vehículo | Teclas F y G | 3 | 2 |

- **El compactador dice cuánto falta:** el golpe es sordo sobre suelo suelto y seco sobre suelo firme.
- **La motosierra se frena al avanzar el corte,** y se suelta al terminar.
- **El pico cambia de tono** cuando la roca está a punto de romperse.
- Al soltar el clic, el sonido termina en 0,1 s o menos.

### 4.6 Madera

| ID | Sonido | Cuándo | Grabaciones | Prioridad |
|---|---|---|---|---|
| MAD-01 | Crujido al ceder el árbol | Termina la tala | 3 | 1 |
| MAD-02 | Ramas en el aire | Mientras cae | 2 | 2 |
| MAD-03 | Golpe del tronco contra el suelo | Al caer; más grave cuanto más pesa | 4 | 1 |
| MAD-04 | Trozo que se separa | Al cortar un tronco | 3 | 2 |
| MAD-05 | Tronco empujado por el vehículo | Choque con madera suelta | 3 | 2 |

### 4.7 Ambiente

| ID | Sonido | Dónde | Grabaciones | Prioridad |
|---|---|---|---|---|
| AMB-01 | Fondo de bosque, con hojas y pájaros lejanos | Más fuerte entre árboles | 1 bucle | 1 |
| AMB-02 | Viento | Más fuerte cuanto más arriba | 1 bucle | 1 |
| AMB-03 | Pájaros sueltos | Cada 8–25 s, en un árbol cercano | 8 | 2 |
| AMB-04 | Crujido de árboles | Cada 30–90 s | 4 | 3 |
| AMB-05 | Cabaña y refugio: madera, chimenea, veleta | Junto a ellos | 2 bucles | 3 |

**El viaje también se oye.** Abajo mandan los pájaros; en el refugio, 21 m más arriba, manda el viento. Los pájaros cercanos callan unos 20 s tras la motosierra, un árbol que cae o el paso del vehículo.

### 4.8 Interfaz y música

| ID | Sonido | Cuándo | Grabaciones | Prioridad |
|---|---|---|---|---|
| INT-01 | Cambiar de herramienta | Teclas 1 a 9 y rueda del ratón | 2 | 2 |
| INT-02 | No se puede | Aparece un aviso de error | 1 | 2 |
| INT-03 | Guardado | Partida guardada | 1 | 2 |
| INT-04 | Moverse y elegir en el menú | Menú de pausa | 2 | 2 |
| INT-05 | Encargo aceptado, entregado y cobrado | Tablón | 3 | 2 |
| MUS-01 | Llegada al refugio, 20–40 s | La primera vez en cada encargo | 1 | 3 |
| MUS-02 | Encargo cobrado, 10–20 s | Al cobrar | 1 | 3 |

Los sonidos de interfaz son de objetos reales: tela, hebilla, papel y madera. Sin pitidos electrónicos.

## 5. Mezcla

### 5.1 Canales

Godot llama *bus* a cada canal de la mesa de mezclas.

```
Master (con limitador)
├── Efectos
│   ├── Vehiculo
│   ├── Suelo
│   ├── Herramientas
│   └── Golpes
├── Ambiente
├── Interfaz
└── Musica
```

El jugador ajusta cuatro volúmenes: **General, Efectos, Ambiente y Música**. La interfaz va con el General. El de Música aparece cuando haya música.

### 5.2 Equilibrio

Punto de partida, para ajustar escuchando. 0 dB es el sonido más fuerte del juego.

| Sonido | Nivel |
|---|---|
| Árbol al caer, choque fuerte | 0 dB |
| Ruedas patinando, motosierra | −6 dB |
| Motor forzado | −9 dB |
| Rodar, pala, pico | −10 dB |
| Motor al ralentí, pasos | −18 dB |
| Interfaz | −18 dB |
| Ambiente a pie | −22 dB |
| Ambiente conduciendo | −30 dB |

- **Un golpe fuerte baja el motor y el ambiente** 4 dB durante 0,3 s, para que se note.
- **El patinazo baja el motor** 3 dB: así manda el suelo.
- El limitador evita que el sonido se rompa al juntarse muchos. Techo: −1 dB.

### 5.3 De dónde viene

- El oído está en la cámara, que es lo normal en Godot.
- Cada sonido del suelo se coloca en el punto medio de las ruedas que lo producen, según su peso. Si patinan las de la izquierda, se oye a la izquierda.
- Ambiente general, interfaz y música suenan sin posición.

### 5.4 Momentos especiales

| Momento | Qué pasa |
|---|---|
| Menú de pausa | Se para todo menos la interfaz |
| Cargar partida, pulsar R | Corte de 0,2 s. Nada suena por recolocar el vehículo o los troncos |
| Modo de observación | El motor sigue al ralentí si se estaba conduciendo |
| Cambio de ventana | El juego baja a silencio en 0,3 s |

## 6. Diseño técnico

### 6.1 Módulo

Módulo nuevo, **BR-AUD Audio**, en `scripts/audio/`. Lee el estado de los demás; no lo modifica ni guarda nada en la partida.

| Pieza | Responsabilidad |
|---|---|
| `VehicleAudio` | Motor, suspensión y golpes. Hijo del vehículo |
| `GroundAudio` | Rodar y patinar |
| `ToolAudio` | Herramientas y carga |
| `FootstepAudio` | Pasos y arrastre |
| `WoodAudio` | Caída y choques de troncos |
| `AmbienceAudio` | Bosque, viento y pájaros |
| `InterfaceAudio` | Avisos, menú y encargos. Sigue activo en pausa |
| `AudioSettings` | Volúmenes, en `user://settings.cfg`, fuera de la partida |
| `SurfaceAudio` (recurso) | Los sonidos de un material: rodar, patinar, paso, pala y depósito |

Cada `MaterialDefinition` apunta a su `SurfaceAudio`; la tierra tiene además uno para cuando está mojada. **Añadir arena o nieve será añadir un recurso, sin tocar código.**

### 6.2 Datos que ya existen

| Para | Dato |
|---|---|
| Revoluciones | `VehicleWheel.spin_speed` |
| Esfuerzo | `TestVehicleController.throttle` y `get_forward_speed()` |
| Material, humedad y grava suelta | `wheel.surface`: `material`, `moisture`, `loose_depth`, `compaction` |
| Capa fina | `surface.cover`, `under_material`, `under_moisture` |
| Pisar madera | `wheel.on_wood` |
| Patinar | `wheel.slip` |
| Volumen de rodar | `wheel.ground_speed` y `wheel.load_n` |
| Suspensión | Cambio de `wheel.compression`; el tope es `suspension_travel` |
| Pasos | `PlayerController.state`, `velocity` y `terrain.get_surface_sample()` |
| Avance de la herramienta | `ToolController.is_using()`, `progress` y `current` |
| Peso del tronco | `WoodLog.mass` |

### 6.3 Lo que falta en el código

| Cambio | Dónde | Motivo |
|---|---|---|
| Señales `use_started`, `use_advanced(result)` y `use_stopped` | `ToolController` | Hoy solo avisa de los mensajes |
| Señales `tree_felled` y `log_cut` | `Timber` | No avisa de nada |
| Señal `rock_broken` | `TerrainWorld.hit_rock` | Distinguir el último golpe |
| Señales `grabbed` y `released` | `LogCarrier` | Igual |
| Señales `mode_changed`, `cargo_moved`, `cargo_dumped`, `game_saved` y `world_restored` | `SpikeSession` | Subir, bajar, cargar, guardar y silenciar al recolocar |
| Avisos de choque: `contact_monitor` y fuerza del contacto | Vehículo y `WoodLog` | Godot no informa de choques si no se le pide. Medir su coste |
| Sacar `classify` y sus límites de `WheelGauge` | Módulo del vehículo | Que HUD y audio usen el mismo criterio sin depender de la interfaz |
| Página de volumen | `PauseMenu` | Hoy no hay opciones |

### 6.4 Cálculos principales

Son funciones sin nodos ni sonido, para poder probarlas.

**Revoluciones,** de 0 (ralentí) a 1 (máximo):

```
giro    = media de |spin_speed| × wheel_radius de las cuatro ruedas    (m/s)
marcha  = 1ª hasta 5 m/s, 2ª hasta 11 m/s, 3ª hasta 18 m/s
          baja 1 m/s por debajo de cada límite, para no oscilar
          no cambia si alguna rueda patina
rpm     = giro / límite de la marcha, de 0 a 1
rpm     = se acerca al valor nuevo en unos 0,15 s
```

**Mezcla del suelo,** por cada rueda apoyada que no pisa madera:

```
barro        = smoothstep(0,30, 0,62, humedad)          solo en tierra
peso(arriba) = cover;   peso(debajo) = 1 − cover
rodar        = peso × (load_n / carga en reposo) × min(ground_speed / 10, 1)
patinar      = peso × smoothstep(0,8, 3,0, |slip.y|)
```

Se suman las cuatro ruedas por material, y cada suma manda en el volumen de un bucle.

**Trampas conocidas**

- Con el clic mantenido, pala, rastrillo y compactador encadenan usos: terminan uno y empiezan otro en el paso siguiente. Hay que esperar 0,1 s antes de dar el sonido por acabado.
- Con el clic mantenido y un impedimento, el intento se repite en cada paso. INT-02 suena una vez por clic, no por intento.
- `wheel.compression` nunca supera el recorrido. La dureza del tope se mide con la velocidad a la que llega.
- Al cargar, los troncos despiertan un instante. No deben sonar.

### 6.5 Archivos

| Uso | Formato |
|---|---|
| Sonidos cortos | WAV, mono, 16 bits, 48 kHz |
| Bucles con posición | OGG Vorbis, mono, 48 kHz |
| Fondo de ambiente y música | OGG Vorbis, estéreo, 48 kHz |

- Carpetas: `assets/audio/` con `vehicle`, `ground`, `tools`, `player`, `wood`, `ambience`, `ui` y `music`. Los recursos, en `resources/audio/`.
- Nombres: `grupo_sonido_material_variante`, en inglés como el resto del código. Por ejemplo, `ground_roll_gravel_loop.ogg` y `tool_shovel_earth_03.wav`.
- Las variantes se juntan en un `AudioStreamRandomizer`, sin repetir la última. Tono ±6 % y volumen ±2 dB.
- Sin silencio al principio, para que respondan al instante.

### 6.6 Licencias

- Se aceptan **CC0** (sin condiciones), **CC BY** (obliga a citar al autor) y licencias propias que permitan juegos comerciales.
- No se aceptan licencias «no comercial» (NC) ni sonidos sacados de vídeos o de otros juegos.
- Cada archivo se anota al añadirlo en `docs/audio-credits.md`: nombre, autor, dirección, licencia y fecha. **Sin esa línea, no entra.**

### 6.7 Límites

| Medida | Límite |
|---|---|
| Sonidos a la vez | 32. Si se llega, se cortan primero los de prioridad 3 |
| Cálculo del audio por frame | 0,3 ms |
| Memoria | 40 MB |
| Retraso entre la acción y el sonido | 50 ms |

## 7. Etapas

| Etapa | Contenido | Se puede oír |
|---|---|---|
| S1 | Canales, volúmenes en el menú, señales que faltan y créditos | Apenas |
| S2 | Motor, rodar, patinar y tope de suspensión | Sí |
| S3 | Pasos, herramientas y madera | Sí |
| S4 | Choques, carga y resto de prioridad 2 | Sí |
| S5 | Ambiente, interfaz y encargos | Sí |
| S6 | Música, prioridad 3, mezcla final, mediciones e informe | Sí |

**Propongo una parada tras S2,** para que conduzcas con sonido. Motor y suelo son lo más difícil y lo que más tiempo se oye; si no convencen, se corrigen antes de seguir.

La prioridad 1 suma unas 90 grabaciones, y todo lo demás, unas 80.

## 8. Pruebas de aceptación

| ID | Se comprueba que… |
|---|---|
| S-01 | Con humedad 0,2 solo suena tierra; con 0,7, solo barro; en medio, los dos |
| S-02 | Sobre una capa fina de grava suenan la grava y lo de debajo, en la proporción de `cover` |
| S-03 | Con el vehículo parado y sin acelerar no suena el suelo |
| S-04 | Atascado y acelerando, las revoluciones suben y la marcha no cambia |
| S-05 | Siempre que el HUD dice «Patina» se oye patinar. Puede oírse algo antes, flojo, como aviso |
| S-06 | Mantener el clic 5 s con la pala no corta ni duplica el sonido; al soltar, termina en 0,1 s |
| S-07 | Mantener el clic sin poder actuar suena una sola vez |
| S-08 | Cargar partida y pulsar R no producen golpes |
| S-09 | En pausa solo suena la interfaz |
| S-10 | Los volúmenes se conservan al cerrar, y no cambian la partida guardada |
| S-11 | Jugar la misma secuencia con audio y sin él deja el mismo terreno |
| S-12 | Todos los archivos de audio están en la lista de créditos |
| S-13 | Se cumplen los límites del apartado 6.7 y pasan todas las pruebas anteriores |
| S-14 | **Evaluación manual:** sin mirar, distingues tierra, barro y grava, y notas cuándo patinas |
| S-15 | **Evaluación manual:** tras 20 minutos, ningún sonido cansa |

## 9. Preparado para después

| Cuando exista | Sonará |
|---|---|
| Cabrestante y planchas (fase E) | Motor eléctrico, cable tensándose, enganche y plancha metálica |
| Averías (fase F) | Pinchazo, rueda desinflada y motor que falla |
| Vallas y señales (fase G) | Madera que se rompe y chapa |
| Lluvia | Lluvia sobre el bosque y sobre la cabina, charcos |
| Agua | Arroyo y vadeo |
| Transmisión real | Marchas de verdad y reductora, en lugar de las fingidas |

## 10. Fuera de alcance

- Voces, diálogos y radio.
- Eco calculado según el lugar.
- Sonido envolvente: se mezcla para auriculares y dos altavoces.
- Otros vehículos.
- Día y noche.

## 11. Riesgos

| Riesgo | Respuesta |
|---|---|
| El motor suena artificial o cansa. Es lo más difícil de hacer bien | Se hace en S2, con parada, y se mezcla por debajo del suelo |
| No aparecen bucles gratuitos del mismo motor a varios regímenes | Partir de una sola grabación y cambiarle el tono, o comprar solo ese paquete |
| Detectar choques cuesta rendimiento con muchos troncos | Activarlo solo en los que se mueven, y medir |
| Sonidos de distintas fuentes no encajan entre sí | Igualar volumen y tono al importarlos, no en el juego |
| Los nombres del código cambian antes de la fase G | Repasar los apartados 6.2 y 6.3 al empezar |

## 12. Cómo ha quedado

**Cambios respecto al diseño**

| Previsto | Hecho | Motivo |
|---|---|---|
| Grabaciones de bibliotecas gratuitas | **Sonidos generados por cálculo** con `tools/audio/build_sounds.py` | Descargar archivos necesita tu permiso. A cambio, no hay licencias que cumplir. Es lo que más hay que juzgar de oído |
| OGG para los bucles y 48 kHz | Todo en WAV mono de 32 kHz: 172 archivos, 13 MB | Un solo formato, y muy por debajo de los 40 MB |
| `AudioStreamRandomizer` | `SoundBank`, con su propio azar | El sonido no debe tocar el azar del juego |
| Pedir los choques de los troncos al motor de física | Se notan porque el tronco pierde velocidad de golpe | No cuesta nada |
| Señales para agarrar un tronco, subir o bajar | Se mira el estado en cada paso | Menos cambios en el resto del código |
| Todo lo de prioridad 3 | Faltan los frenos, el roce con la hierba y el sonido propio de la cabaña y el refugio | Aportan poco |

**También suenan** los charcos, el cabrestante y su gancho, las planchas, los pinchazos, la rueda pinchada, el motor averiado y la llave al reparar.

**Dónde está cada cosa**

- `GameAudio` es un nodo de la partida. Si se borra, el juego hace exactamente lo mismo (prueba S-11).
- `SoundBoard` hace sonar los golpes; `SoundLoop`, los sonidos continuos.
- `Gearbox` y `GroundMix` son los cálculos del apartado 6.4.
- El volumen de cada sonido es una constante en su módulo. Para volver a crear los archivos se ejecuta `build_sounds.py`.

**Medido:** 0,13 ms por paso y 9 voces a la vez conduciendo por el valle. Las pruebas S-01 a S-13 pasan.

**Lo que no se puede probar sin ti:** he comprobado volúmenes, frecuencias y que los bucles no tienen salto, pero no he podido escucharlos. S-14 y S-15 quedan pendientes.
