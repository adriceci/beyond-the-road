# MVP, fase C — Talar y despejar

**Fecha:** 30-12-2026  
**Estado:** Aprobada y terminada. Resultados en el [informe](phase-c-report.md).  
**Relacionado con:** apartados 6, 11 y 13 del [GDD](GDD.md), [ADR-0008](decisions/ADR-0008-vegetation.md) e [informe de la fase B](phase-b-report.md)

## 1. Objetivo

Que el bosque deje de ser un decorado fijo y el jugador pueda abrirse paso. Al terminar podrá:

1. Talar un árbol, verlo caer y cortar el tronco en trozos.
2. Apartar los trozos a mano o empujarlos con el vehículo.
3. Romper una roca y apartar sus piedras.
4. Abrir un atajo propio donde el bosque estaba cerrado.
5. Guardar, cerrar y encontrar cada tocón y cada trozo donde los dejó.

El barro se podrá seguir rodeando en vehículo por los desvíos actuales, sin talar nada.

## 2. Decisiones

Aprobadas las cuatro propuestas.

| # | Pregunta | Propuesta | Alternativa |
|---|---|---|---|
| D1 | ¿Qué se hace con la madera? | **Solo se aparta.** Los trozos se arrastran o se empujan, pero no se guardan en la mochila ni en el vehículo | Que sea un recurso para cargar y usar, por ejemplo para cubrir el barro con troncos. Es un sistema propio, para más adelante |
| D2 | ¿Qué pasa con las rocas? | **Se rompen con un pico y dejan piedras pequeñas**, que se llevan a mano o se pican otra vez para sacar grava. Es lento: unos 15 s por roca | Que sigan fijas en esta fase |
| D3 | ¿Puede hacer daño un árbol al caer? | **No.** Empuja al personaje y al vehículo, sin heridas ni averías | Añadir daños. El GDD deja los accidentes sin decidir, y las averías del vehículo son otra fase |
| D4 | ¿Gasta algo la motosierra? | **No.** Solo cuesta tiempo | Combustible. Tiene sentido cuando haya garaje y preparación del viaje |

## 3. Cómo funcionará

### 3.1 Talar

La motosierra es la herramienta 5. Se apunta a un tronco y se mantiene el clic.

| Paso | Tiempo | Resultado |
|---|---|---|
| Cortar un árbol en pie | 3 s | Cae hacia el lado contrario al jugador. El tocón queda a la altura de la línea, entre 15 cm y 1,6 m |
| Rebajar un tocón | 1,5 s | Se corta por la línea, hasta un mínimo de 15 cm |
| Cortar un tronco caído | 1,5 s por corte | Se parte justo por la línea. La copa se conserva si el corte queda por debajo de ella |

- El árbol cae con física real y puede empujar cosas o quedar cruzado en el camino.
- **Si otros árboles lo sujetan**, se puede volver a cortar hasta que baje.
- La dirección se corrige un poco para buscar un hueco. En una prueba en este bosque, 4 de 18 árboles quedaron apoyados en otros.
- **El tocón se queda hasta que se saca.** El vehículo pasa por encima si mide 30 cm o menos; uno más alto corta el paso. En ambos casos, no se puede trabajar el suelo a su alrededor.
- **Se saca con la pala** en 4 s si queda como mucho un 10 % de la altura del árbol, unos 40 o 50 cm según el abeto. Uno más alto hay que rebajarlo antes. Al soltar el clic se queda a medio sacar, y al salir deja un trozo que se puede arrastrar. Añadido durante la fase D.

### 3.2 Apartar

- Con la tecla **X** se agarra el trozo más cercano y se arrastra andando despacio. Con X otra vez se suelta.
- **Se empujan andando contra ellos**, si están tumbados. La fuerza va hacia donde anda el personaje y se aplica donde los toca: por el centro avanzan, por un extremo giran y en oblicuo salen en oblicuo.
- **De costado ruedan:** se puede con un 10 % más, hasta 121 kg, y se va más deprisa que arrastrando. De punta resbalan, más despacio y hasta 110 kg.
- Lo que está de pie sobre el corte no se empuja: hay que cogerlo con X.
- Se arrastran hasta 110 kg. Un tronco entero no se puede: hay que cortarlo. Antes de cortar, la pantalla dice cuánto pesará cada trozo.
- El vehículo puede empujar los trozos.

### 3.3 Las ruedas y los troncos

