# MVP, fase A — Grava y capas de materiales

**Fecha:** 30-12-2026  
**Estado:** Terminada, pendiente de evaluación manual. Resultados en el [informe](phase-a-report.md).  
**Relacionado con:** apartados 7 a 10 del [GDD](GDD.md), [ADR-0002](decisions/ADR-0002-material-unit.md) y [dirección visual](art-direction.md)

## 1. Objetivo

Que reparar un camino con grava sea una decisión que merezca la pena. Al terminar, el jugador podrá:

1. Atascarse o hundirse en un tramo de barro.
2. Ir a un derrumbe de grava, cargarla y volver.
3. Extenderla sobre el barro y compactarla.
4. Pasar con el vehículo y notar que el camino aguanta.
5. Guardar, cerrar y encontrarlo igual.

Ahora solo existe la tierra, y el barro es tierra muy húmeda. Rellenar con el mismo material que se hunde es un arreglo temporal.

## 2. Decisiones aprobadas

| # | Pregunta | Decisión |
|---|---|---|
| D1 | ¿Se puede volcar la carga del vehículo directamente al suelo? | **Sí, 100 kg por pulsación.** Una reparación pequeña necesita unos 450 kg: 23 paladas si todo pasa por la pala |
| D2 | ¿Una palada puede sacar dos materiales mezclados? | **No.** Saca solo el de arriba, aunque la palada sea más pequeña. Mezclar obligaría a separar o a crear materiales nuevos |
| D3 | ¿La grava del derrumbe se acaba? | **Sí, pero con mucha cantidad.** Una fuente infinita rompería la regla de que el material no aparece de la nada |

## 3. Cómo funcionará el suelo

### 3.1 Capas

Cada punto del terreno será una pila de **hasta 4 capas** sobre la roca. Cada capa tiene su material, masa, compactación y humedad.

```text
        grava suelta        ← recién depositada
        grava compactada
        tierra húmeda       ← el barro original
        roca                ← no se modifica
```

La humedad pasa a ser de cada capa. Así, la grava seca puede estar encima de barro mojado.

### 3.2 Materiales

Valores de partida, que se ajustarán jugando:

| Propiedad | Tierra (actual) | Grava |
|---|---|---|
| Densidad suelta / compactada | 1200 / 1800 kg/m³ | 1500 / 1900 kg/m³ |
| Presión máxima que aguanta, en seco | 100 kPa | 250 kPa |
| Resistencia que pierde con el agua | 70 % | 10 % |
| Se desplaza a los lados al mojarse | Sí | No |
| Fricción con el neumático, en seco | 0,75 | 0,70 |
| Fricción con humedad 0,7 | 0,53 | 0,67 |

### 3.3 La grava reparte el peso

Es la regla central de la fase. Cuanto más gruesa es la capa de arriba, más se reparte el peso antes de llegar al barro:

```text
presión a una profundidad z = presión del neumático × (0,25 / (0,25 + z))²
```

0,25 m es el lado de la huella del neumático. Con el vehículo actual:

| Grava compactada | Presión en el barro, vacío | Presión en el barro, con 500 kg |
|---|---|---|
| Sin grava | 43 kPa | 63 kPa |
| 5 cm | 30 kPa | 44 kPa |
| 10 cm | 22 kPa | 32 kPa |
| 15 cm | 17 kPa | 25 kPa |
| 20 cm | 13 kPa | 19 kPa |

El barro del escenario empieza aguantando unos 15 kPa. Por tanto, 5 cm ayudan algo, 10–15 cm reducen mucho el hundimiento y 20 cm lo evitan con el vehículo vacío.

La grava suelta reparte la mitad que la compactada: **compactar seguirá importando**.

### 3.4 Operaciones

