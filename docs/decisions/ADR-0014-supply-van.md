# ADR-0014 — La furgoneta de suministros

**Estado:** Implementada; pendiente de jugarla  
**Fecha:** 31-12-2026

## Decisión

La furgoneta (`SupplyVan`) **es el mismo vehículo que el del jugador**, con la misma suspensión, los mismos neumáticos y las mismas huellas en el suelo. Solo cambia quién conduce: sigue los puntos del camino. Así, si pasa o se atasca, es por el estado real del terreno y no por una cuenta aparte.

`SupplyRuns` decide los viajes: uno al cobrar cada arreglo definitivo y otro cada mañana por un camino ya arreglado. Solo hay una furgoneta a la vez, y sale y desaparece lejos del jugador.

## Por qué así

- Aprieta el suelo lo mismo que mide `RoadCheck` (43 kPa). Con más presión se atascaría en arreglos que ya se han pagado.
- Lleva tracción trasera. Medido en los dos barros del valle:

| | Sin arreglar | Arreglado |
|---|---|---|
| Tracción trasera | Se atasca en los dos | Pasa los dos |
| Cuatro ruedas | Pasa los dos | Pasa los dos |

## Consecuencias

- Mientras circula necesita suelo a su alrededor: se añade a los cuerpos que sigue `ZoneLoader`.
- Se guarda con la partida: su sitio, por dónde va y si está atascada. Al viajar, se queda en su región.
- Se para si algo le corta el paso, pero no sabe rodearlo.
