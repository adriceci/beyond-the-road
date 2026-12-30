# ADR-0009 — Troncos, tocones y rocas rotas

**Estado:** Aceptada tras la evaluación manual de la [fase C](../mvp-phase-c-clearing.md)  
**Fecha:** 30-12-2026

## Decisión

**Un árbol en pie sigue siendo fijo; al talarlo se crea un cuerpo físico.** Así 180 árboles no cuestan nada y solo se simulan los troncos caídos.

- `Obstacle` tiene tres estados: intacto, tocón y desaparecido.
- `WoodLog` es un cilindro. La copa se ve, pero no choca: si no, los árboles quedarían colgados unos de otros.
- Los troncos chocan en una capa propia, la 5. Las ruedas la detectan; los árboles en pie siguen en la 4, que no ven.
- **Un tronco se para solo.** El motor lo dejaría rodar mucho tiempo, así que se frena cada vez más a partir de 2,5 s.
- Al caer, se busca un hueco a los lados de la dirección pedida, hasta 60°.
- El tronco del camino está encajado en el suelo hasta que se corta. Suelto, el vehículo lo hacía rodar camino abajo.

**Se actúa donde se apunta.** Los árboles y los troncos se tratan como cilindros y se calcula dónde los toca el cursor. En las rocas se busca el punto exacto de su superficie.

- Cada tocón guarda su altura de corte. Por encima de 30 cm cuenta como obstáculo para el vehículo.
- Un tocón se saca con la pala si mide como mucho el 10 % del árbol. Lo avanzado se guarda en `damage`, igual que en las rocas, y al salir pasa a desaparecido. Por eso no cambia el esquema de guardado.
- Cada roca guarda sus golpes, y su forma se rehace a partir de ellos. `RockModel` describe la superficie por su distancia al centro, así que restar un hueco es barato y no deja grietas.

**Una roca rota deja su masa exacta en grava**, con la misma operación que usa la pala.

**Se guardan solo los cambios**, y cada árbol se identifica por su posición, no por su índice como proponía el [ADR-0008](ADR-0008-vegetation.md). Al retocar el bosque, un índice pasaría a señalar otro árbol.

## Consecuencias

- El esquema de guardado pasa a la versión 5, y a la 6 con las alturas de corte y los golpes, y a la 7 con los cortes a medias. Una partida anterior se carga con todos los árboles en pie y con el tronco del camino.
- Si cambia la posición de un árbol talado, en las partidas guardadas vuelve a estar en pie.
- El motor despierta los cuerpos al cargarlos. `WoodLog.rest_here` los vuelve a parar; se desplazan una décima de milímetro.
- Un tronco puede quedar apoyado en otro árbol. Se puede volver a cortar.
