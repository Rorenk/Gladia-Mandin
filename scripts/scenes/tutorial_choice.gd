extends Control

const FONTE_JOGO: Font = preload("res://assets/sprites/effects/fonteff.png")
const IMAGEM_FLASH: Texture2D = preload("res://assets/sprites/placeholders/ash-baby.png")
const COR_FUNDO_IMAGEM := Color8(1, 2, 1)
const PROXIMA_CENA := "res://scenes/creature_selection.tscn"

var _imagem: TextureRect
var _mensagem: Label
var _titulo: Label
var _opcoes: HBoxContainer
var _escolha_em_andamento := false

func _ready() -> void:
	_criar_interface()

func _criar_interface() -> void:
	var fundo := ColorRect.new()
	fundo.color = COR_FUNDO_IMAGEM
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)

	_titulo = Label.new()
	_titulo.text = "VOCE DESEJA VER O TUTORIAL?"
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_titulo.add_theme_font_override("font", FONTE_JOGO)
	_titulo.add_theme_font_size_override("font_size", 22)
	_titulo.add_theme_color_override("font_color", Color(1.0, 0.92, 0.78))
	_titulo.anchor_left = 0.05
	_titulo.anchor_top = 0.30
	_titulo.anchor_right = 0.95
	_titulo.anchor_bottom = 0.52
	add_child(_titulo)

	_opcoes = HBoxContainer.new()
	_opcoes.alignment = BoxContainer.ALIGNMENT_CENTER
	_opcoes.add_theme_constant_override("separation", 24)
	_opcoes.anchor_left = 0.30
	_opcoes.anchor_top = 0.66
	_opcoes.anchor_right = 0.70
	_opcoes.anchor_bottom = 0.83
	add_child(_opcoes)
	_opcoes.add_child(_criar_botao("SIM", _ao_escolher_sim))
	_opcoes.add_child(_criar_botao("NAO", _ao_escolher_nao))

	_imagem = TextureRect.new()
	_imagem.texture = IMAGEM_FLASH
	_imagem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_imagem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_imagem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_imagem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imagem.visible = false
	add_child(_imagem)

	_mensagem = Label.new()
	_mensagem.text = ""
	_mensagem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mensagem.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mensagem.add_theme_font_override("font", FONTE_JOGO)
	_mensagem.add_theme_font_size_override("font_size", 18)
	_mensagem.add_theme_color_override("font_color", Color(1.0, 0.92, 0.78))
	_mensagem.anchor_left = 0.05
	_mensagem.anchor_top = 0.78
	_mensagem.anchor_right = 0.95
	_mensagem.anchor_bottom = 0.96
	_mensagem.visible = false
	add_child(_mensagem)

func _criar_botao(texto: String, acao: Callable) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.custom_minimum_size = Vector2(108.0, 36.0)
	botao.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	botao.add_theme_font_override("font", FONTE_JOGO)
	botao.add_theme_font_size_override("font_size", 14)
	botao.add_theme_color_override("font_color", Color(1.0, 0.92, 0.78))
	for estado in ["normal", "hover", "pressed", "focus"]:
		var estilo := StyleBoxFlat.new()
		estilo.bg_color = Color(0.10, 0.08, 0.13, 1.0)
		estilo.border_color = Color(0.58, 0.39, 0.62, 1.0)
		estilo.set_border_width_all(2)
		estilo.set_corner_radius_all(8)
		botao.add_theme_stylebox_override(estado, estilo)
	botao.pressed.connect(acao)
	return botao

func _ao_escolher_sim() -> void:
	if _escolha_em_andamento:
		return
	_escolha_em_andamento = true
	GameState.tutorial_pendente = true
	GameState.tutorial_jornada_ativa = true
	GameState.tutorial_colocacao_movel_pendente = false
	GameState.tutorial_primeiro_movel = null
	get_tree().change_scene_to_file(PROXIMA_CENA)

func _ao_escolher_nao() -> void:
	if _escolha_em_andamento:
		return
	_escolha_em_andamento = true
	GameState.tutorial_pendente = false
	GameState.tutorial_jornada_ativa = false
	GameState.tutorial_colocacao_movel_pendente = false
	GameState.tutorial_primeiro_movel = null
	_titulo.visible = false
	_opcoes.visible = false
	_mensagem.text = "VOCE ESCOLHEU ISSO."
	_mensagem.visible = true
	_imagem.visible = true
	_imagem.modulate.a = 0.0
	_mensagem.modulate.a = 0.0
	for indice in range(4):
		var alpha := 1.0 if indice % 2 == 0 else 0.0
		var tween := create_tween().set_parallel(true)
		tween.tween_property(_imagem, "modulate:a", alpha, 0.1875)
		tween.tween_property(_mensagem, "modulate:a", alpha, 0.1875)
		await tween.finished
	_imagem.visible = false
	_mensagem.visible = false
	get_tree().change_scene_to_file(PROXIMA_CENA)
