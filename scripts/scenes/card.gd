class_name Card
extends Node2D

@export var card_stats: CardResource

func _card_init(card_stats: CardResource = null) -> void:
	self.card_stats = card_stats

var card_frame: Panel = Panel.new()
var card_inner_frame: Panel = Panel.new()
var card_art_frame: Panel = Panel.new()
var card_art: TextureRect = TextureRect.new()	
var card_vendido: TextureRect = TextureRect.new()
var card_divider: ColorRect = ColorRect.new()
var card_divider_accent: ColorRect = ColorRect.new()

var card_title: Label = Label.new()
var card_description: RichTextLabel = RichTextLabel.new()
var card_price: Label = Label.new()

var card_button: Button = Button.new()

func create_visuals() -> void:
	card_art.texture = card_stats.card_art
	card_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var estilo_cartao := StyleBoxFlat.new()
	estilo_cartao.bg_color = Color("#2f5147")
	estilo_cartao.border_color = Color("#c7a255")
	estilo_cartao.set_border_width_all(4)
	estilo_cartao.set_corner_radius_all(4)
	card_frame.add_theme_stylebox_override("panel", estilo_cartao)
	card_frame.size = Vector2(288, 148)
	card_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card_frame)
	var estilo_interno := StyleBoxFlat.new()
	estilo_interno.bg_color = Color(0, 0, 0, 0)
	estilo_interno.border_color = Color("#668a79")
	estilo_interno.set_border_width_all(1)
	estilo_interno.set_corner_radius_all(2)
	card_inner_frame.add_theme_stylebox_override("panel", estilo_interno)
	card_inner_frame.position = Vector2(5, 5)
	card_inner_frame.size = Vector2(278, 138)
	card_inner_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card_inner_frame)

	var estilo_retrato := StyleBoxFlat.new()
	estilo_retrato.bg_color = Color("#203b34")
	estilo_retrato.border_color = Color("#ffc944")
	estilo_retrato.set_border_width_all(2)
	estilo_retrato.set_corner_radius_all(2)
	card_art_frame.add_theme_stylebox_override("panel", estilo_retrato)
	card_art_frame.position = Vector2(12, 12)
	card_art_frame.size = Vector2(40, 40)
	card_art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card_art_frame)
	add_child(card_art)
	card_divider.position = Vector2(18, 50)
	card_divider.size = Vector2(252, 2)
	card_divider.color = Color("#9ab59c", 0.65)
	card_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card_divider)
	card_divider_accent.position = Vector2(18, 50)
	card_divider_accent.size = Vector2(36, 2)
	card_divider_accent.color = Color("#ffc944")
	card_divider_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card_divider_accent)

	card_art.position = Vector2(16, 16)
	card_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card_art.custom_minimum_size = Vector2(32, 32)
	card_art.size = Vector2(32, 32)
	card_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	card_title.text = GameState.texto_sem_acentos(card_stats.card_name)
	card_title.add_theme_font_size_override("font_size", 16)
	card_title.add_theme_color_override("font_outline_color", Color("#203b34"))
	card_title.add_theme_constant_override("outline_size", 2)
	card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	card_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card_title.clip_text = true
	card_description.text = GameState.texto_sem_acentos(card_stats.card_description)
	card_description.add_theme_font_size_override("normal_font_size", 11)
	card_description.add_theme_color_override("font_outline_color", Color("#203b34"))
	card_description.add_theme_constant_override("outline_size", 1)
	card_description.add_theme_constant_override("line_separation", 3)
	card_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_description.scroll_active = false
	
	add_child(card_title)
	add_child(card_description)
	
	card_title.position = Vector2(58, 10)
	card_title.size = Vector2(214, 38)
	
	card_description.position = Vector2(18, 55)
	card_description.size = Vector2(252, 58)
	
	card_price.text = "DINHEIRO: " + str(card_stats.card_price)
	card_price.add_theme_color_override("font_color", Color("#ffc944"))
	card_price.add_theme_color_override("font_outline_color", Color("#24192d"))
	card_price.add_theme_constant_override("outline_size", 2)
	card_price.add_theme_font_size_override("font_size", 9)
	card_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	
	add_child(card_price)
	
	card_price.position = Vector2(18, 118)
	card_price.size = Vector2(252, 20)
	
	add_child(card_button)
	
	card_button.size = Vector2(288, 148)
	ConfirmacaoBatalhaPanel.aplicar_estilo_botao_cartao(card_button)
	
	if LojaGlobal.foi_comprada(card_stats):
		_marcar_vendido()
		
		
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	card_button.pressed.connect(_on_card_button_pressed)
	

var _dialogo: DescarteMandinhoUI = null

func _on_card_button_pressed() -> void:
	if LojaGlobal.foi_comprada(card_stats):
		return
	# Mandinho com o limite atingido: o jogador escolhe quem descartar (ou cancela).
	if LojaGlobal.exige_descarte(card_stats):
		if GameState.dinheiro >= card_stats.card_price:
			_abrir_dialogo_descarte()
		return
	if LojaGlobal.comprar(card_stats):
		_marcar_vendido()

func _abrir_dialogo_descarte() -> void:
	if _dialogo != null:
		return
	_dialogo = DescarteMandinhoUI.new()
	add_child(_dialogo)
	_dialogo.abrir(card_stats)
	_dialogo.escolhido.connect(_ao_escolher_descarte)
	_dialogo.cancelado.connect(_fechar_dialogo)

func _ao_escolher_descarte(indice: int) -> void:
	_fechar_dialogo()
	if LojaGlobal.comprar(card_stats, indice):
		_marcar_vendido()

func _fechar_dialogo() -> void:
	if _dialogo != null:
		_dialogo.queue_free()
		_dialogo = null


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _marcar_vendido() -> void:
	card_vendido.texture = preload("res://assets/sprites/card_sprites/vendido_card.png")
	card_vendido.size = card_frame.size
	if card_vendido.get_parent() == null:
		add_child(card_vendido)
	card_button.disabled = true