Ahora las ruedas solo detectan el terreno: un tronco fino en el suelo se atraviesa como si no existiera. Habrá que hacer que lo pisen. Con un prototipo, a fondo y contra un tronco entero de 5 m:

| Grosor del tronco | Tumbado de través | En diagonal |
|---|---|---|
| 24 cm | Pasa, casi sin notarlo | Pasa |
| 30 cm | Pasa con una sacudida | Pasa frenando |
| 40 cm | Pasa a la mitad de velocidad, con una sacudida fuerte | **Se queda parado** |

Los árboles del bosque miden entre 24 y 40 cm de grosor, así que un tronco cruzado será un problema real, pero no siempre un muro. Mientras una rueda pisa un tronco, no deforma el suelo.

### 3.4 Romper rocas

El pico es la herramienta 6. Cada golpe abre un hueco en el punto señalado. Lo arrancado salta alrededor como piedras de 20 a 40 kg. Al terminar, la roca desaparece y todas sus piedras se quedan: suman exactamente la masa que tenía.

**Una piedra pequeña se lleva a mano.** Las manos son el hueco 7. Un clic coge la piedra señalada y otro la deja en el círculo, siempre que quepa. Se anda más despacio cuanto más pesa y no se puede correr, saltar ni cambiar de herramienta. Si se guarda la partida con una en las manos, al cargarla está donde se cogió.

**La grava sale de picar una piedra pequeña**, con un clic aparte. Las de una roca se pueden picar cuando la roca se ha acabado. Una roca da entre 200 y 600 kg, y un tramo de barro necesita unos 460.

Solo hay 9 rocas en el escenario: ayudan, pero no sustituyen al derrumbe.

### 3.5 Lo que se pisa se hunde

Una piedra pequeña o un tronco tumbado se hunden en el suelo cuando el vehículo les pasa por encima. La tierra que ocupaban se aparta alrededor, sin crear ni perder masa.

- **Más peso, más hondo:** cuenta el vehículo con su carga. También se hunden más en suelo blando que en firme.
- **No es de golpe:** hacen falta varias pasadas para llegar a su hondura, sobre todo en un tronco.
- **Las rocas grandes no se hunden.** Siguen cerrando el paso y hay que picarlas o rodearlas.

### 3.6 Marca de la zona de acción

Cada herramienta enseña antes dónde va a actuar, y actúa exactamente ahí. Verde si se puede, rojo si no.

| Herramienta | Marca |
|---|---|
| Pala, relleno, compactador y rastrillo | Círculo en el suelo |
| Pico | Círculo pequeño sobre la roca, del tamaño del hueco |
| Motosierra | Línea que cruza el tronco por donde se cortará |

**Se trabaja mientras se mantiene el clic.** Al soltarlo, el trabajo se queda donde estaba:

| Herramienta | Al soltar a medias |
|---|---|
| Motosierra | Queda una ranura y la línea muestra en naranja lo ya cortado. Volviendo a esa línea se sigue por donde iba. Nada cae hasta completar el corte |
| Pico | Queda un hueco más pequeño |
| Pala y relleno | Se mueve solo la parte de la carga ya trabajada |
| Compactador y rastrillo | Hacen solo parte del efecto |

Tras completar un corte o romper una roca hace falta otro clic, para no empezar sin querer con el tocón.

### 3.7 Trabajar el suelo cerca de un tronco

No se puede excavar, depositar, nivelar ni compactar debajo de un tronco o un trozo suelto. Primero hay que apartarlo. La pantalla dice por qué, como con los árboles.

### 3.8 Cambios en el escenario

- **Atajo posible:** al lado de cada tramo de barro hay una fila de árboles que cierra el paso. Talando dos o tres se abre un camino más corto que el desvío.
- **Un tronco grande cruzado** al final del camino, después del segundo tramo. Es demasiado grueso para pasarlo y sirve para aprender a despejar.

Los dos desvíos y el derrumbe no cambian.

## 4. Partidas guardadas

El esquema pasa a la versión 5, y a la 6 tras la primera evaluación, para guardar la altura de cada corte y los golpes a las rocas. La versión 7 añade los cortes a medias. Se guardan solo los cambios: qué árboles y rocas faltan, y la posición de cada tronco y trozo. Los árboles se identifican por su posición, no por su número, para que un ajuste futuro del bosque no confunda uno con otro.

Una partida anterior se carga igual que ahora, con todos los árboles en pie.

## 5. Coste previsto

Coste de la física en cada paso, medido sin dibujar nada en el mismo PC:

