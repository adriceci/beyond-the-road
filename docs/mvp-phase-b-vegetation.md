# MVP, fase B — Hierba, bosque y obstáculos

**Fecha:** 30-12-2026  
**Estado:** Aprobada, en desarrollo.  
**Relacionado con:** apartados 3, 4 y 13 del [GDD](GDD.md), [dirección visual](art-direction.md) e [informe de la fase A](phase-a-report.md)

## 1. Objetivo

Que el camino atraviese un bosque y que la vegetación cuente por dónde se ha pasado. Al terminar, el jugador podrá:

1. Conducir por un camino forestal con hierba a los lados.
2. Ver sus rodadas marcadas en la hierba, también donde el suelo es firme y no se hunde.
3. Llegar a un tramo de barro y elegir: cruzarlo, repararlo o **rodearlo por el bosque**.
4. Notar la diferencia: el desvío siempre está abierto, pero es más largo y lento que el camino reparado.
5. Guardar, cerrar y encontrar las mismas rodadas y los mismos árboles.

En la fase A el campo es firme y está vacío, así que rodear el barro no cuesta nada. Ahora rodearlo seguirá siendo posible, pero será una elección.

![Prototipo desechable: solo muestra el tipo de bosque y sirve para medir. No es el aspecto final](images/phase-b-prototype.png)

## 2. Decisiones

Aprobadas.

| # | Pregunta | Decisión | Alternativa descartada |
|---|---|---|---|
| D1 | ¿Se puede rodear el barro? | **Sí, también en vehículo**. Cada tramo tiene un desvío por el bosque | — |
| D2 | ¿Se pueden derribar o cortar los árboles? | **Todavía no.** Son obstáculos fijos | Añadir ya el corte. Implica troncos que ruedan, bloquean y se guardan: es una fase propia |
| D3 | ¿La hierba vuelve a crecer? | **No.** Lo que se borra queda borrado, igual que un surco | Que crezca con el tiempo. Necesita antes un paso del tiempo en el juego |

## 3. Cómo funcionará

### 3.1 Hierba

Cada punto del terreno guarda **cuánta hierba tiene**, de 0 a 1. No se puede deducir del suelo: una rueda que pasa sobre tierra firme no la deforma, pero sí aplasta la hierba.

| Acción | Efecto en la hierba |
|---|---|
| Pasar una rueda | La reduce. Hacen falta unas 3 pasadas para borrarla; si la rueda patina, basta una |
| Excavar o nivelar | La borra |
| Depositar material | La borra si la capa supera 2 cm |
| Compactar | La reduce, como una rueda |
| Caminar | Nada |

Al principio hay hierba en la tierra seca fuera del camino. No la hay en el camino, el barro ni la grava.

La hierba es solo aspecto y memoria: **no pesa, no cambia el agarre y no se recoge**.

### 3.2 Árboles y rocas

- Dos formas de abeto y una de roca, sencillas y repetidas con distinto tamaño y giro.
- El tronco y la roca chocan con el vehículo y con el personaje. Las ramas no.
- No se puede excavar, depositar, nivelar ni compactar a menos de **0,6 m** de un tronco o una roca. Así ninguno queda flotando ni enterrado. La pantalla dice por qué.
- Las ruedas sí deforman el suelo hasta el tronco.
- La cámara se acerca si un tronco o una roca tapa el vehículo.

### 3.3 Cambios en el escenario

| Elemento | Ahora | Fase B |
|---|---|---|
| Lados del barro | Campo firme y libre | Un desvío de unos 3 m de ancho por un lado, con curvas entre árboles. Por el otro, bosque cerrado |
| Derrumbe de grava | Entre los dos tramos de barro | En el mismo sitio. Se llega por el primer desvío, sin pisar barro |
| Resto del campo | Vacío | Bosque con claros para maniobrar |

El desvío es de suelo firme: se puede recorrer cargado y sin quedarse atascado. Lo que cuesta es el tiempo y maniobrar. Como cualquier suelo, se marca con el uso, y sus rodadas se ven en la hierba.

### 3.4 Aspecto

- **El suelo sigue siendo el protagonista.** La hierba mide 10–25 cm, y menos junto al camino, para no tapar los surcos.
- Verdes apagados. El vehículo sigue siendo lo más vivo de la pantalla.
- La hierba solo se dibuja cerca y se desvanece con la distancia. Más lejos, el color del suelo la sustituye.
- Las rodadas sobre la hierba dejan ver la tierra.
- El camino y los tramos de barro deben leerse bien aunque les caiga la sombra de los árboles.

## 4. Partidas guardadas

El esquema pasa a la versión 4 y añade la hierba de cada punto. Los árboles y las rocas no se guardan: son fijos y se calculan siempre igual.

