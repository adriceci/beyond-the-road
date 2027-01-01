# Propuestas para continuar

31-12-2026. Ideas para mejorar y ampliar el juego, a partir de lo que ya existía y de [lo que faltaba del GDD](gdd-pendientes.md). **Están todas desarrolladas en `nightwork`,** también las que se dejaban para más tarde. Falta que las juegues.

## Resultado

| # | Cómo ha quedado |
|---|---|
| 1 | Cuatro encargos nuevos en el valle: el barro largo, los árboles caídos, las vallas rotas y la leña para el refugio. El del derrumbe ya existía |
| 2 | La varilla (60 € en el taller) deja una bandera verde, amarilla o roja: aguanta cargado, solo vacío o nada |
| 3 | Guardado automático al entregar, al comprar, cada cierto tiempo, al salir y también al cerrar la ventana. Tres partidas |
| 4 | El mapa empieza en blanco, con el camino a trazos, y se dibuja por donde se pasa. Desde el mirador se ve más lejos. Hay cuatro clases de marcas. Se abre desde el portafolios o con M |
| 5 | Los consejos del primer encargo salen en su momento: andar, conducir, el tronco, el barro, la llegada y qué comprar |
| 6, 8, 10 a 15, 18, 20 a 23 | Hechas con los [puntos pendientes del GDD](gdd-pendientes.md) |
| 7 | El tablón dice el tiempo que hace y los dos cambios siguientes, con su hora. Siempre se cumple |
| 9 | Arrastrando un trozo de tronco sobre el barro, E lo asienta atravesado y pegado al anterior. Vale para todos los encargos de camino y se puede volver a sacar |
| 16 | Al cobrar un arreglo sale una furgoneta a probarlo. Si pasa, 120 € más; si se atasca, hay que repasarlo y darle un tirón. Después pasa una cada mañana ([ADR-0014](decisions/ADR-0014-supply-van.md)) |
| 17 | El refugio enciende luces (De confianza), abre taller (Experto) y ofrece tres encargos propios, más difíciles (Imprescindible). Los encargos propios solo están en el valle |
| 19 | En Opciones se eligen la hierba y las sombras, y **Medir y recomendar** prueba las tres calidades en ese equipo. Sigue sin probarse en un PC modesto |
| Más tarde | Combustible, gato, nieve, arena, más vehículos y abolladuras: hechos con los pendientes del GDD |

Lo que sigue es el texto original de las propuestas.

## Punto de partida

Lo que mejor distingue al juego ya funciona: el suelo cambia, recuerda y obliga a decidir. Lo que falta son **motivos para volver a salir**. Con cuatro encargos y un solo destino, el jugador compra todas las herramientas muy pronto y se queda sin objetivo.

Por eso recomiendo este orden: más razones para usar el terreno, después un terreno que cambie solo, luego un vehículo que se prepare y, al final, más mapa.

**Tamaño:** pequeño (reutiliza lo que hay), mediano (una parte nueva) o grande (varias partes nuevas o riesgo técnico).

## Etapa 1. Más juego con lo que ya hay

| # | Propuesta | Por qué | Tamaño |
|---|---|---|---|
| 1 | **Encargos nuevos con piezas existentes:** arreglar el segundo barro, despejar el derrumbe, retirar el tronco, llevar madera al refugio y reponer vallas rotas | Da variedad casi sin sistemas nuevos: ya se miden el suelo, la carga y los troncos | Pequeño |
| 2 | **Varilla para sondear el suelo.** Se clava y dice si aguanta el vehículo vacío, cargado o ninguno | El GDD pide inspeccionar antes de actuar. El dato ya se calcula; solo falta enseñarlo | Pequeño |
| 3 | **Guardado automático** al entregar, al comprar y al salir, y tres partidas distintas | Evita perder una reparación larga por olvidar F5 | Pequeño |
| 4 | **Mapa de papel en el portafolios**, que se dibuja al explorar y donde el jugador apunta marcas | Cumple el mapa del GDD sin minimapa ni llenar la pantalla | Mediano |
| 5 | **Primeros pasos guiados:** el encargo de reconocer el camino enseña cada control cuando hace falta | Quien no conozca el juego no lee una lista de teclas | Pequeño |

## Etapa 2. Un terreno que cambia solo

