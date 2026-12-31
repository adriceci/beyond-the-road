# Fase F del MVP: averías y reparación

**Estado:** terminada en `nightwork-fase-f`. Falta tu evaluación manual. Las decisiones que conviene que apruebes están en [decisiones-pendientes.md](decisiones-pendientes.md).

**Objetivo:** que cómo se conduce tenga consecuencias. Ir con cuidado apenas desgasta; ir a lo loco se paga, pero nunca deja al vehículo inmóvil.

## Qué se avería

| Parte | Qué la daña | Qué se nota |
|---|---|---|
| Neumáticos (cada uno) | Golpes fuertes contra piedras | Al llegar a cero se pincha: agarra un 25 % menos, frena y esa rueda va más baja |
| Suspensión | Baches fuertes y golpes de lado | Más blanda y rebota más |
| Motor | Choques de frente | Hasta un 30 % menos de fuerza |
| Transmisión | Choques por detrás y patinar mucho rato | Menos velocidad máxima y algo menos de fuerza |

Los avisos salen solo cuando algo ya se nota. Al volante se ven junto a la velocidad, y la rueda pinchada aparece tachada en el dibujo.

## Cómo se repara

- **En el campo:** a pie, junto al vehículo parado, se mantiene **H** 4 segundos. Gasta un kit al terminar; si se suelta antes, no.
  - Kit de neumáticos (40 €): deja nueva la rueda que peor esté. Se empieza con uno.
  - Kit mecánico (80 €): sube la parte más dañada al 75 %.
- **En el taller:** con el vehículo en la zona de la cabaña, cada parte se deja como nueva. Cuesta según lo dañada que esté: de 0 a 250 €.

En la zona de pruebas, R también repara el vehículo.

## De dónde salen los números

Antes de elegirlos se midió la expedición entera conducida de dos formas. «Golpe fuerte» es el tiempo que una rueda soporta más de 4 veces su peso normal, multiplicado por lo que se pasa.

| Viaje | Golpes fuertes | Cuánto más |
|---|---|---|
| Con cuidado (5 m/s), vacío | 0,18 | Referencia |
| Con cuidado, con 500 kg | 0,00 | Nada |
| Deprisa (hasta 9,5 m/s) | 1,19 | 6,6 veces |

## Criterios y resultado

| # | Criterio | Prueba | Resultado |
|---|---|---|---|
| F-01 | Chocar despacio no daña; deprisa, sí | `test_damage` | Pasa |
| F-02 | Un viaje con cuidado gasta menos del 6 % de cualquier parte; uno deprisa, más del 10 % de alguna | `test_damage` | Pasa |
| F-03 | Con todo destrozado y sin carga, vuelve del refugio a la cabaña | `test_damage` | Pasa, después de subir la fuerza mínima del motor: en una cuesta de 19° se quedaba corto |
| F-04 | Se repara en el campo, y a medias no gasta el kit | `test_damage` | Pasa |
| F-05 | El taller cobra y repara solo con el vehículo delante | `test_damage` | Pasa |
| F-06 | Se guarda, y las partidas anteriores se cargan con el vehículo nuevo | `test_damage` | Pasa. Guardado: versión 14 |
| F-07 | Las averías se notan, se entienden y no fastidian | Tú | Pendiente |

En la batería completa solo falla `test_c04_cutting_keeps_length_and_mass`, que ya fallaba antes. Además, el ejecutor de pruebas cuenta ahora como fallo cualquier error de código durante una prueba; antes una prueba interrumpida podía darse por buena.

## Limitaciones

- La carrocería no se abolla.
- Con carga y todo destrozado puede no subir las cuestas: hay que reparar, descargar o pedir un rescate.
- No hay combustible, gato ni compresor.
- El personaje usa el gesto de cargar para reparar.

Los umbrales, precios y efectos están en `scripts/vehicle/vehicle_condition.gd` y `scripts/vehicle/repairs.gd`.
