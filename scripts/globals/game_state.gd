extends Node2D

var creature_escolhida: CreatureResource = null
var treinamento: bool = false
var mapa_escolhido: String = ""
var dinheiro: int = 0

func _ready() -> void:
	pass
	
func adicionar_dinheiro(recompensa_dinheiro: int):
	dinheiro += recompensa_dinheiro
	
