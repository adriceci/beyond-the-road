# MVP, fase D — Primera expedición

**Fecha:** 30-12-2026  
**Estado:** Aprobada. Etapas D1 a D6 hechas; ver el [informe](phase-d-report.md).  
**Relacionado con:** apartados 4, 9.4, 15 y 18.1 del [GDD](GDD.md), [HUD](hud.md) e [informe de la fase C](phase-c-report.md)

## 1. Objetivo

Que haya un sitio al que ir y un motivo para hacerlo. Hasta ahora todo ocurre en una zona de prueba de 48 m. Al terminar, el jugador podrá:

1. Aceptar un encargo en una cabaña.
2. Cargar el vehículo y recorrer un camino forestal hasta un refugio.
3. Decidir cómo superar cada obstáculo: reparar, rodear, talar o arriesgarse.
4. Entregar la carga, entera o en parte, y cobrar por ella.
5. Volver por el mismo camino y encontrarlo tal como lo dejó.

Es la primera versión de la expedición de 15–20 minutos que el GDD pide para el MVP.

## 2. Decisiones

| # | Pregunta | Propuesta | Alternativa |
|---|---|---|---|
| D1 | ¿Qué toca ahora? | **La expedición.** Es lo que dirá si el juego divierte, y lo que falta después se diseña mejor con un camino real | Empezar por la recuperación (cabrestante y planchas) o por las averías del vehículo |
| D2 | ¿Cómo de grande es el mundo? | **80 × 320 m, cargado entero** con una pantalla de carga. Unas 11 veces la superficie actual | Un mundo mayor, que cargue y descargue zonas al avanzar. Es mucho más trabajo y hoy no hace falta |
| D3 | ¿Qué encargos hay? | **Tres seguidos**, uno de cada tipo del GDD: llegar al refugio, llevar suministros y llevar grava | Solo el de suministros |
| D4 | ¿Para qué sirve el dinero? | **De momento solo se gana y se guarda.** Las herramientas se comprarán en la fase siguiente, con el garaje. Aquí están todas desde el principio | Añadir ya una tienda de herramientas. La fase crece bastante |
| D5 | ¿Qué pasa si el vehículo se atasca sin remedio? | **R lo devuelve a la cabaña** con su carga, como ahora, y sin coste. Desde la fase E, en el valle se paga | Cobrar por el rescate |
| D6 | ¿Qué pasa con la zona actual y su partida? | **Se conservan aparte.** El juego arranca en la región nueva, con su propia partida guardada. La zona actual sigue siendo el banco de pruebas | Sustituirla. Obligaría a rehacer casi todas las pruebas automáticas |

## 3. Cómo funcionará

### 3.1 La región

Un valle estrecho entre laderas, con la cabaña abajo y el refugio arriba. Un camino con curvas los une.

| Tramo | Qué se encuentra | Formas de superarlo |
|---|---|---|
| 1. Salida | Camino firme, para coger soltura | — |
| 2. Barro corto | Un charco con un desvío cerca. El desvío es corto pero técnico: piedras a los lados, un tronco fino y baches | Pasar, rodear o reparar |
| 3. Derrumbe | Grava suelta en el camino. Es la fuente de material | Cruzarlo o despejarlo; cargar grava |
| 4. Árbol caído | Un tronco cruzado y bosque cerrado a los lados | Cortarlo o abrir paso talando |
| 5. Barro largo | El peor tramo, con charcos a los lados. El desvío es largo y pesado: una vaguada húmeda, una loma empinada y más piedras | Reparar, rodear, o intentarlo con poca carga |
| 6. Subida final | Cuesta con piedras y tierra blanda | Elegir trazada o allanarla |

- **Piedras pequeñas por todo el camino**, unas 300, menos en el barro y el derrumbe. Hay pocas y menudas a la salida, y más y mayores hacia el refugio. No cierran el paso: sacuden el vehículo y lo frenan, y se hunden al pisarlas. Se apartan a mano, y el pico las convierte en grava.
- **Siempre se puede llegar sin reparar nada**, aunque sea más lento. Así nadie se queda bloqueado.
- El camino ya no es una recta. El generador actual solo sabe hacer rectas, y esa es la parte nueva más delicada.
- Los bordes se cierran con laderas y bosque denso, no con un muro invisible a la vista.

### 3.2 La cabaña y el refugio

Dos construcciones sencillas, solo por fuera. Cada una tiene un tablón de encargos o de entrega y una zona para el vehículo. No se entra en ellas.

- La zona está pintada en el suelo. La de la cabaña es también el punto de salida.
- Un encargo se termina a pie, en el tablón del refugio y con el vehículo dentro de la zona.
- No se puede cavar ni depositar dentro de las construcciones.
- La hierba de los dos claros está pisada, para que se vean el tablón y la zona.

### 3.3 Los encargos

Se aceptan a pie, en el tablón de la cabaña:

