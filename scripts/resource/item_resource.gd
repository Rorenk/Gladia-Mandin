class_name ItemResource
extends Resource

@export var item_art: Texture2D
## Deve ser igual ao card_name da carta de item (a ligação é feita pelo nome).
@export var item_name: String
## Efeitos aplicados ao mandinho que equipar este item (ver scripts/item_effects/).
@export var efeitos: Array[ItemEffect] = []
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
