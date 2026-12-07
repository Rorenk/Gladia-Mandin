extends Node2D

var card_sorteada: Array[CardResource] = []
var card_rarity_sort = 1
var dinheiro:= str(GameState.dinheiro)


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$Label_dinheiro.text = "DINHEIRO: " + dinheiro
	var sorteadas = LojaGlobal.card_mandinhos_sorteada
	
	for card in sorteadas:
		card_sorteada.append(card)
	$Card_1.card_stats = card_sorteada[0]
	$Card_2.card_stats = card_sorteada[1]
	$Card_3.card_stats = card_sorteada[2]
	
	$Card_1._card_init(card_sorteada[0])
	$Card_2._card_init(card_sorteada[1])
	$Card_3._card_init(card_sorteada[2])
	
	$Card_1.create_visuals()
	$Card_2.create_visuals()
	$Card_3.create_visuals()
	
	
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	$Label_dinheiro.text = "DINHEIRO: " + str(GameState.dinheiro)


func _on_botao_mandinho_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/loja_scenes/loja_mandinhos.tscn")


func _on_botao_itens_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/loja_scenes/loja_itens.tscn")


func _on_botao_mobilia_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/loja_scenes/loja_mobilia.tscn")


func _on_botao_casa_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/training.tscn")
