# ADR-0010 — Agua y charcos

**Estado:** Implementada; pendiente de evaluación manual  
**Fecha:** 31-12-2026

## Decisión

**El agua no es una capa: es una altura fija.** La profundidad es la diferencia entre esa altura y el suelo. Una rodada o un hoyo hacen el charco más hondo, y rellenarlo lo seca, sin simular ningún líquido.

- `WaterDefinition` (`resources/materials/water.tres`) reúne el color, la conducción y el anillo de barro.
- Cada charco se define en el nodo `Terrain` de la escena, en `pools`: X, Z, radio y profundidad. El contorno es irregular.
- Cada chunk guarda, solo si tiene charcos, la altura del agua y la humedad mínima de cada muestra.

**El anillo de barro es obligatorio y no se puede quitar secándolo.**

- Se crea con el charco: al menos 80 cm de barro y otros 50 cm en los que se va secando.
- Solo hay agua donde la humedad mínima es 1, y esa zona siempre está rodeada por el anillo.
- Al cambiar el suelo se vuelve a aplicar la humedad mínima. La tierra seca que se eche ahí se convierte en barro. La grava también se moja, pero pierde poca resistencia.

**La conducción cambia rueda a rueda**, según su profundidad:

- El agua frena con el cuadrado de la velocidad y en proporción a la profundidad. Nunca empuja hacia atrás.
- La adherencia baja un 20 % despacio y hasta un 55 % a 12 m/s o más.
- El fondo y el anillo son barro blando, así que el vehículo también se hunde.

## Consecuencias

- El esquema de guardado pasa a la versión 12. Una partida anterior recibe los charcos al cargarla, salvo donde ya se haya echado otro material.
- El agua no fluye ni pasa de un hoyo a otro. Un hoyo cavado a más de 20 cm de la orilla no se llena.
- Caminar por el agua no cambia nada.
- En el barro largo, los charcos están a los lados. Por el centro, el vehículo vacío dejaba de cruzarlo.
