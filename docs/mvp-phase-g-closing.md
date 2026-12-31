# MVP, fase G: vallas, señales y arreglo del camino

Lo último que faltaba del contenido previsto en el [GDD](GDD.md). El sonido, la otra mitad de la fase, está en [audio.md](audio.md).

## Vallas y señales

Hay cuarenta y un tramos de valla junto al camino y tres señales: una antes de cada desvío y otra cerca del refugio.

- **Se rompen al chocar** a más de 1,6 m/s (unos 6 km/h). Más despacio, aguantan.
- **Casi no frenan**: un vehículo vacío pierde unos 0,4 m/s, y no se avería.
- Una valla rota queda en el suelo. Una señal cae hacia donde la empujan.
- Lo roto ya no choca con nada y se queda roto en esa partida.
- Si se excava o rellena debajo, bajan o suben con el suelo.

Se colocan solas a partir de unas líneas en `scenes/region/valley.tscn` (`fences` y `signs` del nodo `Terrain`). Dejan hueco donde hay un árbol, una roca o un desvío. El código está en `scripts/scenery/`.

## Encargo «Arreglar el barro»

Hay que dejar firme el primer barro del camino y avisar en el refugio. Paga 500 €.

**El juego mira el suelo, no cómo se ha hecho.** Cada medio metro busca dos rodadas a la distancia de las ruedas que aguanten un vehículo vacío y no estén bajo el agua. El encargo está listo cuando lo cumple el 70 % del tramo. Al principio cumple el 13 %.

Con grava compactada en dos rodadas hacen falta unos 800 kg, dos viajes desde el derrumbe. También vale secar el charco, compactar o traer tierra firme.

El avance se ve en la hoja del encargo y, al llegar al tramo, en la pantalla. Si después se estropea, deja de contar hasta que se vuelva a arreglar.

## Partidas guardadas

El esquema pasa a la versión 15, que guarda las piezas rotas. Una partida anterior se carga con todo en pie. Si el vehículo estaba donde ahora hay una valla, esa aparece rota.

## Pruebas

| Prueba | Qué comprueba |
|---|---|
| G-01 | La valla aguanta despacio, se rompe deprisa, no avería y suena |
| G-02 | La señal cae y queda tumbada |
| G-03 | Se guarda lo roto, y una partida de la versión 14 lo tiene todo en pie |
| G-04 | Ninguna pieza invade el camino ni los desvíos, ni toca un árbol |
| G-05 | El encargo no se cobra sin arreglar, y sí tras poner y compactar grava |

Están en `tests/integration/test_roadside.gd`.

**Evaluación manual pendiente, G-06:** si romper una valla resulta agradable, si las señales se entienden y si arreglar el barro se hace largo.
