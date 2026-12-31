# MVP, fase D — Informe

**Fecha:** 31-12-2026  
**Estado:** Terminada. Faltan las dos evaluaciones manuales (D-14 y D-15)  
**Relacionado con:** [especificación](mvp-phase-d-expedition.md), [ADR-0010](decisions/ADR-0010-puddles.md)

## Resultado

Hay un valle de 80 × 320 m con una cabaña, un refugio y tres encargos. Se juega entero: aceptar, cargar, superar el camino, entregar y cobrar. Todo queda guardado.

## Rendimiento

Medido en el valle a 1600 × 900, con el PC libre. Dos mediciones; se muestra la peor.

| Medida | Mediana | Percentil 95 | Límite |
|---|---|---|---|
| Dibujar un frame, vehículo parado | 4,49 ms | 4,95 ms | 4,5 ms |
| Dibujar un frame, conduciendo | 4,14 ms | 5,23 ms | — |
| Actualizar el terreno al conducir | 2,57 ms | 3,51 ms | 5 ms |
| Carga inicial | 5,9 s | — | 8 s |
| Peor frame al guardar | Menos de 7 ms | — | 20 ms |

- **Dibujar está justo en el límite.** Se cumple en la mediana, pero no queda margen. Son 220 imágenes por segundo en este PC; en uno modesto habrá que bajar la hierba, que es lo que más cuesta.
- Una primera medida daba tirones de 33 ms al guardar. Era un error de la propia medición: se hacía justo después de cargar cinco partidas enteras. El programa de medida ya está corregido.
- Sigue sin medirse en otro equipo.

## Pruebas de aceptación

| ID | Resultado |
|---|---|
| D-01 a D-11 | Cumplidas |
| D-12 | Cumplida en la mediana, sin margen al dibujar |
| D-13 | Cumplida salvo `test_c04_cutting_keeps_length_and_mass`, que ya fallaba antes. Está en [decisiones pendientes](decisiones-pendientes.md) |
| D-14, D-15 | **Pendientes:** solo se pueden evaluar jugando |

## Limitaciones conocidas

- El dinero todavía no sirve para nada. Se resuelve en la fase E.
- R devuelve el vehículo a la cabaña gratis. También cambia en la fase E.
