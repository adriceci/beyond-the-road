class_name MaterialDefinition
extends Resource
## Propiedades configurables de un material de superficie. Los valores son
## provisionales: órdenes de magnitud razonables, no medidas de un suelo real.

## Identificador estable; es el valor que se guarda en el terreno. Empieza en 1: el 0
## indica que no hay material.
@export var material_id: int = 0
@export var display_name: String = ""
@export var surface_color: Color = Color.WHITE
## El mismo tono, más claro para que se lea sobre los paneles oscuros de la interfaz.
@export var ui_color: Color = Color.WHITE

@export_group("Sonido")
## Cómo suena. Null si no se pisa, como las cajas.
@export var audio: SurfaceAudio
## Cómo suena empapado, si cambia. Se pasa de uno a otro según la humedad.
@export var wet_audio: SurfaceAudio

@export_group("Densidad")
## Masa seca por volumen recién removido (compactación 0).
@export_range(100.0, 4000.0, 10.0, "suffix:kg/m³") var loose_density: float = 1200.0
## Masa seca por volumen con compactación 1.
@export_range(100.0, 4000.0, 10.0, "suffix:kg/m³") var dense_density: float = 1800.0

@export_group("Resistencia")
## Presión que soporta sin ceder, en seco y con compactación 1.
@export_range(1.0, 1000.0, 1.0, "suffix:kPa") var bearing_strength_kpa: float = 100.0
## Parte de la resistencia que se pierde con humedad 1. Negativa si mojado aguanta más, como
## la arena.
@export_range(-1.0, 1.0, 0.01) var moisture_sensitivity: float = 0.7
## Fracción del asentamiento pendiente que se completa por pasada de rueda.
@export_range(0.0, 1.0, 0.01) var compaction_rate: float = 0.4

## Pendiente máxima que mantiene suelto. Si se amontona más, se desmorona.
@export_range(10.0, 60.0, 1.0, "suffix:°") var repose_degrees: float = 34.0

## Profundidad que se desplaza hacia los lados por pasada, con humedad 1 y una
## presión de 50 kPa.
@export_range(0.0, 0.1, 0.001, "suffix:m") var plastic_flow: float = 0.02
## Profundidad que arranca el neumático por metro de patinazo, con humedad 1.
@export_range(0.0, 0.5, 0.005, "suffix:m/m") var shear_rate: float = 0.012

@export_group("Adherencia")
## Coeficiente de fricción neumático-suelo en seco y firme, sin unidad.
@export_range(0.0, 1.5, 0.01) var friction: float = 0.75
## Los neumáticos de nieve agarran en él.
@export var is_snow: bool = false


## Densidad seca en kg/m³ para una compactación de 0 a 1.
func get_density(compaction: float) -> float:
	return lerpf(loose_density, dense_density, compaction)


## Inversa de get_density, limitada de 0 a 1.
func get_compaction(density: float) -> float:
	return clampf(inverse_lerp(loose_density, dense_density, density), 0.0, 1.0)


## Presión en kPa que soporta el material en este estado.
func get_strength_kpa(compaction: float, moisture: float) -> float:
	return bearing_strength_kpa * compaction * (1.0 - moisture_sensitivity * moisture)


## Color aproximado para objetos que llevan este material, como la pala.
func get_visible_color(moisture: float) -> Color:
	return surface_color.darkened(0.7 * absf(moisture_sensitivity) * moisture)