| Operación | Comportamiento con capas |
|---|---|
| Excavar | Saca el material de la superficie en el centro del círculo. Si hay menos de una palada, saca lo que haya |
| Depositar | Añade una capa suelta, o aumenta la de arriba si es del mismo material y también está suelta |
| Nivelar | Mueve solo la capa de arriba. No arrastra barro sobre la grava |
| Compactar | Afecta más a las capas de arriba que a las profundas |
| Rueda | Comprime todas las capas según la presión que llega a cada una. Solo desplaza la de arriba |

Si hiciera falta una quinta capa, se unen las dos capas más próximas del mismo material. **La masa de cada material se conserva siempre por separado.**

### 3.5 Vehículo

- El agarre depende del material de la superficie.
- La resistencia al avance depende de la capa que peor aguante el peso que le llega.
- Una capa de menos de 2 cm deja notar la de debajo, y también deja ver su color.

## 4. Qué verá el jugador

| Elemento | Cambio |
|---|---|
| Derrumbe de grava | Ladera desprendida junto al camino, lejos del barro. Es un lugar natural, no una explotación |
| Mochila, pala y vehículo | Pueden llevar tierra y grava. La pala solo lleva un material a la vez |
| **Q** | Elige qué material depositar |
| **T**, junto al vehículo | Vuelca detrás 100 kg del material elegido |
| Carga visible | La tierra o la grava se ve en la pala y en la caja del vehículo, con su color y según la cantidad |
| Pantalla | Solo muestra los materiales que llevas y cuál está elegido |
| Observador | Muestra las capas del punto señalado, con su grosor |
| Cuadrícula y datos del motor | Pasan a verse solo en modo observador, para que el suelo sea lo que destaque |

### Aspecto

Cada material debe reconocerse por color **y** por forma, y mostrar su estado real:

| Material | Suelto | Compactado | Mojado |
|---|---|---|---|
| Tierra | Ocre anaranjado, mate, con terrones | Ocre más oscuro y liso | Pasa poco a poco a barro |
| Barro | Marrón oscuro, irregular y mate, sin terrones | Marrón oscuro, liso y con brillo | Es su estado normal |
| Grava | Gris azulado claro, con piedras angulosas en relieve | Mismo color, con las piedras hundidas y planas | Más oscura |
| Roca | — | Gris cálido, cuando se excava todo el suelo | — |

- **La claridad también cambia,** no solo el tono: la grava es la más clara y el barro el más oscuro. Así se distinguen con poca luz o si no se perciben bien los colores.
- **Piedras y terrones** aparecen donde hay al menos 1 cm de grava suelta o de tierra suelta con humedad inferior a 0,5. Desaparecen al compactar o al pasar las ruedas. Así se ve qué falta por compactar.
- **Sol bajo y cielo nuevo.** Las sombras largas marcan los surcos, y el terreno en sombra se sigue leyendo.
- **Colores naturales.** El tono más vivo de la pantalla es el del vehículo.

Las piedras son solo un dibujo: no pesan, no chocan y no cuentan como material. Miden menos de 4 cm para que la forma visible siga siendo la real. No se guardan: su posición se calcula a partir del terreno y es siempre la misma.

## 5. Partidas guardadas

El esquema pasa a la versión 3. Las partidas actuales se convierten al cargarlas: la parte firme y la suelta pasan a ser dos capas de tierra.

Una partida antigua conservará su terreno y, por tanto, **no tendrá el derrumbe de grava**. Para verlo hay que empezar sin cargar.

## 6. Coste previsto

Medido con un prototipo desechable, en el mismo PC que el spike:

| | Ahora | Con 4 capas |
|---|---|---|
| Leer y escribir 400 puntos | 0,8 ms | 0,7 ms con 1 capa usada, 1,2 ms con 2, 2,2 ms con 4 |
| Memoria por chunk | 0,57 MB | 1,40 MB |

Actualizar el terreno al conducir cuesta ahora 3,4 ms de mediana. El objetivo sigue siendo **5 ms**, y se medirá sobre grava reparada, que es el caso con más capas. Ese tiempo incluye recolocar las piedras de la zona modificada. Si no se cumple, se optimizará antes de cerrar la fase.

