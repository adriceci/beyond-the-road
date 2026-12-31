# Mapas de calor: terreno y bosque

Un mapa de calor da a cada punto de la región un valor de 0 a 1. Sale de un ruido con semilla fija, así que siempre es el mismo. El juego usa dos.

## Suelo irregular

`scripts/terrain/roughness_map.gd`, en el generador de cada región (`roughness`).

| Calor | Qué hay en el camino |
|---|---|
| 0 | Llano |
| Desde 0 | Ondulaciones de unos centímetros |
| Desde 0,25 | Baches, más cuanto más calor |
| Desde 0,35 | Dos roderas que se mueven de lado a lado |

Fuera del camino solo quedan ondulaciones, al 35 %. Los claros, los charcos, el barro y el derrumbe se dejan lisos: ya tienen su dificultad y sus encargos están medidos así.

| Ajuste | Qué cambia |
|---|---|
| `strength` | Multiplica todas las alturas. Es la dificultad general |
| `calm_share` | Cuánto suelo queda tranquilo |
| `patch_m` | Tamaño de las zonas |
| `swell_m`, `rut_m`, `hole_m` | Altura de las ondulaciones y hondura de roderas y baches |
| `hole_share` | Cuántos baches |

La fuerza va de 0,8 en el valle a 1,2 en los altos de roca y el territorio perdido.

## Bosque

`scripts/terrain/forest_generator.gd`.

- `lushness` es lo frondosa que es la región. El mapa la sube o la baja por zonas, y las cuestas la bajan. Con poca hay menos árboles y más de ellos son ralos; con mucha se añaden árboles.
- `mix` reparte los tres tipos: abeto alto, abeto ancho y hoja ancha. Cada tipo tiene sus propias manchas, así que se agrupan.
- `leaf_from`, `leaf_to` y `needle_tint` son los colores: la época del año.

Los árboles se siguen reconociendo por su sitio, así que en una partida anterior los talados siguen talados.

## Nubes

No es un mapa de calor, pero funciona parecido: `scripts/weather/cloud_view.gd` mezcla cuatro capas (hilos altos, copos, manto y banco bajo) según el clima, y al cambiar el tiempo pasa de unas a otras en unos 40 segundos.
