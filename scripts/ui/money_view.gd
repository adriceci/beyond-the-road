class_name MoneyView
extends CanvasLayer
## Dinero disponible. Va en su propia capa, encima del tablón y del menú de pausa, para que
## se vea en todo momento. Solo lo tapa la pantalla de carga.

@export var hud: SpikeHud

@onready var _amount: Label = %Amount


func _process(_delta: float) -> void:
	# La zona de pruebas no tiene encargos ni dinero.
	visible = not hud.session.contract_list.is_empty()
	_amount.text = "%d €" % hud.session.contracts.money