Dibujar un frame cuesta ahora 0,5 ms de mediana. El límite para la fase A es de **2 ms** en el mismo PC, para dejar margen a la hierba y al bosque de la fase B.

## 7. Etapas

Un commit por etapa, con todas las pruebas en verde.

| Etapa | Contenido | Se puede ver jugando |
|---|---|---|
| A1 | Datos por capas, conversión de partidas. Todo se comporta como ahora | No |
| A2 | Grava, su color y las operaciones de la pala, el rastrillo y el compactador | Solo en modo observador |
| A3 | Reparto del peso, hundimiento y agarre | Sí |
| A4 | Derrumbe de grava, elección de material, volcado y carga visible | Sí |
| A5 | Aspecto de cada estado, piedras y terrones, luz, cielo y pantalla más limpia | Sí |
| A6 | Mediciones e informe | No |

## 8. Pruebas de aceptación

| ID | Se comprueba que… |
|---|---|
| A-01 | 2000 operaciones al azar con dos materiales conservan la masa **de cada uno** (tolerancia: 0,000001 kg) |
| A-02 | Nunca hay más de 4 capas, y unirlas no cambia la masa de ningún material |
| A-03 | Con solo tierra, los surcos difieren menos de un 5 % de los actuales |
| A-04 | Una palada nunca contiene dos materiales |
| A-05 | Tras 10 pasadas con el vehículo vacío, el barro bajo 15 cm de grava compactada se hunde menos de la mitad que sin grava |
| A-06 | 15 cm de grava funcionan mejor que 5 cm, y compactada mejor que suelta |
| A-07 | El vehículo cargado cruza reparado un tramo en el que antes perdía velocidad o se atascaba |
| A-08 | Malla, consulta y colisión coinciden con varias capas, también en los bordes |
| A-09 | Una partida de la versión 2 se carga con la misma forma y la misma masa |
| A-10 | Guardar y cargar en un proceso nuevo da un estado idéntico, con capas |
| A-11 | La actualización del terreno al conducir se mantiene en 5 ms de mediana o menos |
| A-12 | Hay piedras o terrones sobre la grava y la tierra seca sueltas, y no sobre barro ni material compactado |
| A-13 | Las piedras no cambian la masa ni la colisión, y salen en el mismo sitio tras guardar y cargar |
| A-14 | Dibujar un frame cuesta 2 ms de mediana o menos |
| A-15 | **Evaluación manual del juego:** cargar, reparar y volver a pasar resulta claro y no se hace pesado |
| A-16 | **Evaluación manual del aspecto:** sin mirar los datos en pantalla se distinguen tierra, barro y grava, y suelto de compactado, también en sombra |

## 9. Fuera de esta fase

- Mezclar materiales y que la grava se hunda poco a poco en el barro.
- Que el barro se escape por los lados bajo una capa fina de grava.
- Secado, lluvia y drenaje.
- Derrumbe de paredes empinadas.
- Pico o azada, prevista en el MVP pero no necesaria para reparar con grava.
- Hierba y árboles (fase B).
- Contornos, niebla, lluvia, atardeceres y barro sobre el vehículo (fase F).
- Bloques de roca sueltos. En esta fase la roca solo es el fondo que no se puede excavar.
- Misiones y recompensas. La entrega parcial de carga llegará con la primera expedición.

## 10. Riesgos

| Riesgo | Respuesta |
|---|---|
| Las piedras tapan los surcos, que deben ser lo que más destaque | Ajustar tamaño y cantidad con capturas de surcos antes y después |
| Reparar exige demasiada grava. Un bache de 3 m, con 10 cm en las dos rodadas, pide unos 456 kg: casi una carga completa del vehículo | Tramos malos cortos y ajustar cantidades tras probarlo |
| Más capas encarecen el cálculo de las ruedas | Medir al final de A3, no solo en A6 |
| El cambio de datos rompe algo que ya funciona | A1 no cambia el comportamiento y las 59 pruebas actuales deben seguir pasando |