| Encargo | Objetivo | Lo interesante |
|---|---|---|
| 1. Reconocer el camino | Llegar al refugio | Se descubre la ruta sin presión, con el vehículo vacío |
| 2. Suministros | Llevar 300 kg en cajas | Quedan 200 kg libres en el vehículo: ¿se usan para llevar grava y reparar? |
| 3. Grava para el refugio | Entregar 500 kg de grava | La grava entregada se cobra; la que se gaste en el camino, no |

- **Entrega parcial.** Se cobra lo que llegue, en proporción. Al entregar menos, la pantalla dice cuánto falta y deja elegir entre cobrar ya o volver a por más.
- **Las cajas son carga normal:** pesan, ocupan sitio y se ven en el vehículo. No se pueden echar al suelo ni gastar, así que no se pierden.
- **La grava puede salir de cualquier sitio:** del derrumbe o de picar piedras. El juego mira lo que se entrega, no de dónde viene.
- **Se pueden llevar varios a la vez**, en cualquier orden, y completarlos juntos. Lo pidió el usuario al probar D5; antes iban de uno en uno. Por eso el orden de la tabla es solo una sugerencia.
- El de grava se puede repetir después de cobrarlo.
- **El tablón muestra una hoja de pedido clavada por contrato.** Al elegir una se amplía, con sus puntos como lista de comprobación, y al aceptarla se arranca: queda la tira de papel bajo la chincheta.
- **Con Tab se abre el portafolios**, con las hojas aceptadas. Al elegir una se ve su lista y su progreso. Los contratos se devuelven desde ahí, junto al tablón de la cabaña.
- Un encargo se puede abandonar en la cabaña. No tiene penalización ni límite de tiempo. Las cajas se devuelven, y si ya se había entregado algo, se cobra esa parte.
- Las cajas se cargan al aceptar: el vehículo tiene que estar en la zona y con 300 kg libres.
- Solo cuenta lo que lleva el vehículo, no la mochila.

### 3.4 Lo que se ve en pantalla

Sigue la regla del [HUD](hud.md): solo lo que sirve para decidir.

- **El destino y su distancia**, con la tecla para ver los contratos. Los nombres de los encargos no se muestran: están en el portafolios.
- **Una marca en el borde de la pantalla** hacia el destino, que desaparece al mirarlo de cerca.
- El dinero disponible se ve en todo momento, arriba a la derecha. Lo pidió el usuario al probar D5.
- Sin minimapa: el camino tiene que leerse en el propio terreno.

### 3.5 Medidas del camino (D1 y D2)

Con el vehículo conducido por el programa, a fondo en las cuestas:

| Cuesta | Vacío | Con 500 kg, camino firme | Con 500 kg, tierra blanda |
|---|---|---|---|
| 15 % | Sube | Sube | Se atasca |
| 25 % | Sube | Sube justo | Se atasca |
| 35 % | Sube | No sube | No sube |

Por eso el camino no pasa del 18 % en ningún punto. La loma del desvío largo es más empinada, pero corta.

| Recorrido, sin contar el tronco | Tiempo |
|---|---|
| De la salida al final, por los desvíos, vacío | Unos 80 s |
| Lo mismo con 500 kg | Unos 90 s |

**El barro largo pide decidir:** vacío o con 200 kg se cruza una vez, y la siguiente ya no. Con 300 kg o más, no se cruza. Reparado con unos 800 kg de grava aguanta seis pasadas con cualquier carga; con 600 kg, tres o más.

**Los desvíos también cuestan.** Al principio se pasaban sin mirar, así que rodear siempre compensaba:

| Forma de conducir | Desvío corto | Desvío largo |
|---|---|---|
| Por el centro y deprisa | Se atasca en las piedras | Se atasca en las piedras |
| Con cuidado, vacío | Unos 15 s | Unos 40 s |
| Con cuidado, con 500 kg | Unos 17 s | Unos 55 s |

- La vaguada está justo por debajo del límite: con algo más de agua, 500 kg se atascan. Con las pasadas no empeora, sino que se va asentando.
- Las piedras se pueden romper, el tronco cortar y la vaguada rellenar.

Los bordes se cierran con laderas. Como a pie se podían trepar, arriba hay además unas paredes que no se ven.

## 4. Partidas guardadas

La región tiene su propio archivo. **La partida actual no se toca ni se sobrescribe**, y se sigue abriendo en la zona de pruebas.

Se añaden el encargo activo, lo entregado, los encargos hechos y el dinero. El esquema pasa a la versión 8, a la 9 con el dinero, a la 10 con varios encargos a la vez y a la 11 con las piedras pequeñas.

## 5. Coste previsto

Medido hoy con el código actual, agrandando la zona de prueba. El PC estaba ocupado con varios juegos, así que los tiempos son más altos de lo normal; lo útil es comparar filas.

| Tamaño | Carga inicial | Dibujar un frame | Memoria | Guardar | Partida |
|---|---|---|---|---|---|
| 48 × 48 m (actual) | 1,5 s | 7,1 ms | 75 MB | 43 ms | 0,7 MB |
| 80 × 160 m | 7,4 s | 9,2 ms | 179 MB | 210 ms | 3,4 MB |
| **80 × 320 m** | **12,6 s** | **8,7 ms** | **306 MB** | **434 ms** | **6,5 MB** |