Una partida anterior se carga con su terreno intacto. Recibe hierba donde el suelo sigue siendo tierra firme y seca, y también los árboles. Si es del spike, sigue sin tener derrumbe. Si el vehículo o el personaje coinciden con un árbol, se colocan en el camino.

## 5. Coste previsto

Medido con un prototipo desechable en el mismo PC, a 1600 × 900. Cada caso se midió dos veces y por separado:

| Escena | Dibujar un frame (mediana) | Percentil 95 |
|---|---|---|
| Fase A | 1,70 ms | 2,2 ms |
| Con 192 matas/m² | 2,15 ms | 2,6 ms |
| Con 384 matas/m² | 2,59 ms | 3,1 ms |
| Con 768 matas/m² | 3,48 ms | 4,1 ms |
| Con 200 árboles, sin hierba | 1,74 ms | 2,2 ms |

**Los árboles cuestan muy poco; la hierba es lo que se paga.** Propongo 384 matas/m² y un límite de **3,5 ms**. A 60 imágenes por segundo hay 16,7 ms disponibles.

| Medida | Ahora | Límite en la fase B |
|---|---|---|
| Dibujar un frame | 1,6 ms | 3,5 ms |
| Actualizar el terreno al conducir | 4,6 ms | 5 ms, sin cambios |
| Carga inicial | 1,0 s | 1,5 s |

El segundo límite es el más ajustado: solo quedan 0,4 ms y habrá que marcar hierba también en suelo firme, que ahora se salta.

Son cifras de un PC potente. La cantidad de hierba será un valor ajustable, para poder bajarla en equipos modestos.

## 6. Etapas

Un commit por etapa, con todas las pruebas en verde.

| Etapa | Contenido | Se puede ver jugando |
|---|---|---|
| B1 | Dato de hierba, efecto de ruedas y herramientas, guardado y conversión | No |
| B2 | Hierba dibujada, con su límite de distancia | Sí |
| B3 | Árboles y rocas con colisión, cámara y zona protegida | Sí |
| B4 | Escenario: desvíos y bosque | Sí |
| B5 | Mediciones e informe | No |

## 7. Pruebas de aceptación

| ID | Se comprueba que… |
|---|---|
| B-01 | Una pasada reduce la hierba bajo las ruedas y no la de fuera, también en suelo firme |
| B-02 | Tres pasadas la borran; una sola patinando, también |
| B-03 | Excavar, nivelar y depositar más de 2 cm la borran |
| B-04 | La hierba no cambia la masa, los surcos ni el agarre |
| B-05 | La hierba coincide en los bordes entre chunks |
| B-06 | Guardar y cargar en un proceso nuevo da la misma hierba |
| B-07 | Una partida de la versión 3 se carga con la misma forma y la misma masa |
| B-08 | El vehículo y el personaje no atraviesan troncos ni rocas |
| B-09 | Ninguna herramienta modifica el suelo a menos de 0,6 m de un tronco o una roca |
| B-10 | El vehículo, vacío y con 500 kg, recorre cada desvío sin pisar barro ni chocar |
| B-11 | Cada desvío tarda al menos el doble que el mismo tramo de camino reparado |
| B-12 | Los árboles salen siempre en el mismo sitio y ninguno está en el camino, el barro o la grava |
| B-13 | Se cumplen los tres límites del apartado 5 |
| B-14 | Todas las pruebas de la fase A siguen pasando |
| B-15 | **Evaluación manual del juego:** elegir entre cruzar, reparar o rodear tiene sentido, y el bosque no resulta agobiante al conducir |
| B-16 | **Evaluación manual del aspecto:** las rodadas se leen bien en la hierba y el camino se distingue en sombra |

## 8. Fuera de esta fase

- Cortar, derribar o arrastrar árboles, ramas y troncos. También vallas y señales.
- Cabrestante y planchas de tracción.
- Que la hierba crezca o frene al vehículo.
- Un escenario más grande, con rutas alternativas largas.
- Contornos, clima y modelos definitivos (fase F).

## 9. Riesgos

| Riesgo | Respuesta |
|---|---|
| La hierba tapa los surcos | Hierba baja, y más baja junto al camino. Comparar capturas con y sin ella |
| Marcar hierba en suelo firme encarece las ruedas | Medir al final de B1, no solo en B5. Si no cabe, marcarla con menos frecuencia |
| El desvío es tan cómodo que nadie repara | Ajustar su longitud y sus curvas con B-11 y en la evaluación manual. Reparar compensa más cuantas más veces se pasa |
| El bosque hace incómoda la cámara | Claros junto al camino, desvíos de 3 m y cámara que se acerca. Se comprueba al final de B3 |
| El escenario se queda pequeño | Aceptado: sirve para probar los sistemas. La primera región real será mayor |
