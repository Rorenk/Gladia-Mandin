extends Node2D

var test :int = 1

func _ready():
	MusicController.play_music()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	#Engine.time_scale = 1.5

func _on_jogar_pressed() -> void:
	# Cada clique em Jogar inicia uma partida nova, sem reaproveitar o save anterior.
	GameState.resetar()
	LojaGlobal.sortear_loja()
	GameState.treinamento = false
	get_tree().change_scene_to_file("res://scenes/creature_selection.tscn")

func _on_opções_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/opções.tscn")
	
func _on_sair_pressed() -> void:
	SFXController.trocar("res://assets/audio/sfx/sair.mp3")
	await get_tree().create_timer(1.0).timeout
	get_tree().quit()

func _on_creditos_pressed() -> void:
	
	get_tree().change_scene_to_file("res://scenes/creditos.tscn")

func _on_treinamento_pressed() -> void:
	GameState.treinamento = true
	get_tree().change_scene_to_file("res://scenes/creature_selection.tscn")
