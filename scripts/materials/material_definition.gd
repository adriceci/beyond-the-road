class_name MaterialDefinition
extends Resource
## Propiedades configurables de un material de superficie.
##
## Solo contiene lo que ya se usa. Densidad, cohesión y deformabilidad se añaden
## en las fases 3 y 4, cuando exista el modelo que las consume.

## Identificador estable; es el valor que se guarda en el terreno.
@export var material_id: int = 0
@export var display_name: String = ""
## Coeficiente de fricción neumático-suelo en seco, sin unidad. Valor provisional.
@export_range(0.0, 1.5, 0.01) var friction: float = 0.6
@export var surface_color: Color = Color.WHITE