| Situación | Coste por paso |
|---|---|
| 25 trozos cayendo a la vez | 0,16 ms |
| 25 trozos en reposo | Inapreciable |
| 75 trozos amontonados | 1,65 ms al caer, 0,37 ms después |

Hay 16,7 ms por paso, así que no es un problema para este escenario.

| Medida | Fase B | Límite en la fase C |
|---|---|---|
| Dibujar un frame | 2,8 ms | 3,5 ms, sin cambios |
| Actualizar el terreno al conducir | 4,5 ms en la tabla del informe; hasta 6,2 ms otro día, con el PC más lento | 5 ms, sin cambios |
| Carga inicial | 1,2 s | 1,5 s, sin cambios |

**El segundo límite ya está al borde.** Por eso la fase empieza por aligerar ese cálculo, antes de añadir nada.

## 6. Etapas

Un commit por etapa, con todas las pruebas en verde.

| Etapa | Contenido | Se puede ver jugando |
|---|---|---|
| C1 | Aligerar la actualización del terreno. Ruedas que pisan troncos | Apenas |
| C2 | Motosierra: talar, caída y tocón | Sí |
| C3 | Cortar en trozos, arrastrar y empujar | Sí |
| C4 | Pico y rocas que dan piedras | Sí |
| C5 | Guardado y tronco cruzado en el escenario | Sí |
| C6 | Mediciones e informe | No |

## 7. Pruebas de aceptación

| ID | Se comprueba que… |
|---|---|
| C-01 | Un árbol talado deja de bloquear en pie y deja un tocón que el vehículo supera |
| C-02 | Todos los árboles del escenario, talados de uno en uno, quedan quietos en 6 s como máximo |
| C-03 | Un árbol apoyado en otro se puede volver a cortar hasta que llega al suelo |
| C-04 | Al cortar un tronco, los trozos suman la misma longitud y la misma masa |
| C-05 | Un trozo se puede arrastrar; un tronco entero, no |
| C-06 | Un tronco o un trozo en reposo no rueda solo ni atraviesa el suelo |
| C-07 | Las ruedas pisan los troncos y no deforman el suelo mientras tanto |
| C-08 | Una roca rota deja en piedras exactamente su masa |
| C-09 | Ninguna herramienta modifica el suelo bajo un tronco o un trozo |
| C-10 | Talando una fila de cierre, el vehículo pasa sin pisar barro |
| C-11 | Los dos desvíos siguen abiertos sin talar nada |
| C-12 | Guardar y cargar en un proceso nuevo da los mismos tocones, troncos y trozos |
| C-13 | Una partida de la versión 4 se carga con el mismo terreno y todos los árboles |
| C-14 | Se cumplen los tres límites del apartado 5 |
| C-15 | Todas las pruebas de las fases A y B siguen pasando |
| C-18 | Un árbol, un tocón y un tronco caído se cortan por la línea que se ve |
| C-19 | Una roca pierde material en el punto golpeado y en ningún otro |
| C-20 | Al soltar el clic, cada herramienta se para donde está, y el corte se puede continuar |
| C-16 | **Evaluación manual del juego:** talar y apartar resulta claro, y abrir un atajo compensa a veces, no siempre |
| C-17 | **Evaluación manual del aspecto:** la caída resulta creíble y se distinguen tocones, troncos y trozos entre la hierba |

## 8. Fuera de esta fase

- Cabrestante, planchas de tracción y arrancar tocones.
- Vallas y señales. Tendrán sentido cuando haya asentamientos y una ruta más larga.
- Usar la madera, plantar árboles o que vuelvan a crecer.
- Que el vehículo derribe árboles en pie.
- Daños al personaje o al vehículo, y sonido.

## 9. Riesgos

| Riesgo | Respuesta |
|---|---|
| Un árbol queda enganchado o no deja de moverse. En la prueba, 4 de 18 seguían moviéndose a los 10 s | Buscar hueco al caer, volver a cortar y frenar la física. C-02 lo comprueba con los 180 abetos |
| Los troncos ruedan solos. Un trozo de prueba no llegó a quedarse quieto en el camino | Más resistencia a rodar, y C-06 |
| El atajo es tan rápido que nadie repara ni rodea | Comparar los tres tiempos en C5, contando el de talar. Si hace falta, cierres más anchos |
| Un trozo cae encima del vehículo o lo deja encajado | Siempre se puede cortar, y R devuelve el vehículo al inicio |
| Seis herramientas complican los controles | Mostrar el nombre de la elegida, como ahora, y preguntarlo en la evaluación |
