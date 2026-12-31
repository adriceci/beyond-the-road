class_name GroundWeather
extends RefCounted
## Lo que el tiempo le hace al suelo. No cambia el terreno guardado: se aplica al leerlo, así
## que mojar o secar una región entera no cuesta nada (ver ADR-0011).

## Parte del hueco hasta empapado que llena una lluvia larga, y de la humedad que quita una
## sequía.
const RAIN_SHARE: float = 0.6
const DROUGHT_SHARE: float = 0.5
## Adherencia que se pierde sobre hielo y sobre nieve.
const ICE_LOSS: float = 0.35
const SNOW_LOSS: float = 0.35

## De -1, sequía, a 1, varias horas de lluvia. Con 0 el suelo está como se creó.
var wetness: float = 0.0
## De 0 a 1: el agua del suelo está helada. El barro helado aguanta como si estuviera seco.
var frost: float = 0.0
## Nieve posada, de 0 a 1.
var snow: float = 0.0


func is_neutral() -> bool:
	return wetness == 0.0 and frost == 0.0 and snow == 0.0


## Humedad que tiene ahora algo que se guardó con esa humedad.
func get_moisture(stored: float) -> float:
	if wetness > 0.0:
		return stored + (1.0 - stored) * wetness * RAIN_SHARE
	return stored * (1.0 + wetness * DROUGHT_SHARE)


## La que cuenta para que el suelo ceda.
func get_soft_moisture(stored: float) -> float:
	return get_moisture(stored) * (1.0 - frost)


## Lleva el tiempo a una consulta del suelo.
func apply(sample: SurfaceSample) -> void:
	if is_neutral() or sample.material == null:
		return
	sample.snow = snow
	sample.frost = frost
	if sample.water_depth > 0.0:
		return
	var before: float = sample.material.get_strength_kpa(1.0, sample.moisture)
	var after: float = sample.material.get_strength_kpa(1.0, get_soft_moisture(sample.moisture))
	sample.support_kpa *= after / maxf(before, 0.001)
	sample.moisture = get_moisture(sample.moisture)
	sample.under_moisture = get_moisture(sample.under_moisture)
