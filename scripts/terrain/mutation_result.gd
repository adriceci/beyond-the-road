class_name MutationResult
extends RefCounted
## Resultado de una operación sobre el terreno.

var ok: bool = false
## Motivo del rechazo, para mostrarlo o registrarlo. Vacío si ok.
var error: String = ""
## Número de orden de la mutación aplicada.
var sequence: int = -1
## Masa que ha entrado (+) o salido (-) del terreno, en kg.
var mass_delta: float = 0.0
## Material que ha entrado o salido, o 0 si ninguno.
var material_id: int = 0
## Humedad media del material movido, de 0 a 1.
var moisture: float = 0.0


static func failure(reason: String) -> MutationResult:
	var result := MutationResult.new()
	result.error = reason
	return result
