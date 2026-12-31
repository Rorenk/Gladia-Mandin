extends Node2D

const MUSICA_BATALHA: AudioStream = preload("res://assets/audio/music/MainMenuOST.mp3")
const MUSICA_CASA: AudioStream = preload("res://assets/audio/music/valsa_aconchego.wav")
const CENA_BATALHA := "res://scenes/battle.tscn"
const CENA_TREINAMENTO := "res://scenes/training.tscn"
const PREFIXO_LOJAS := "res://scenes/loja_scenes/"

var _loop_ativo := false

func _ready() -> void:
	$bgmusic.finished.connect(_ao_terminar_musica)
	get_tree().scene_changed.connect(_ao_trocar_cena)
	_ao_trocar_cena()

func _ao_trocar_cena() -> void:
	var cena_atual_node := get_tree().current_scene
	if cena_atual_node == null:
		return
	var cena_atual := cena_atual_node.scene_file_path
	if cena_atual == CENA_BATALHA:
		_tocar(MUSICA_BATALHA, true)
	elif cena_atual == CENA_TREINAMENTO or (cena_atual.begins_with(PREFIXO_LOJAS) and cena_atual.ends_with(".tscn")):
		_tocar(MUSICA_CASA, true)
	else:
		_loop_ativo = false

func _tocar(musica: AudioStream, em_loop: bool) -> void:
	_loop_ativo = em_loop
	if $bgmusic.stream != musica or not $bgmusic.playing:
		$bgmusic.stream = musica
		$bgmusic.play()

func _ao_terminar_musica() -> void:
	if _loop_ativo:
		$bgmusic.play()

func play_music() -> void:
	_tocar(MUSICA_BATALHA, false)
