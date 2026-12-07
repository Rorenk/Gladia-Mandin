extends Control
class_name CampaignEnding

@export_multiline var completion_message := "Parabens! Voce concluiu sua jornada!"
@export var continue_text := "CONTINUAR"

@onready var personagem: AnimatedSprite2D = $Character
@onready var mensagem: Label = $Message
@onready var botao: Button = $ContinueButton

func _ready() -> void:
	mensagem.text = GameState.texto_sem_acentos(completion_message)
	botao.text = GameState.texto_sem_acentos(continue_text)
	if GameState.creature_escolhida != null:
		personagem.sprite_frames = GameState.creature_escolhida.creature_sprite_sheet
		var animacao: StringName = &"idle"
		if personagem.sprite_frames != null:
			if not personagem.sprite_frames.has_animation(animacao):
				var animacoes := personagem.sprite_frames.get_animation_names()
				if not animacoes.is_empty():
					animacao = StringName(animacoes[0])
			if personagem.sprite_frames.has_animation(animacao):
				personagem.play(animacao)

func _on_continue_button_pressed() -> void:
	GameState.resetar()
	LojaGlobal.sortear_loja()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
