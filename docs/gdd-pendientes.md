# Lo que falta del GDD

31-12-2026. Comparación del [GDD](GDD.md) (versión 0.3) con el juego tal como está en `master` (`d5c29af`). Se ha mirado el código y los datos, no solo los informes. Las ideas para seguir están en [propuestas.md](propuestas.md).

## Resumen

- **El MVP (apartado 18) tiene todos sus sistemas.** Lo que no está demostrado es su duración: el GDD pide una expedición de 15 a 20 minutos y nadie la ha cronometrado jugando.
- **Lo más atrasado es la preparación del vehículo:** el bucle del GDD empieza eligiendo neumáticos, tracción y mejoras, y hoy el coche no se puede configurar.
- **Lo segundo es el clima:** la humedad ya cambia cómo se comporta el suelo, pero no varía con el tiempo.
- **El dinero se queda pronto sin uso.** Todas las herramientas suman 1.250 €. Los tres encargos únicos y una sola entrega de grava pagan 1.500 €.

**Tipo** indica por qué falta:

- **MVP:** el GDD lo pide para esta versión.
- **Futuro:** el GDD lo describe, pero no lo exige todavía.
- **Aplazado:** se decidió dejarlo fuera mientras se desarrollaba.

## Pendiente del MVP

Son restos pequeños dentro de sistemas que ya funcionan.

| GDD | Qué falta | Cómo está hoy |
|---|---|---|
| 18.1 | Comprobar que una expedición dura de 15 a 20 minutos | Solo hay una medida automática: unos 80 s de conducción por los desvíos, sin contar el tronco ni el trabajo a pie |
| 9.3 | Que el reparto del peso cambie el centro de gravedad | La carga suma masa, pero el centro de gravedad no se mueve |
| 9.2, 9.3 | Volumen y procedencia de los materiales | La mochila y el vehículo solo cuentan kilos |
| 10.2 | Drenaje: abrir un canal que vacíe un charco | El agua es una altura fija y no fluye. Un charco solo se quita rellenándolo |
| 12.1 | Daño visible en la carrocería | No hay modelos abollados. Aplazado |
| 13.1 | Ramas que se rompen | No hay ramas como objeto |
| 14.5 | Guardar tras las operaciones importantes | Solo se guarda cuando lo pide el jugador, y hay una única partida por mapa |
| 20, RSK-009 | Rendimiento en un PC de gama media | Solo se ha medido en un equipo potente, y dibujar ya roza el límite fijado |

## Pendiente para después

### Vehículo y conducción (apartados 4 y 5)

| GDD | Qué falta | Tipo |
|---|---|---|
| 5.4 | Neumáticos distintos, suspensión elevada, defensas, snorkel, portaequipajes y contenedores | Futuro |
| 5.3 | Marchas reales y reductora. Las tres de ahora solo se oyen y se ven en el cuadro | Futuro |
| 5.3, 16.1 | Elegir 2WD o 4WD y bloquear el diferencial. Hoy siempre empujan las cuatro ruedas por igual | Futuro |
| 5.3 | Luces | Futuro |
| 5.2, 11.2 | Presión de neumáticos y compresor | Aplazado |
| 5.2, 16.1 | Combustible | Aplazado |
| 11.2 | Gato hidráulico | Aplazado |
| 5.1 | Los otros cuatro tipos de vehículo | Futuro |

### Mundo y clima (apartado 3)

| GDD | Qué falta | Tipo |
|---|---|---|
| 3.4 | Lluvia, secado y temperatura | Futuro |
| 3.2 | Cuatro de las cinco regiones: Rocky Highlands, Wild Forest, Frozen Pass y Lost Territory | Futuro |
| 7.3 | Nieve, arena y asfalto | Futuro |
| 14.4 | Cargar y descargar zonas al moverse. Hoy el valle entero (80 × 320 m) está siempre cargado | Futuro; imprescindible para un mapa mayor |
| 17.1 | Atmósfera: niebla y atardeceres. La luz es fija | Futuro |
| 17.1 | Barro en el vehículo | Futuro |

### Encargos y progresión (apartados 4 y 15)

| GDD | Qué falta | Tipo |
|---|---|---|
| 15.1 | Encargos de **recuperación**: sacar vehículos u objetos | Futuro |
| 15.1 | Encargos de **acceso provisional**: crear un paso con lo que se lleva | Futuro |
| 15.1 | Más variedad. Hay cuatro encargos, todos al refugio, y solo el de grava se repite | Futuro |
| 4, 15.3 | Reputación y desbloqueo de encargos y regiones | Futuro |
| 15.3 | Mejoras de vehículo como recompensa | Futuro |

### Personaje y herramientas (apartados 6 y 11)

| GDD | Qué falta | Tipo |
|---|---|---|
| 6.2, 10.3 | Inspeccionar el terreno como jugador. Los datos del suelo solo se ven en el modo de observación, que es técnico | Futuro |
| 6.4 | Herramientas guardadas en el vehículo, con su peso y volumen. Hoy el personaje las lleva todas encima | Futuro |
| 11.1 | Aflojar tierra compacta con el pico | Aplazado: la pala excava directamente |

### Interfaz (apartado 16)

| GDD | Qué falta | Tipo |
|---|---|---|
| 16.1 | Brújula y minimapa | Aplazado: en la fase D se decidió que el camino se lea en el terreno |
| 16.3 | Mapa de expedición | Futuro |
| 16.3 | Personalización del vehículo en el taller | Futuro |
| 16.1 | Tracción, diferencial, combustible y temperatura en el cuadro | Futuro; dependen de que existan |

## Lo que el GDD no menciona y también hará falta

- Mando de juego y cambio de teclas.
- Opciones de imagen: resolución, pantalla completa y calidad. Hoy solo se ajusta el sonido.
- Varias partidas guardadas.
- Una ayuda para la primera partida. Hoy solo hay una lista de controles.
- Una versión que se pueda instalar o compartir. El proyecto aún no tiene configurada ninguna exportación.

## Cuestiones abiertas del propio GDD (apartado 0.3)

| Cuestión | Situación |
|---|---|
| Modelo de conducción | En la práctica es una simulación accesible. Falta que lo confirmes |
| Estructura del mundo | Sin decidir: un mapa continuo o regiones separadas |
| Vehículos ficticios o con licencia | El actual es ficticio. Falta que lo confirmes |
| Alcance de las actividades a pie | En la práctica, resuelto: es una parte grande del juego |
| Godot, renderer y físicas | En la práctica, resuelto. DEC-008 aún dice «solo para el prototipo» |
| Hardware mínimo | Sin decidir |
| Economía y progresión | Sin decidir; es lo que más condiciona lo siguiente |