| # | Propuesta | Por qué | Tamaño |
|---|---|---|---|
| 6 | **Lluvia y secado.** Al llover, la tierra se ablanda y los charcos suben; con sol, se seca poco a poco. La grava apenas lo nota | Es la mejora que más aporta: el mismo camino plantea un problema distinto cada día, y reparar bien tiene premio | Grande |
| 7 | **Previsión del tiempo en el tablón** | Convierte la lluvia en una decisión: salir ya, esperar o reforzar antes | Pequeño, tras la 6 |
| 8 | **Zanjas de drenaje.** Un canal cavado hasta un punto más bajo vacía el charco | Está en el GDD y da una alternativa a llevar grava. Bastaría con buscar una salida más baja, sin simular el agua | Mediano |
| 9 | **Camino de troncos.** Trozos cortados y puestos en fila sobre el barro sirven de firme | Da uso a la madera y cubre los encargos de acceso provisional | Mediano |

## Etapa 3. Preparar el vehículo

Cada mejora debe tener ventaja e inconveniente, como pide el GDD.

| # | Propuesta | A favor / en contra | Tamaño |
|---|---|---|---|
| 10 | **Neumáticos:** mixtos, de barro y de roca | Barro: más agarre en blando, pero más surco y menos velocidad. Roca: difíciles de pinchar, pero peores en barro | Mediano |
| 11 | **Reductora y bloqueo de diferencial**, con sus testigos en el cuadro | Más fuerza y tracción, pero más lento, y gira peor con el bloqueo puesto. Haría reales las marchas | Mediano |
| 12 | **Presión de neumáticos y compresor** | Menos presión reparte el peso y hunde menos, pero facilita el pinchazo | Mediano |
| 13 | **Suspensión elevada, snorkel y defensa** | Pasa por más sitios, pero vuelca antes, pesa más o cuesta más | Mediano |
| 14 | **Peso de la carga bien repartido:** el centro de gravedad cambia con lo que se lleva | Da sentido a cargar menos o a ir despacio en una ladera | Pequeño |

## Etapa 4. Más mundo

| # | Propuesta | Por qué | Tamaño |
|---|---|---|---|
| 15 | **Rescatar un vehículo atascado** con el cabrestante y las planchas | Es el tipo de encargo del GDD que falta y usa dos herramientas hoy poco necesarias | Mediano |
| 16 | **La furgoneta de suministros:** tras arreglar el camino, otro vehículo lo recorre. Si se atasca, la reparación no valía | La mejor prueba posible de un arreglo, y el mundo parece habitado. Cada vehículo más deforma el suelo y cuesta rendimiento | Grande |
| 17 | **Reputación y lugares que mejoran:** el refugio enciende luces, abre un taller propio y pide cosas más difíciles | Se ve para qué sirve el trabajo. Sustituye a una barra de experiencia | Mediano |
| 18 | **Segunda región: Rocky Highlands** | Cambia el problema de barro a roca y desnivel. Antes hay que poder cargar el mapa por zonas | Grande |

## Mejoras generales

Se pueden intercalar en cualquier etapa.

| # | Propuesta | Tamaño |
|---|---|---|
| 19 | Medir en un PC modesto y añadir opciones de imagen, empezando por la cantidad de hierba | Pequeño |
| 20 | Mando de juego y cambio de teclas | Mediano |
| 21 | Barro que se acumula en el vehículo y se limpia con agua | Pequeño |
| 22 | Hora del día, niebla y faros | Mediano |
| 23 | Una versión exportada para que la prueben otras personas | Pequeño |

## Lo que dejaría para más tarde

| Idea | Motivo |
|---|---|
| Combustible y gato | En un valle de 320 m solo añaden trámites. El combustible tendrá sentido con mapas grandes |
| Nieve y arena | Necesitan antes el clima y la carga por zonas |
| Más vehículos | Primero conviene que el actual se pueda configurar |
| Daño visual de la carrocería | Exige modelos nuevos y no cambia ninguna decisión |

## Por dónde empezaría

1. **Jugar el MVP entero y cronometrarlo.** Sus preguntas pendientes están en el [informe](mvp-report.md) y pueden cambiar este orden.
2. **Propuestas 1, 2 y 3:** pequeñas, y se notan en la primera partida.
3. **Propuesta 6, la lluvia,** empezando por una prueba corta que mida cuánto cuesta cambiar la humedad de todo el valle. Dibujar ya roza el límite de rendimiento, y es el mayor riesgo.

## Decisiones que necesito de ti

| # | Pregunta | Mi recomendación |
|---|---|---|
| A | ¿Mundo continuo o regiones separadas? | Regiones separadas: es más barato y encaja con las expediciones |
| B | ¿Se mantiene «sin minimapa»? | Sí, con el mapa de papel (4) |
| C | ¿La lluvia puede estropear un camino ya reparado? | Sí el de tierra, casi nada el de grava. Un encargo cobrado no se pierde |
| D | ¿Qué manda en la progresión: dinero o reputación? | El dinero compra; la reputación abre encargos y lugares |
| E | ¿Cuál es el PC mínimo? | Fijarlo cuando se haya medido en uno modesto |