- **Dibujar y la memoria no son un problema.** Por eso basta con cargarlo todo.
- **La carga es larga.** Necesita una pantalla con avance y aligerar el cálculo inicial.
- **Guardar detendría el juego casi medio segundo.** Copiar los datos cuesta 2 ms; el resto es comprimir y escribir, y puede ir en segundo plano.

| Medida, con el PC libre | Límite en la fase D |
|---|---|
| Dibujar un frame, vehículo parado | 4,5 ms |
| Actualizar el terreno al conducir | 5 ms, sin cambios |
| Carga inicial | 8 s, con avance visible |
| Tirón al guardar | 20 ms |

**Medido tras D3**, en el valle y con el PC libre:

| Medida | Antes | Ahora |
|---|---|---|
| Empezar a jugar | 7,2 s con la ventana parada | 6,4 s con avance |
| Peor frame mientras se guarda, conduciendo | 446 ms | 16 ms |
| Cargar una partida | 6,4 s con la ventana parada | 1,8 s con avance |

El suelo sin tocar repite los mismos valores en miles de muestras. Ahora se calculan una vez y se copian; eso es casi todo lo que se gana al cargar.

**Tras D5** se juegan los tres encargos. Se cobran 150, 400 y 450 €: son valores de prueba, porque el dinero todavía no se gasta.

## 6. Etapas

Un commit por etapa, con todas las pruebas en verde.

| Etapa | Contenido | Se puede ver jugando |
|---|---|---|
| D1 | Camino con curvas, laderas y pendientes en el generador | Sí |
| D2 | La región completa, con sus seis tramos y su bosque | Sí |
| D3 | Pantalla de carga y guardado sin tirones | Sí |
| D4 | Cabaña, refugio y encargos | Sí |
| D5 | Carga de suministros, entrega parcial y cobro | Sí |
| D6 | Mediciones, ajuste de los tramos e informe | Apenas |

**Propongo una parada tras D2**, para que recorras el camino antes de añadir los encargos. Cambiar la ruta entonces es barato; después, no.

## 7. Pruebas de aceptación

| ID | Se comprueba que… |
|---|---|
| D-01 | El vehículo, conducido por el programa, llega al refugio y vuelve usando solo los desvíos |
| D-02 | Lo mismo con 500 kg de carga |
| D-03 | Ningún punto del camino ni de los desvíos queda tapado por un árbol o una roca, salvo las piedras puestas a mano |
| D-04 | No se puede salir de la región ni caer por el borde |
| D-05 | Los trozos de terreno vecinos encajan sin escalones, también en las curvas |
| D-06 | Cada encargo se acepta, se cumple y se cobra una sola vez, también con varios en curso |
| D-07 | Una entrega parcial cobra exactamente su parte, y la masa total se conserva |
| D-08 | Las cajas no se pueden depositar, volcar ni perder |
| D-09 | Guardar y cargar en un proceso nuevo conserva encargo, dinero, carga y terreno |
| D-10 | Jugar en la región no cambia la partida de la zona de pruebas, y al revés |
| D-11 | Si el guardado en segundo plano se interrumpe, queda la partida anterior |
| D-12 | Se cumplen los límites del apartado 5 |
| D-13 | Todas las pruebas anteriores siguen pasando |
| D-14 | **Evaluación manual del juego:** los tres encargos seguidos duran entre 15 y 20 minutos, y en algún momento dudas entre dos opciones |
| D-15 | **Evaluación manual del aspecto:** el camino se sigue sin mapa y se distinguen la cabaña y el refugio |

## 8. Fuera de esta fase

- Cabrestante y planchas de tracción.
- Averías, combustible y neumáticos.
- Tienda, mejoras del vehículo y desbloquear o recolocar herramientas.
- Mapa, brújula y minimapa.
- Vallas y señales que se rompan, sonido, lluvia y ciclo de día y noche.
- Otras personas o vehículos.

## 9. Riesgos

| Riesgo | Respuesta |
|---|---|
| El camino resulta aburrido o demasiado largo | La parada tras D2, y los tramos se ajustan con datos, sin tocar código |
| El vehículo no sube las cuestas cargado. Solo se ha probado en pendientes suaves | Medir hasta dónde sube antes de diseñar la región, al empezar D1 |
| Talar es tan barato que nadie repara. Ya se vio en la fase C | Bosque más ancho junto a los tramos de barro |
| Las curvas dejan escalones entre trozos de terreno | D-05 lo revisa en toda la región |
| El terreno cambia mientras se guarda en segundo plano | Guardar sobre una copia, no sobre los datos vivos |
| Solo se ha medido en un PC potente | Repetir las medidas en otro equipo sigue pendiente, y con un mundo mayor importa más |

## 10. Qué vendría después

Orden orientativo para completar el MVP. Cada fase tendrá su propia propuesta.

| Fase | Contenido |
|---|---|
| E | Garaje: gastar el dinero en herramientas y elegir en qué hueco va cada una. Cabrestante y planchas |
| F | Averías y reparación del vehículo |
| G | Sonido, vallas y señales, y cierre del MVP |
