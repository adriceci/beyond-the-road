# Cambios tras la primera prueba de juego

31-12-2026. Rama `nightwork-fase-h`. Lo que pidió el usuario después de jugar el MVP.

## Sonido

- **Música y ambiente nuevos.** La música es lenta y grave, con una guitarra afinada y notas largas de fondo. Solo suena al llegar por primera vez al refugio y al cobrar un encargo; una venta no la dispara.
- **El bosque ya no sisea.** Es viento con ráfagas y seis pájaros (carbonero, zorzal, pájaro carpintero, paloma, ratonero y cuervo) que cantan cada 16 a 48 segundos.
- **Música y Ambiente empiezan al 50 %.** Quien ya haya movido los controles conserva los suyos.

## Empujar y arrastrar troncos

El tronco queda sujeto mientras se empuja y gira con el personaje. Se suelta al pararse, al saltar, al dar media vuelta o si se atasca.

## Vender

En el taller de la cabaña.

| Qué | Precio |
|---|---|
| Herramientas compradas y repuestos | La mitad de lo que cuestan |
| Tierra | 3 € cada 100 kg |
| Grava | 12 € cada 100 kg |
| Troncos dejados en la zona de la cabaña | 15 € cada 100 kg |

Las herramientas del principio no se venden, para que la partida no se quede bloqueada. Tampoco las cajas de un encargo. La carga solo cuenta con el vehículo en la zona. Los precios están en `scripts/contracts/market.gd`.

## Zonas de los encargos

- **El tramo que hay que arreglar se ve en el suelo**, con borde y cuatro estacas. Ámbar es lo que aún se hunde y verde lo que ya aguanta: son las mismas filas que cuenta el encargo.
- **La zona de entrega** se pone ámbar mientras tenga un encargo en curso, y verde con el vehículo dentro.
- Todo desaparece al terminar o abandonar el encargo.

## Partículas

| Cuándo | Qué salta |
|---|---|
| Ruedas en marcha o patinando | Terrones, barro, grava o agua hacia atrás, según el suelo; polvo si está seco |
| Pico y roca partida | Esquirlas y polvo |
| Motosierra | Serrín; astillas al caer el árbol o cortarse el tronco, y hojas de la copa |
| Pala, compactador y rastrillo | Material del suelo que se trabaja |
| Arrancar un tocón | Tierra y astillas |
| Volcar la carga | El material que cae y polvo |
| Troncos que se arrastran o caen | Tierra y polvo |
| Vallas y señales que se rompen | Astillas |

`GameEffects` solo escucha: si se borra, el juego hace lo mismo.

## Animaciones que no se cortan

Mientras se **sube o se baja** (1,4 s), se **carga o descarga** (0,8 s), se **vuelca la caja** (1,4 s) o se **agarra un tronco** (0,5 s) no se puede andar, conducir, saltar ni empezar otra acción. Pulsar E varias veces no encadena nada. El menú, guardar y cargar siguen funcionando.

Reparar se puede dejar a medias, como antes. Soltar un tronco tampoco bloquea, porque a veces se suelta solo.

## Pruebas nuevas

`test_effects` (partículas y marcas), `test_boarding_cannot_be_interrupted`, `test_the_log_turns_with_the_player`, `test_a_held_log_survives_a_quick_turn` y las de venta en `test_garage`.
