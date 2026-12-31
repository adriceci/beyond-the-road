# ADR-0011 — Clima y hora del día

**Estado:** Implementada; pendiente de evaluación manual  
**Fecha:** 31-12-2026

## Decisión

**El tiempo no cambia el terreno guardado: se aplica al leerlo.** `GroundWeather` tiene tres números para toda la región: lo mojado o seco que está el suelo, lo helado y la nieve posada. La consulta del suelo, las rodadas y los shaders los usan al mismo tiempo.

- Mojar o secar 100 chunks no cuesta nada y no hay que guardarlos. Hacerlo muestra a muestra habría supuesto rehacer 1,6 millones de muestras.
- La lluvia llena parte del hueco que le queda a cada muestra hasta estar empapada. La tierra seca se ablanda un poco y el barro, mucho. La grava apenas pierde resistencia: arreglar un tramo sigue valiendo la pena cuando llueve.
- El barro helado aguanta como si estuviera seco, pero resbala.
- Los charcos siguen siendo reales: la lluvia los vuelve a llenar, pero una zanja los sigue vaciando (ver ADR-0010).

`Weather` lleva la hora, el cielo y la temperatura, y no dibuja nada. `WeatherView` mueve el sol, pinta el cielo y la niebla y pone la lluvia. Cada región tiene un `Climate` (`resources/climates/`) con su temperatura y lo probable que es cada tiempo.

Un día dura unos 26 minutos de día y 7 de noche.

## Consecuencias

- La lluvia moja igual bajo un techo o un árbol.
- La nieve posada es solo aspecto y adherencia: no tiene grosor. La nieve con grosor es un material del terreno.
- En las pruebas y en la zona de pruebas el tiempo está parado (`weather.running`), así que las medidas de antes siguen valiendo.
- Una partida anterior empieza a las ocho de la mañana, despejado.
